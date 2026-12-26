extends SceneTree
## godot --headless --xr-mode off -s tests/gameplay_slicer_test.gd
## Cuts many shapes along random planes and checks nothing is lost and nothing is left open.

var _failed := false
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 7
	var shapes := {
		"sphere": _mesh(SphereMesh.new()), "box": _mesh(BoxMesh.new()), "capsule": _mesh(CapsuleMesh.new()),
		"torus": _mesh(TorusMesh.new()), "mushroom": Placeholder.mushroom(), "bulb": Placeholder.bulb(),
		"star": _star(), "hollow ball": _hollow(),
	}
	for name: String in shapes:
		_random_cuts(name, shapes[name], 60)
	for id: StringName in PlantKinds.TABLE:
		_random_cuts(id, PlantKinds.named(id).mesh, 30)
		_check("%s is the artist's model, in one piece" % id, PlantKinds.named(id).model != null and PlantKinds.named(id).data.connected)
	_exact_planes()
	_separate_bits()
	_hollow_faces()
	_two_surfaces()
	_many_pieces()
	quit(1 if _failed else 0)


func _random_cuts(name: String, mesh: ArrayMesh, count: int) -> void:
	var src := SliceMesh.from_mesh(mesh)
	var worst := 0.0
	var open := 0
	var overlap := 0.0
	var hits := 0
	_check(name + " starts closed", _is_closed(mesh) and src.volume > 0.0)
	var box := src.aabb()
	for i in count:
		var n := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		var at := box.get_center() + (Vector3(_rng.randf(), _rng.randf(), _rng.randf()) - Vector3.ONE * 0.5) * box.size * 0.8
		var parts := Slicer.cut(src, Plane(n, at))
		if parts.is_empty():
			continue
		hits += 1
		var sum := 0.0
		for part in parts:
			var v := part.measure_volume()
			sum += v
			worst = maxf(worst, absf(v - part.volume) / src.volume)
			if not _is_closed(part.to_mesh(null)):
				open += 1
			overlap = maxf(overlap, absf(_face_area(part) / part.cut_area - 1.0) if parts.size() == 2 else 0.0)
		worst = maxf(worst, absf(sum - src.volume) / src.volume)
	_check("%s: %d cuts, volume off by %.5f%%, %d open, cut face area off by %.4f%%" % [name, hits, worst * 100.0, open, overlap * 100.0],
			hits > count / 2 and worst < 0.0005 and open == 0 and overlap < 0.001)


## Planes laid exactly through vertices, along edges and along faces.
func _exact_planes() -> void:
	var box := BoxMesh.new()
	box.subdivide_width = 3
	box.subdivide_height = 3
	box.subdivide_depth = 3
	var src := SliceMesh.from_mesh(_mesh(box))
	var ok := true
	for n: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3(1, 1, 0).normalized(), Vector3(1, 1, 1).normalized(), Vector3(1, 0, -1).normalized()]:
		for d: float in [0.0, 0.25, -0.25]:
			var parts := Slicer.cut(src, Plane(n, d))
			var sum := 0.0
			for part in parts:
				sum += part.measure_volume()
				ok = ok and _is_closed(part.to_mesh(null))
			ok = ok and parts.size() == 2 and absf(sum - 1.0) < 0.001
	_check("planes exactly through vertices, edges and diagonals", ok)
	_check("a plane lying on a side is a miss", Slicer.cut(src, Plane(Vector3.UP, 0.5)).is_empty())
	_check("a plane beside the shape is a miss", Slicer.cut(src, Plane(Vector3.UP, 2.0)).is_empty())
	var ball := SliceMesh.from_mesh(_mesh(SphereMesh.new()))
	_check("ball cut through its own ring of vertices", Slicer.cut(ball, Plane(Vector3.UP, 0.0)).size() == 2)


func _separate_bits() -> void:
	var torus := SliceMesh.from_mesh(_mesh(TorusMesh.new()))
	_check("ring cut across the middle falls into 2 arcs", Slicer.cut(torus, Plane(Vector3.RIGHT, 0.0)).size() == 2)
	var arc := Slicer.cut(torus, Plane(Vector3.RIGHT, 0.0))[0]
	_check("arc cut across both legs gives 3 bits", Slicer.cut(arc, Plane(Vector3.RIGHT, arc.aabb().get_center().x)).size() == 3)


func _hollow_faces() -> void:
	var src := SliceMesh.from_mesh(_hollow())
	var parts := Slicer.cut(src, Plane(Vector3(0.2, 1, 0.1).normalized(), 0.0))
	_check("hollow ball gives 2 bowls", parts.size() == 2 and absf(_face_area(parts[0]) / parts[0].cut_area - 1.0) < 0.001)
	var off := Slicer.cut(src, Plane(Vector3.UP, 0.42))
	_check("the hollow stays inside when the cut misses it", off.size() == 2 and absf(off[0].volume + off[1].volume - src.volume) < 0.001)


