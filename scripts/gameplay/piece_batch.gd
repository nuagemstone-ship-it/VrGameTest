class_name PieceBatch
extends RefCounted
## Many loose pieces of one material drawn as a single mesh, outline and all: two draw calls
## however many there are. Every piece is moved by a bone of its own.
## The mesh is put together on a worker thread. Until it is ready the pieces draw themselves.

var material: Material
## Null where a piece has gone since.
var pieces: Array[LoosePiece] = []
var live := 0
var task := -1

var _sources: Array[SliceMesh] = []
var _mesh: ArrayMesh
var _bones := RID()
var _shown := RID()


func _init(of_pieces: Array[LoosePiece], with: Material) -> void:
	material = with
	pieces = of_pieces
	for piece in pieces:
		_sources.append(piece.data)
	task = WorkerThreadPool.add_task(_build, false, "batch pieces")


func _build() -> void:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var bones := PackedInt32Array()
	for i in _sources.size():
		var from := _sources[i]
		var start := positions.size()
		var next := order.size()
		positions.append_array(from.positions)
		normals.append_array(from.normals)
		colors.append_array(from.colors)
		order.resize(next + from.triangles.size())
		for v in from.triangles:
			order[next] = v + start
			next += 1
		# All four bones of a vertex are the same one, so whole runs can be filled at once.
		var run := PackedInt32Array()
		run.resize(from.positions.size() * 4)
		run.fill(i)
		bones.append_array(run)
	var weights := PackedFloat32Array()
	weights.resize(bones.size())
	weights.fill(0.25)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.surface_set_material(0, material)
	_sources.clear()


func is_built() -> bool:
	return task < 0 or WorkerThreadPool.is_task_completed(task)


func is_shown() -> bool:
	return _shown.is_valid()


## Takes over the drawing of the pieces that are still there.
func show(world: World3D) -> void:
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	_bones = RenderingServer.skeleton_create()
	RenderingServer.skeleton_allocate_data(_bones, pieces.size())
	_shown = RenderingServer.instance_create2(_mesh.get_rid(), world.scenario)
	RenderingServer.instance_attach_skeleton(_shown, _bones)
	# The pieces are all over the place, and there are only a few batches.
	RenderingServer.instance_set_custom_aabb(_shown, AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0))
	for i in pieces.size():
		var piece := pieces[i]
		if piece == null:
			_hide(i)
			continue
		live += 1
		if piece.batch != null:
			piece.batch.drop(piece)
		piece.batch = self
		piece.show_itself(false)
		RenderingServer.skeleton_bone_set_transform(_bones, i, piece.drawn_at())


## A piece is leaving. Also right while the mesh is still being built.
func drop(piece: LoosePiece) -> void:
	var i := pieces.find(piece)
	if i < 0:
		return
	pieces[i] = null
	if is_shown():
		live -= 1
		_hide(i)


func _hide(i: int) -> void:
	RenderingServer.skeleton_bone_set_transform(_bones, i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func follow() -> void:
	for i in pieces.size():
		var piece := pieces[i]
		if piece != null:
			RenderingServer.skeleton_bone_set_transform(_bones, i, piece.drawn_at())


func free_drawing() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	for rid in [_shown, _bones]:
		if rid.is_valid():
			RenderingServer.free_rid(rid)
	_shown = RID()
	_bones = RID()
