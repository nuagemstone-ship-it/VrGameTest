class_name Bed
extends Node3D
## A patch of soil that grows one kind of plant. Seeds poured from the hand fill it spot by spot.

signal planted(kind: PlantKind)
signal grown(kind: PlantKind)

const SOIL := Color(0.42, 0.24, 0.2)

## Where plants stand, in the bed's own space.
@export var spots: Array[Vector3] = [Vector3(-0.5, 0, 0), Vector3(0, 0, 0), Vector3(0.5, 0, 0)]
## The space above the soil, standing on the bed, where a hand pours.
@export var size := Vector3(1.7, 1.0, 0.9)

## What grows here. Set by the first seed.
var kind: PlantKind
var seeds := 0
var plants: Array[Plant] = []

var _mounds: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group(&"pour_target")
	for spot in spots:
		var mound := MeshInstance3D.new()
		mound.mesh = Placeholder.lathe([[0.0, -0.02, SOIL], [0.13, -0.02, SOIL], [0.12, 0.015, SOIL], [0.07, 0.045, SOIL], [0.0, 0.055, SOIL]], 12)
		mound.position = spot
		mound.visible = false
		add_child(mound)
		ToonLook.apply(mound)
		_mounds.append(mound)


## How many more seeds of this kind it wants.
func accepts(of_kind: PlantKind) -> int:
	if kind != null and kind.id != of_kind.id:
		return 0
	return spots.size() * of_kind.seeds_needed - seeds


func is_over(point: Vector3) -> bool:
	return AABB(Vector3(-size.x * 0.5, -0.1, -size.z * 0.5), size + Vector3.UP * 0.1).has_point(to_local(point))


func pour_point() -> Vector3:
	return _mounds[mini(plants.size(), _mounds.size() - 1)].global_position


func pour(of_kind: PlantKind) -> void:
	if accepts(of_kind) <= 0:
		return
	kind = of_kind
	seeds += 1
	@warning_ignore("integer_division")
	var spot := (seeds - 1) / kind.seeds_needed
	var share := float(seeds - spot * kind.seeds_needed) / kind.seeds_needed
	_mounds[spot].visible = true
	_mounds[spot].scale = Vector3.ONE * lerpf(0.5, 1.0, share)
	Sounds.play(self, &"scoop", _mounds[spot].global_position, 0.9 + 0.5 * share, -8.0)
	if share >= 1.0:
		_sprout(spot, 0.0)
		planted.emit(kind)


func _sprout(spot: int, done_already: float) -> void:
	var plant := Plant.new()
	plant.kind = kind
	plant.position = spots[spot]
	add_child(plant)
	plants.append(plant)
	if done_already < 1.0:
		plant.start_from_seed(done_already)
		plant.regrown.connect(grown.emit.bind(kind), CONNECT_ONE_SHOT)


## For the save file. Give it back to set_state() after loading.
func get_state() -> Dictionary:
	if kind == null:
		return {}
	var growth := []
	for plant in plants:
		growth.append(plant.growth() if plant.stump == null else 1.0)
	return {"kind": String(kind.id), "seeds": seeds, "growth": growth}


func set_state(saved: Dictionary, kinds: Dictionary[StringName, PlantKind]) -> void:
	for plant in plants:
		plant.queue_free()
	plants.clear()
	kind = kinds.get(StringName(saved.get("kind", "")))
	seeds = int(saved.get("seeds", 0)) if kind != null else 0
	for spot in spots.size():
		_mounds[spot].visible = kind != null and seeds > spot * kind.seeds_needed
	if kind != null:
		var growth: Array = saved.get("growth", [])
		for spot in growth.size():
			_sprout(spot, float(growth[spot]))
