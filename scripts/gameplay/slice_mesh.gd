class_name SliceMesh
extends RefCounted
## A closed mesh kept on the CPU in the form the Slicer works on.
## Vertices with the same position share one entry in `points`, so the shape
## stays closed even where normals or colours are split.
##
## Vertex colour doubles as the inside marker. Alpha 0.5 to 1 is skin: rgb is its colour,
## and alpha is the model's own alpha (1 is normal, 0 glows) squeezed into the upper half.
## Alpha 0 is a cut face: r runs from 0 at the skin to 1 in the middle, g and b are the
## position on the face (0.5 is the centre).

const WELD := 1e-5

var positions: PackedVector3Array
var normals: PackedVector3Array
var colors: PackedColorArray
## Welded point of each vertex.
var points: PackedInt32Array
var triangles: PackedInt32Array
var point_count := 0
## Welded point that holds a plant to the ground, or -1 if this part is loose.
var root := -1
var volume := 0.0
## False when the mesh is made of several shells that do not touch.
var connected := true

## Filled in by the Slicer on the parts it returns.
var above := false
var cut_center := Vector3.ZERO
var cut_area := 0.0


## Reads every surface of a mesh. A surface using the `inside` material counts as cut faces.
static func from_mesh(mesh: Mesh, inside: Material = null) -> SliceMesh:
	var out := SliceMesh.new()
	for s in mesh.get_surface_count():
		out._add_surface(mesh.surface_get_arrays(s), inside != null and mesh.surface_get_material(s) == inside)
	out._weld()
	out.volume = out.measure_volume()
	out.connected = out._is_connected()
	return out


func _add_surface(arrays: Array, is_inside: bool) -> void:
	var base := positions.size()
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	positions.append_array(pos)
	normals.append_array(arrays[Mesh.ARRAY_NORMAL])
	var col := PackedColorArray()
	if arrays[Mesh.ARRAY_COLOR] != null:
		col = arrays[Mesh.ARRAY_COLOR]
	else:
		col.resize(pos.size())
		col.fill(Color.WHITE)
	for i in col.size():
		col[i].a = 0.0 if is_inside else 0.5 + 0.5 * col[i].a
	colors.append_array(col)
	if arrays[Mesh.ARRAY_INDEX] != null:
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			triangles.append(base + i)
	else:
		for i in pos.size():
			triangles.append(base + i)


func _weld() -> void:
	var seen := {}
	var first := PackedVector3Array()
	points.resize(positions.size())
	for v in positions.size():
		var p := positions[v]
		var key := Vector3i((p / WELD).round())
		var id: int = seen.get(key, -1)
		if id < 0:
			id = first.size()
			seen[key] = id
			first.append(p)
		points[v] = id
		positions[v] = first[id]
	point_count = first.size()
	# Triangles squashed flat by the weld are of no use.
	var kept := PackedInt32Array()
	for t in range(0, triangles.size(), 3):
		var a := points[triangles[t]]
		var b := points[triangles[t + 1]]
		var c := points[triangles[t + 2]]
		if a != b and b != c and c != a:
			kept.append(triangles[t])
			kept.append(triangles[t + 1])
			kept.append(triangles[t + 2])
	triangles = kept


## Marks the point closest to the model's origin as the root.
func root_at_origin() -> void:
	var best := INF
	for v in positions.size():
		var d := positions[v].length_squared()
		if d < best:
			best = d
			root = points[v]


func measure_volume() -> float:
	var six := 0.0
	var pos := positions
	for t in range(0, triangles.size(), 3):
		six += pos[triangles[t]].dot(pos[triangles[t + 2]].cross(pos[triangles[t + 1]]))
	return six / 6.0


func _is_connected() -> bool:
	var link := Slicer.link_points(point_count, points, triangles)
	var first := -1
	for v in triangles:
		var r := Slicer.find_root(link, points[v])
		if first < 0:
			first = r
		elif r != first:
			return false
	return true


