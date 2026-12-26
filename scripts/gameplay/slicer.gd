class_name Slicer
extends RefCounted
## Cuts closed meshes along a plane and closes the cut. Safe to call from any thread.

## The plane may move this far to pass between vertices instead of through them.
const NUDGE := 0.0002
## A cut that would shave off less than this is a miss.
const MIN_THICKNESS := 0.001


## Cuts a mesh into closed parts, or returns nothing if the plane misses.
## A connected shape gives two parts, more if the cut leaves separate bits.
static func slice(mesh: ArrayMesh, plane: Plane, inside: Material) -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	var skin := mesh.surface_get_material(0)
	for part in cut(SliceMesh.from_mesh(mesh, inside), plane):
		out.append(part.to_mesh(skin, inside))
	return out


static func cut(src: SliceMesh, plane: Plane) -> Array[SliceMesh]:
	var none: Array[SliceMesh] = []
	var n := plane.normal
	var x_axis := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var from_plane := Transform3D(Basis(x_axis, n.cross(x_axis), n), n * plane.d)
	# In this space z is the distance to the plane. Done in one go by the engine.
	var local := from_plane.inverse() * src.positions

	var low := INF
	var high := -INF
	var near := PackedFloat32Array()
	for p in local:
		var z := p.z
		if z < low:
			low = z
		if z > high:
			high = z
		if z < NUDGE and z > -NUDGE:
			near.append(z)
	if high < MIN_THICKNESS or low > -MIN_THICKNESS:
		return none

	var c := _Cut.new(src, local, _clear_level(near), from_plane)
	c.split_triangles()
	if c.seg_from.is_empty():
		return none
	var loops := c.find_loops()
	c.close_loops(loops)
	return c.collect(loops.size() == 1 and src.connected)


## The middle of the widest gap between vertex heights, so no vertex lies on the cut.
static func _clear_level(near: PackedFloat32Array) -> float:
	if near.is_empty():
		return 0.0
	near.append(NUDGE)
	near.sort()
	var best := 0.0
	var widest := 0.0
	var last := -NUDGE
	for z in near:
		if z - last > widest:
			widest = z - last
			best = (z + last) * 0.5
		last = z
	return best


## Finds which welded points hang together. Read the result with find_root().
static func link_points(count: int, points: PackedInt32Array, tris: PackedInt32Array) -> PackedInt32Array:
	var link := PackedInt32Array()
	link.resize(count)
	for i in count:
		link[i] = i
	for t in range(0, tris.size(), 3):
		var a := points[tris[t]]
		while link[a] != a:
			link[a] = link[link[a]]
			a = link[a]
		for k in 2:
			var b := points[tris[t + 1 + k]]
			while link[b] != b:
				link[b] = link[link[b]]
				b = link[b]
			if a != b:
				link[b] = a
	return link


static func find_root(link: PackedInt32Array, i: int) -> int:
	while link[i] != i:
		i = link[i]
	return i


