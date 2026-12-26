class_name WorldPlants
extends RefCounted
## Makes the plants of the layout with the gameplay coder's Plant and PlantKinds.
## They are looked up by path, so the world also stands without them, with plain shapes for plants.

const PLANT := "res://scripts/gameplay/plant.gd"
const KINDS := "res://scripts/gameplay/plant_kinds.gd"

static var _kinds: Dictionary[String, Resource] = {}
static var _lock := Mutex.new()


static func is_plant(model: String) -> bool:
	return model.begins_with("crop_") or model.begins_with("mushroom_")


## Reads the plain kind once. On the main thread, because everybody shares it.
static func prepare(model: String) -> void:
	if ResourceLoader.exists(KINDS):
		(load(KINDS) as GDScript).named(StringName(model))


## A plant that sleeps with its layer. `copies` hang end to end as one long plant.
static func make(model: String, area: StringName, layer: int, copies: int) -> CollisionObject3D:
	if not ResourceLoader.exists(PLANT):
		return null
	var plant: CollisionObject3D = (load(PLANT) as GDScript).new()
	plant.set(&"kind", _kind(model, area, layer, copies))
	return plant


## Materials of all plants of an area.
static func paints(area: StringName) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	_lock.lock()
	for key in _kinds:
		if key.get_slice(" ", 1) == area:
			out.append(_kinds[key].get(&"material"))
	_lock.unlock()
	return out


static func _kind(model: String, area: StringName, layer: int, copies: int) -> Resource:
	var key := "%s %s %d" % [model, area, copies]
	_lock.lock()
	if not _kinds.has(key):
		var plain: Resource = (load(KINDS) as GDScript).named(StringName(model))
		var kind := plain.duplicate()
		kind.set(&"sleeps", layer if area != &"farm" else -1)
		if copies > 1:
			kind.set(&"model", null)
			kind.set(&"mesh", _chain(WorldModels.find(model, area).mesh, copies))
		kind.call(&"prepare")
		_kinds[key] = kind
	var found := _kinds[key]
	_lock.unlock()
	return found


## The same hanging model several times, each starting where the last one ends.
static func _chain(mesh: ArrayMesh, copies: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	var step := mesh.get_aabb().position.y
	for i in copies:
		st.append_from(mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0, step * i, 0)))
	return st.commit()