func aabb() -> AABB:
	if positions.is_empty():
		return AABB()
	var low := positions[0]
	var high := low
	for p in positions:
		low = low.min(p)
		high = high.max(p)
	return AABB(low, high - low)


## A copy moved, turned or evenly scaled.
func transformed(by: Transform3D) -> SliceMesh:
	var out := SliceMesh.new()
	out.positions = by * positions
	out.normals = normals if by.basis.orthonormalized().is_equal_approx(Basis.IDENTITY) \
			else Transform3D(by.basis.orthonormalized(), Vector3.ZERO) * normals
	out.colors = colors
	out.points = points
	out.triangles = triangles
	out.point_count = point_count
	out.root = root
	out.volume = volume * absf(by.basis.determinant())
	out.connected = connected
	out.above = above
	out.cut_center = by * cut_center
	out.cut_area = cut_area * pow(absf(by.basis.determinant()), 2.0 / 3.0)
	return out


## With one material the whole piece is a single surface, which is what the game uses:
## half the draw calls, and shaders/plant.gdshader colours the cut faces by itself.
## Give an `inside` material to get the cut faces as their own surface.
func to_mesh(skin: Material, inside: Material = null) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if inside == null:
		_add_to(mesh, triangles, colors, skin)
		return mesh
	# Any shader may be used on the outside, so it gets the model's own alpha back.
	var plain := colors.duplicate()
	for i in plain.size():
		plain[i].a = maxf(0.0, plain[i].a * 2.0 - 1.0)
	var outer := PackedInt32Array()
	var inner := PackedInt32Array()
	for t in range(0, triangles.size(), 3):
		if colors[triangles[t]].a > 0.25:
			outer.append_array(triangles.slice(t, t + 3))
		else:
			inner.append_array(triangles.slice(t, t + 3))
	_add_to(mesh, outer, plain, skin)
	_add_to(mesh, inner, plain, inside)
	return mesh


func _add_to(mesh: ArrayMesh, tris: PackedInt32Array, paint: PackedColorArray, material: Material) -> void:
	if tris.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = paint
	arrays[Mesh.ARRAY_INDEX] = tris
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


## Up to 30 outermost points, enough for a simple convex collision shape.
func hull_points() -> PackedVector3Array:
	var box := aabb()
	var center := box.get_center()
	var inv := Vector3.ONE / box.size.max(Vector3.ONE * 0.001)
	var far := PackedFloat32Array()
	far.resize(30)
	far.fill(-1.0)
	var pick := PackedInt32Array()
	pick.resize(30)
	pick.fill(-1)
	# Big meshes are sampled: the shape only has to tumble well.
	@warning_ignore("integer_division")
	var step := maxi(1, positions.size() / 700)
	for v in range(0, positions.size(), step):
		var p := (positions[v] - center) * inv
		var a := p.abs()
		var slot := (1 if p.x > 0.0 else 0) + (2 if p.y > 0.0 else 0) + (4 if p.z > 0.0 else 0)
		slot += 0 if a.x >= a.y and a.x >= a.z else (8 if a.y >= a.z else 16)
		var d := p.length_squared()
		if d > far[slot]:
			far[slot] = d
			pick[slot] = v
		# The six ends of the box, so flat sides keep their place.
		var axis := a.max_axis_index()
		slot = 24 + axis * 2 + (1 if p[axis] > 0.0 else 0)
		if a[axis] > far[slot]:
			far[slot] = a[axis]
			pick[slot] = v
	var out := PackedVector3Array()
	var used := {}
	for v in pick:
		if v >= 0 and not used.has(points[v]):
			used[points[v]] = true
			out.append(positions[v])
	return out


## Every triangle written out, for a collision shape that follows the surface.
func faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(triangles.size())
	for i in triangles.size():
		out[i] = positions[triangles[i]]
	return out
