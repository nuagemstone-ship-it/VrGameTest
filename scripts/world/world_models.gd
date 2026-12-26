class_name WorldModels
extends RefCounted
## Finds the model for a name in the layout, in the colours of its area, with its solid shape.
## Both the look and what hands touch come from the file.
## Two steps: open() reads the files on the main thread, because only that may ask the renderer for the
## points of a mesh. After that any thread may find() them, since nothing changes any more.

const FOLDER := "res://assets/models/"
## Which file is used for which name. Swap the whole cave kit there, without touching code.
const KIT := "res://scripts/world/layout/kit.json"

## By area and name of the layout. Several names may share a file.
static var _known: Dictionary[String, Model] = {}
static var _by_path: Dictionary[String, Model] = {}
static var _kit: Dictionary = {}


class Model:
	## Name of the file, or empty for a stand-in.
	var path := ""
	var mesh: ArrayMesh
	## Triangles of the solid shape.
	var faces: PackedVector3Array
	## The drawn surface, as in Mesh.surface_get_arrays().
	var arrays: Array
	## Coarser and coarser triangles for far away: [edge length, PackedInt32Array], made by Godot's importer.
	var coarse: Array[Array] = []


static func _table() -> Dictionary:
	if _kit.is_empty():
		_kit = (load(KIT) as JSON).data
	return _kit


## A number about a model from the kit table, 0 if it has none.
static func kit(what: String, model: String) -> float:
	return (_table()[what] as Dictionary).get(model, 0.0)


## What it sounds and feels like under a hand.
static func surface(model: String) -> StringName:
	if (_table().soft as Array).has(model):
		return &"plant"
	return &"wood" if (_table().wood as Array).has(model) else &"stone"


## Path of the model in this area, or empty if there is no such file.
static func path_of(model: String, area: StringName) -> String:
	var here: Dictionary = (_table().files as Dictionary).get(String(area), {})
	var path := FOLDER + String(here.get(model, model)) + ".glb"
	return path if ResourceLoader.exists(path) else ""


## Main thread only.
static func open(model: String, area: StringName) -> void:
	var key := area + "/" + model
	if _known.has(key):
		return
	var path := path_of(model, area)
	if path != "" and not _by_path.has(path):
		_by_path[path] = _read(path)
	_known[key] = _stand_in(model) if path == "" else _by_path[path]


## A model that was opened before, or null.
static func find(model: String, area: StringName) -> Model:
	return _known.get(area + "/" + model)


## Frees the memory of models that were only needed while building.
static func forget() -> void:
	_known.clear()
	_by_path.clear()


static func _read(path: String) -> Model:
	var out := Model.new()
	out.path = path
	var scene := (load(path) as PackedScene).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if out.mesh == null:
			out.mesh = node.mesh
	for node: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
		var solid := node.shape as ConcavePolygonShape3D
		if solid != null and out.faces.is_empty():
			out.faces = node.transform * solid.get_faces()
	scene.free()
	if out.faces.is_empty():
		out.faces = out.mesh.get_faces()
	out.arrays = out.mesh.surface_get_arrays(0)
	var surface := RenderingServer.mesh_get_surface(out.mesh.get_rid(), 0)
	for lod: Dictionary in surface.get("lods", []):
		var bytes: PackedByteArray = lod.index_data
		var order := PackedInt32Array()
		if surface.vertex_count > 65535:
			order = bytes.to_int32_array()
		else:
			order.resize(bytes.size() >> 1)
			for i in order.size():
				order[i] = bytes.decode_u16(i * 2)
		out.coarse.append([lod.edge_length, order])
	return out


## The coarsest triangles whose edges are not longer than this.
static func order_for(model: Model, edge: float) -> PackedInt32Array:
	var order: PackedInt32Array = model.arrays[Mesh.ARRAY_INDEX]
	for step in model.coarse:
		if step[0] <= edge:
			order = step[1]
	return order


## A plain block for a file that is missing, so the rest of the world still stands.
static func _stand_in(model: String) -> Model:
	push_warning("No model called %s" % model)
	var st := SurfaceTool.new()
	st.create_from(BoxMesh.new(), 0)
	var white := st.commit_to_arrays()
	white[Mesh.ARRAY_TANGENT] = null
	white[Mesh.ARRAY_TEX_UV] = null
	white[Mesh.ARRAY_TEX_UV2] = null
	var colors := PackedColorArray()
	colors.resize((white[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(Color.WHITE)
	white[Mesh.ARRAY_COLOR] = colors
	var out := Model.new()
	out.mesh = ArrayMesh.new()
	out.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, white)
	out.faces = out.mesh.get_faces()
	out.arrays = white
	return out