## The working state of one cut.
class _Cut:
	var src: SliceMesh
	var local: PackedVector3Array
	var level: float
	var from_plane: Transform3D

	# Copies of the source vertices, then the new ones along the cut.
	var pos: PackedVector3Array
	var nrm: PackedVector3Array
	var col: PackedColorArray
	var pts: PackedInt32Array
	var upper := PackedInt32Array()
	var lower := PackedInt32Array()

	# Cut points: one for every mesh edge the plane crosses.
	var flat := PackedVector2Array()
	var solid := PackedVector3Array()
	var point_on_edge := {}
	var vertex_on_edge := {}
	# Outline of the cut: from one cut point to the next.
	var seg_from := PackedInt32Array()
	var seg_to := PackedInt32Array()
	var seg_skin := PackedByteArray()

	var total_area := 0.0
	var center_sum := Vector3.ZERO

	func _init(s: SliceMesh, l: PackedVector3Array, h: float, f: Transform3D) -> void:
		src = s
		local = l
		level = h
		from_plane = f
		pos = s.positions.duplicate()
		nrm = s.normals.duplicate()
		col = s.colors.duplicate()
		pts = s.points.duplicate()

	func split_triangles() -> void:
		var tris := src.triangles
		var heights := local
		var h := level
		for t in range(0, tris.size(), 3):
			var a := tris[t]
			var b := tris[t + 1]
			var c := tris[t + 2]
			var ua := heights[a].z > h
			var ub := heights[b].z > h
			var uc := heights[c].z > h
			if ua == ub and ub == uc:
				if ua:
					upper.append(a)
					upper.append(b)
					upper.append(c)
				else:
					lower.append(a)
					lower.append(b)
					lower.append(c)
				continue
			# Turn the triangle so `a` is alone on its side.
			if ua == ub:
				var keep := c
				c = b
				b = a
				a = keep
				ua = uc
			elif ua == uc:
				var keep := a
				a = b
				b = c
				c = keep
				ua = ub
			var ab := _vertex_between(a, b)
			var ac := _vertex_between(a, c)
			var alone := PackedInt32Array([a, ab, ac])
			var pair := PackedInt32Array([ab, b, c, ab, c, ac])
			upper.append_array(alone if ua else pair)
			lower.append_array(pair if ua else alone)
			var from := pts[ab] - src.point_count
			var to := pts[ac] - src.point_count
			seg_from.append(to if ua else from)
			seg_to.append(from if ua else to)
			seg_skin.append(1 if col[a].a > 0.25 else 0)

	func _vertex_between(a: int, b: int) -> int:
		if pts[a] > pts[b]:
			var keep := a
			a = b
			b = keep
		var key := (a << 32) | b
		var v: int = vertex_on_edge.get(key, -1)
		if v >= 0:
			return v
		var za := local[a].z
		var t := (level - za) / (local[b].z - za)
		var edge := (pts[a] << 32) | pts[b]
		var p: int = point_on_edge.get(edge, -1)
		if p < 0:
			p = flat.size()
			point_on_edge[edge] = p
			var on_plane := local[a].lerp(local[b], t)
			flat.append(Vector2(on_plane.x, on_plane.y))
			solid.append(pos[a].lerp(pos[b], t))
		v = pos.size()
		vertex_on_edge[key] = v
		pos.append(solid[p])
		nrm.append(nrm[a].lerp(nrm[b], t).normalized())
		col.append(col[a].lerp(col[b], t))
		pts.append(src.point_count + p)
		return v

	## Chains the outline into closed loops. Each entry is a list of segments.
	func find_loops() -> Array[PackedInt32Array]:
		var count := seg_from.size()
		var first := PackedInt32Array()
		first.resize(flat.size())
		first.fill(-1)
		var other := PackedInt32Array()
		other.resize(count)
		for s in count:
			other[s] = first[seg_from[s]]
			first[seg_from[s]] = s
		var used := PackedByteArray()
		used.resize(count)
		var loops: Array[PackedInt32Array] = []
		for start in count:
			if used[start]:
				continue
			var loop := PackedInt32Array()
			var s := start
			while s >= 0:
				used[s] = 1
				loop.append(s)
				var at := seg_to[s]
				if at == seg_from[start]:
					break
				s = first[at]
				while s >= 0 and used[s]:
					s = other[s]
			loops.append(loop)
		return loops

	## Covers the cut on both sides. Loops going the other way round are holes.
	func close_loops(loops: Array[PackedInt32Array]) -> void:
		var outer: Array[PackedInt32Array] = []
		var holes: Array[PackedInt32Array] = []
		for loop in loops:
			var area := _area(loop)
			total_area += area
			if area >= 0.0:
				outer.append(loop)
			else:
				holes.append(loop)
		if outer.is_empty():
			outer = holes
			holes = []
		var holes_of: Array[Array] = []
		for o in outer:
			holes_of.append([])
		for hole in holes:
			var p := flat[seg_from[hole[0]]]
			var best := 0
			var best_area := INF
			for o in outer.size():
				var area := _area(outer[o])
				if area < best_area and Geometry2D.is_point_in_polygon(p, _outline(outer[o])):
					best = o
					best_area = area
			holes_of[best].append(hole)
		for o in outer.size():
			_close(outer[o], holes_of[o])

	func _outline(loop: PackedInt32Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for s in loop:
			out.append(flat[seg_from[s]])
		return out

	func _area(loop: PackedInt32Array) -> float:
		var sum := 0.0
		var base := flat[seg_from[loop[0]]]
		for s in loop:
			sum += (flat[seg_from[s]] - base).cross(flat[seg_to[s]] - base)
		return sum * 0.5

	func _close(loop: PackedInt32Array, holes: Array) -> void:
		var outline := _outline(loop)
		var middle := _middle(outline)
		var fits := holes.is_empty() and _sees_all(middle, outline)
		if holes.is_empty() and not fits:
			var better := _view_point(outline)
			if better != Vector2.INF:
				middle = better
				fits = _sees_all(middle, outline)
		var radius := 0.0001
		for p in outline:
			radius = maxf(radius, middle.distance_to(p))
		center_sum += (from_plane * Vector3(middle.x, middle.y, level)) * absf(_area(loop))
		if fits:
			_fan(loop, middle, radius)
			return
		# No single point sees the whole outline: lay a rind along the skin and clip the
		# rest into triangles. Without the rind if the shape is too thin for one.
		var all: Array[PackedInt32Array] = [loop]
		all.append_array(_sorted_holes(holes))
		var edge: Array[PackedInt32Array] = []
		var area := 0.0
		for one in all:
			var ids := PackedInt32Array()
			for s in one:
				ids.append(seg_from[s])
			edge.append(ids)
			area += _area(one)
		var tris := PackedInt32Array()
		for width: float in [0.07, 0.03]:
			var inner: Array[PackedInt32Array] = []
			for ids in edge:
				inner.append(_inset(ids, radius * width))
			tris = _clip_ears(_join(inner))
			if not tris.is_empty() and _rind_fits(edge, inner, tris, area):
				for k in all.size():
					_add_rind(all[k], edge[k], inner[k], middle, radius)
				break
			tris.clear()
		if tris.is_empty():
			tris = _clip_ears(_join(edge), true)
		var up := {}
		var down := {}
		for id in tris:
			if not up.has(id):
				var mark := _mark(0.5, (flat[id] - middle) / radius)
				up[id] = _add_vertex(id, -from_plane.basis.z, mark)
				down[id] = _add_vertex(id, from_plane.basis.z, mark)
		for t in range(0, tris.size(), 3):
			var a := tris[t]
			var b := tris[t + 1]
			var c := tris[t + 2]
			upper.append_array(PackedInt32Array([up[a], up[b], up[c]]))
			lower.append_array(PackedInt32Array([down[a], down[c], down[b]]))

	func _join(outlines: Array[PackedInt32Array]) -> PackedInt32Array:
		var ids := outlines[0]
		for k in range(1, outlines.size()):
			ids = _bridge(ids, outlines[k])
		return ids

	## New points a little way in from an outline. Less far where edges are short.
	func _inset(ids: PackedInt32Array, width: float) -> PackedInt32Array:
		var n := ids.size()
		var way := PackedVector2Array()
		for i in n:
			var p := flat[ids[i]]
			var a := (p - flat[ids[i - 1]]).normalized().orthogonal()
			var b := (flat[ids[(i + 1) % n]] - p).normalized().orthogonal()
			# orthogonal() points right of the edge, and the inside is on the left.
			way.append(-(a + b) / maxf(1.0 + a.dot(b), 0.5) * width)
		for pass_number in 10:
			var clean := true
			for i in n:
				var j := (i + 1) % n
				var along := flat[ids[j]] - flat[ids[i]]
				if (along + way[j] - way[i]).dot(along) < 0.0:
					way[i] *= 0.5
					way[j] *= 0.5
					clean = false
			if clean:
				break
		var out := PackedInt32Array()
		for i in n:
			var p := flat[ids[i]] + way[i]
			out.append(flat.size())
			flat.append(p)
			solid.append(from_plane * Vector3(p.x, p.y, level))
		return out

	## True if the rind and the middle cover the face once, with nothing folded over.
	func _rind_fits(edge: Array[PackedInt32Array], inner: Array[PackedInt32Array], tris: PackedInt32Array, area: float) -> bool:
		var sum := 0.0
		for t in range(0, tris.size(), 3):
			sum += absf((flat[tris[t + 1]] - flat[tris[t]]).cross(flat[tris[t + 2]] - flat[tris[t]]))
		for k in edge.size():
			var n := edge[k].size()
			for i in n:
				var a := flat[edge[k][i]]
				var c := flat[inner[k][(i + 1) % n]]
				sum += absf((flat[edge[k][(i + 1) % n]] - a).cross(c - a)) + absf((c - a).cross(flat[inner[k][i]] - a))
		return sum * 0.5 < area * 1.0005

	func _add_rind(loop: PackedInt32Array, edge: PackedInt32Array, inner: PackedInt32Array, middle: Vector2, radius: float) -> void:
		var up_n := -from_plane.basis.z
		var down_n := from_plane.basis.z
		var n := loop.size()
		for i in n:
			var j := (i + 1) % n
			var skin := seg_skin[loop[i]] == 1
			var up := PackedInt32Array()
			var down := PackedInt32Array()
			for id: int in [edge[i], edge[j], inner[j], inner[i]]:
				var depth := 0.5 if not skin else (0.0 if up.size() < 2 else 0.17)
				var mark := _mark(depth, (flat[id] - middle) / radius)
				up.append(_add_vertex(id, up_n, mark))
				down.append(_add_vertex(id, down_n, mark))
			upper.append_array(PackedInt32Array([up[0], up[1], up[2], up[0], up[2], up[3]]))
			lower.append_array(PackedInt32Array([down[0], down[2], down[1], down[0], down[3], down[2]]))

	func _mark(depth: float, at: Vector2) -> Color:
		return Color(depth, at.x * 0.5 + 0.5, at.y * 0.5 + 0.5, 0.0)

	func _add_vertex(cut_point: int, normal: Vector3, mark: Color) -> int:
		pos.append(solid[cut_point])
		nrm.append(normal)
		col.append(mark)
		pts.append(src.point_count + cut_point)
		return pos.size() - 1

	## Triangles from one middle point to every piece of the outline.
	func _fan(loop: PackedInt32Array, middle: Vector2, radius: float) -> void:
		var hub := flat.size()
		flat.append(middle)
		solid.append(from_plane * Vector3(middle.x, middle.y, level))
		var up_n := -from_plane.basis.z
		var down_n := from_plane.basis.z
		var up_hub := _add_vertex(hub, up_n, _mark(1.0, Vector2.ZERO))
		var down_hub := _add_vertex(hub, down_n, _mark(1.0, Vector2.ZERO))
		# Depth 0 along skin draws a rind there. Old cut faces get none.
		var last_depth := -1.0
		var last_up := 0
		var last_down := 0
		for s in loop:
			var depth := 0.0 if seg_skin[s] else 1.0
			if last_depth != depth:
				var a := seg_from[s]
				var m := _mark(depth, (flat[a] - middle) / radius)
				last_up = _add_vertex(a, up_n, m)
				last_down = _add_vertex(a, down_n, m)
				last_depth = depth
			var b := seg_to[s]
			var mark := _mark(depth, (flat[b] - middle) / radius)
			var b_up := _add_vertex(b, up_n, mark)
			var b_down := _add_vertex(b, down_n, mark)
			upper.append_array(PackedInt32Array([up_hub, last_up, b_up]))
			lower.append_array(PackedInt32Array([down_hub, b_down, last_down]))
			last_up = b_up
			last_down = b_down

	func _middle(outline: PackedVector2Array) -> Vector2:
		var base := outline[0]
		var sum := Vector2.ZERO
		var area := 0.0
		for i in range(1, outline.size() - 1):
			var a := outline[i] - base
			var b := outline[i + 1] - base
			var w := a.cross(b)
			area += w
			sum += (a + b) * w
		return base + sum / (3.0 * area) if absf(area) > 1e-12 else base

	func _sees_all(from: Vector2, outline: PackedVector2Array) -> bool:
		var a := outline[outline.size() - 1] - from
		for p in outline:
			var b := p - from
			if a.cross(b) < -1e-9:
				return false
			a = b
		return true

	## A point that sees the whole outline, or INF. Found by cutting a rectangle down
	## to the part that lies on the inner side of every edge.
	func _view_point(outline: PackedVector2Array) -> Vector2:
		var box := Rect2(outline[0], Vector2.ZERO)
		for p in outline:
			box = box.expand(p)
		var area := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		var a := outline[outline.size() - 1]
		for b in outline:
			var dir := (b - a).normalized()
			if dir != Vector2.ZERO:
				var next := PackedVector2Array()
				var q := area[area.size() - 1]
				var dq := dir.cross(q - a)
				for r in area:
					var dr := dir.cross(r - a)
					if (dq > 0.0) != (dr > 0.0):
						next.append(q.lerp(r, dq / (dq - dr)))
					if dr > 0.0:
						next.append(r)
					q = r
					dq = dr
				if next.size() < 3:
					return Vector2.INF
				area = next
			a = b
		var sum := Vector2.ZERO
		for p in area:
			sum += p
		return sum / area.size()

	## Holes furthest right first, each starting at its rightmost point, so each finds a clear way out.
	func _sorted_holes(holes: Array) -> Array[PackedInt32Array]:
		var out: Array[PackedInt32Array] = []
		for loop: PackedInt32Array in holes:
			var right := 0
			for i in loop.size():
				if flat[seg_from[loop[i]]].x > flat[seg_from[loop[right]]].x:
					right = i
			out.append(loop.slice(right) + loop.slice(0, right))
		out.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return flat[seg_from[a[0]]].x > flat[seg_from[b[0]]].x)
		return out

	## Joins a hole to the outline with a slit, making one outline.
	func _bridge(ids: PackedInt32Array, hole: PackedInt32Array) -> PackedInt32Array:
		var from := flat[hole[0]]
		var best := 0
		var best_d := INF
		for i in ids.size():
			var p := flat[ids[i]]
			var d := from.distance_squared_to(p)
			if d >= best_d or not _opens_towards(ids, i, from):
				continue
			var clear := true
			for j in ids.size():
				var a := ids[j]
				var b := ids[(j + 1) % ids.size()]
				if a != ids[i] and b != ids[i] and _crosses(from, p, flat[a], flat[b]):
					clear = false
					break
			for j in hole.size():
				var a := hole[j]
				var b := hole[(j + 1) % hole.size()]
				if clear and a != hole[0] and b != hole[0] and _crosses(from, p, flat[a], flat[b]):
					clear = false
			if clear:
				best = i
				best_d = d
		var out := ids.slice(0, best + 1)
		out.append_array(hole)
		out.append(hole[0])
		out.append_array(ids.slice(best))
		return out

	func _opens_towards(ids: PackedInt32Array, i: int, to: Vector2) -> bool:
		var p := flat[ids[i]]
		var a := flat[ids[posmod(i - 1, ids.size())]]
		var b := flat[ids[(i + 1) % ids.size()]]
		var after := (b - p).cross(to - p) > 0.0
		var before := (p - a).cross(to - p) > 0.0
		return (after and before) if (p - a).cross(b - p) >= 0.0 else (after or before)

	func _crosses(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
		return ((b - a).cross(c - a) > 0.0) != ((b - a).cross(d - a) > 0.0) \
				and ((d - c).cross(a - c) > 0.0) != ((d - c).cross(b - c) > 0.0)

	## Cuts corners off the outline until nothing is left. If no clean corner exists it
	## gives up, or with `force` takes the most open one so the face always ends up closed.
	func _clip_ears(ids: PackedInt32Array, force := false) -> PackedInt32Array:
		var out := PackedInt32Array()
		var left := ids.duplicate()
		var i := 0
		var tried := 0
		while left.size() > 3:
			var n := left.size()
			i = i % n
			var ia := left[(i + n - 1) % n]
			var ib := left[i]
			var ic := left[(i + 1) % n]
			if tried < n and not _is_ear(left, ia, ib, ic):
				i += 1
				tried += 1
				continue
			if tried >= n:
				if not force:
					return PackedInt32Array()
				i = _widest_corner(left)
				ia = left[(i + n - 1) % n]
				ib = left[i]
				ic = left[(i + 1) % n]
			out.append_array(PackedInt32Array([ia, ib, ic]))
			left.remove_at(i)
			tried = 0
			# Skip one corner so triangles stay plump instead of fanning out.
			i += 1
		out.append_array(left)
		return out

	func _is_ear(left: PackedInt32Array, ia: int, ib: int, ic: int) -> bool:
		var a := flat[ia]
		var b := flat[ib]
		var c := flat[ic]
		if (b - a).cross(c - b) <= 1e-12:
			return false
		for id in left:
			var p := flat[id]
			if (b - a).cross(p - a) >= 0.0 and (c - b).cross(p - b) >= 0.0 and (a - c).cross(p - c) >= 0.0 \
					and p != a and p != b and p != c:
				return false
		return true

	func _widest_corner(left: PackedInt32Array) -> int:
		var n := left.size()
		var best := 0
		var most := -INF
		for i in n:
			var a := flat[left[(i + n - 1) % n]]
			var b := flat[left[i]]
			var c := flat[left[(i + 1) % n]]
			var turn := (b - a).normalized().cross((c - b).normalized())
			if turn > most:
				most = turn
				best = i
		return best

	## Builds the finished parts. When it is known that each side is in one piece the
	## search for separate bits is skipped.
	func collect(whole_sides: bool) -> Array[SliceMesh]:
		var center := center_sum / absf(total_area) if absf(total_area) > 1e-9 else solid[0]
		var parts: Array[SliceMesh] = []
		if whole_sides:
			parts = [_build(upper, true), _build(lower, false)]
			var small := 0 if upper.size() < lower.size() else 1
			parts[small].volume = parts[small].measure_volume()
			parts[1 - small].volume = src.volume - parts[small].volume
		else:
			for side in 2:
				for tris in _separate(upper if side == 0 else lower):
					parts.append(_build(tris, side == 0))
					parts[-1].volume = parts[-1].measure_volume()
		for part in parts:
			part.cut_center = center
			part.cut_area = absf(total_area)
		return parts

	## Groups triangles that hang together. A shell that is inside out is a hollow
	## space, and stays with the largest part.
	func _separate(tris: PackedInt32Array) -> Array[PackedInt32Array]:
		var link := Slicer.link_points(src.point_count + flat.size(), pts, tris)
		var slot := {}
		var groups: Array[PackedInt32Array] = []
		var sizes := PackedFloat32Array()
		for t in range(0, tris.size(), 3):
			var r := Slicer.find_root(link, pts[tris[t]])
			var g: int = slot.get(r, -1)
			if g < 0:
				g = groups.size()
				slot[r] = g
				groups.append(PackedInt32Array())
				sizes.append(0.0)
			groups[g].append(tris[t])
			groups[g].append(tris[t + 1])
			groups[g].append(tris[t + 2])
			sizes[g] += pos[tris[t]].dot(pos[tris[t + 2]].cross(pos[tris[t + 1]]))
		var largest := 0
		for g in sizes.size():
			if sizes[g] > sizes[largest]:
				largest = g
		var out: Array[PackedInt32Array] = []
		for g in groups.size():
			if g != largest and sizes[g] <= 0.0:
				groups[largest].append_array(groups[g])
		for g in groups.size():
			if g == largest or sizes[g] > 0.0:
				out.append(groups[g])
		return out

	## Copies only the vertices these triangles use.
	func _build(tris: PackedInt32Array, is_above: bool) -> SliceMesh:
		var out := SliceMesh.new()
		var moved := PackedInt32Array()
		moved.resize(pos.size())
		moved.fill(-1)
		var used := PackedInt32Array()
		var count := 0
		for i in tris.size():
			var v := tris[i]
			var m := moved[v]
			if m < 0:
				m = count
				moved[v] = m
				used.append(v)
				count += 1
			tris[i] = m
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var q := PackedInt32Array()
		p.resize(count)
		n.resize(count)
		c.resize(count)
		q.resize(count)
		var new_point := PackedInt32Array()
		new_point.resize(src.point_count + flat.size())
		new_point.fill(-1)
		var point_total := 0
		for i in count:
			var v := used[i]
			p[i] = pos[v]
			n[i] = nrm[v]
			c[i] = col[v]
			var old := pts[v]
			var id := new_point[old]
			if id < 0:
				id = point_total
				new_point[old] = id
				point_total += 1
			q[i] = id
		out.triangles = tris
		out.positions = p
		out.normals = n
		out.colors = c
		out.points = q
		out.point_count = point_total
		out.above = is_above
		out.root = new_point[src.root] if src.root >= 0 else -1
		return out