func _two_surfaces() -> void:
	var inside := StandardMaterial3D.new()
	var parts := Slicer.slice(_mesh(SphereMesh.new()), Plane(Vector3.UP, 0.1), inside)
	_check("Slicer.slice gives 2 meshes with a separate inside surface",
			parts.size() == 2 and parts[0].get_surface_count() == 2 and parts[0].surface_get_material(1) == inside)
	var again := Slicer.slice(parts[0], Plane(Vector3.RIGHT, 0.05), inside)
	_check("and they can be sliced again", again.size() == 2 and _is_closed(again[0]) and again[0].surface_get_material(1) == inside)


func _many_pieces() -> void:
	var src := SliceMesh.from_mesh(Placeholder.mushroom())
	var pieces: Array[SliceMesh] = [src]
	var start := Time.get_ticks_msec()
	var tries := 0
	while pieces.size() < 200 and tries < 2000:
		tries += 1
		pieces.sort_custom(func(a: SliceMesh, b: SliceMesh) -> bool: return a.volume > b.volume)
		var n := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		var parts := Slicer.cut(pieces[0], Plane(n, pieces[0].aabb().get_center()))
		if parts.size() >= 2:
			pieces.remove_at(0)
			pieces.append_array(parts)
	var sum := 0.0
	var open := 0
	var tris := 0
	for p in pieces:
		sum += p.measure_volume()
		tris += p.triangles.size() / 3
		if not _is_closed(p.to_mesh(null)):
			open += 1
	_check("cut into %d pieces in %d ms, volume off by %.4f%%, %d open, %d -> %d triangles" % [pieces.size(), Time.get_ticks_msec() - start,
			absf(sum / src.volume - 1.0) * 100.0, open, src.triangles.size() / 3, tris], pieces.size() >= 200 and absf(sum / src.volume - 1.0) < 0.001 and open == 0)


## Area of the newest cut face, measured from its triangles without cancelling overlaps.
func _face_area(part: SliceMesh) -> float:
	var sum := 0.0
	for t in range(0, part.triangles.size(), 3):
		if part.colors[part.triangles[t]].a < 0.25:
			var a := part.positions[part.triangles[t]]
			sum += (part.positions[part.triangles[t + 1]] - a).cross(part.positions[part.triangles[t + 2]] - a).length() * 0.5
	return sum


## Reads the finished mesh back and checks every edge is used as often one way as the other.
func _is_closed(mesh: ArrayMesh) -> bool:
	var seen := {}
	var balance := {}
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids := PackedInt32Array()
		for p in pos:
			var key := Vector3i((p * 1e5).round())
			if not seen.has(key):
				seen[key] = seen.size()
			ids.append(seen[key])
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, index.size(), 3):
			for k in 3:
				var a := ids[index[t + k]]
				var b := ids[index[t + (k + 1) % 3]]
				var edge := Vector2i(mini(a, b), maxi(a, b))
				if a != b:
					balance[edge] = balance.get(edge, 0) + (1 if a < b else -1)
	for edge: Vector2i in balance:
		if balance[edge] != 0:
			return false
	return true


func _mesh(primitive: PrimitiveMesh) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, primitive.get_mesh_arrays())
	return mesh


## A deep five-pointed star: concave from most sides.
func _star() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var at := func(i: int, y: float) -> Vector3:
		var r := 0.5 if i % 2 == 0 else 0.15
		return Vector3(cos(i * PI / 5.0) * r, y, sin(i * PI / 5.0) * r)
	for i in 10:
		var j := (i + 1) % 10
		for v: Vector3 in [Vector3(0, 0.2, 0), at.call(i, 0.2), at.call(j, 0.2), Vector3(0, -0.2, 0), at.call(j, -0.2), at.call(i, -0.2),
				at.call(i, 0.2), at.call(i, -0.2), at.call(j, 0.2), at.call(j, 0.2), at.call(i, -0.2), at.call(j, -0.2)]:
			st.add_vertex(v)
	st.generate_normals()
	st.index()
	return st.commit()


func _hollow() -> ArrayMesh:
	var outer := SphereMesh.new()
	var inner := SphereMesh.new()
	inner.radius = 0.35
	inner.height = 0.7
	inner.flip_faces = true
	var mesh := _mesh(outer)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, inner.get_mesh_arrays())
	return mesh


func _check(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed = _failed or not ok
