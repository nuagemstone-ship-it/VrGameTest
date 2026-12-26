class_name WorldPlants
extends RefCounted
## The plants of the layout: one PlantKind for each area they stand in, because each area sleeps by itself.
## open() makes them on the main thread. After that any thread may use make().

static var _kinds: Dictionary[String, PlantKind] = {}


static func is_plant(model: String) -> bool:
	return PlantKinds.TABLE.has(StringName(model))


## Main thread only. `layer` is the one it sleeps with. `copies` hang end to end as one long plant.
static func open(model: String, area: StringName, layer: int, copies: int) -> void:
	var key := _key(model, area, copies)
	if _kinds.has(key):
		return
	var kind: PlantKind = PlantKinds.named(StringName(model)).duplicate()
	kind.sleeps = layer if area != &"farm" else -1
	if copies > 1:
		kind.model = null
		kind.mesh = _chain(WorldModels.find(model, area).mesh, copies)
	kind.prepare()
	_kinds[key] = kind


static func make(model: String, area: StringName, copies: int) -> Plant:
	var plant := Plant.new()
	plant.kind = _kinds[_key(model, area, copies)]
	return plant


## Materials of all plants of an area.
static func paints(area: StringName) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for key in _kinds:
		if key.get_slice(" ", 1) == area:
			out.append(_kinds[key].material)
	return out


static func _key(model: String, area: StringName, copies: int) -> String:
	return "%s %s %d" % [model, area, copies]


## The same hanging model several times, each starting where the last one ends.
static func _chain(mesh: ArrayMesh, copies: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	var step := mesh.get_aabb().position.y
	for i in copies:
		st.append_from(mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0, step * i, 0)))
	return st.commit()
