class_name Bed
extends Node3D
## A planting bed. Every spot wants one kind of plant and shows it as a tiny seedling.
## Seeds poured from the hand swell the seedling, and the last one makes it grow up.

signal spot_filled(spot: int)
signal filled

const MODEL := "res://assets/models/farm_bed.glb"
const SEEDLING_SIZE := 0.12
const GROW_SECONDS := 2.4
const POUR_REACH := 0.6
## Every bed on the farm but the first has this size.
const FARM_SCALE := 1.5

## The plant each spot wants, by its name in PlantKinds.
@export var wants: Array[StringName] = [&"mushroom_cap"]
@export var seeds_needed := 10
## Where plants stand, in the bed's own space. As many as `wants` are used.
@export var spots: Array[Vector3] = [Vector3(-0.45, 0.33, 0), Vector3(0, 0.33, 0), Vector3(0.45, 0.33, 0)]
## A bed that is not open yet wants nothing.
@export var is_open := true
## Off when something else draws the bed. Give that thing `paint` then.
@export var draws_itself := true
## Half the width and depth of the soil.
@export var soil := Vector2(0.75, 0.45)
## The outline shines in this colour while the bed still wants seeds.
@export var rim_color := Color("#ffb45a")

var paint: ShaderMaterial

var _slots: Array[Slot] = []
var _rim := ShaderMaterial.new()


class Slot:
	var kind: PlantKind
	var place: Vector3
	var seeds := 0
	var plant: Plant
	var seedling: MeshInstance3D


func _ready() -> void:
	add_to_group(&"pour_target")
	paint = ToonLook.paint().duplicate()
	_rim.shader = preload("res://shaders/outline.gdshader")
	_rim.set_shader_parameter(&"line_color", rim_color)
	_rim.set_shader_parameter(&"thickness", 0.009)
	paint.next_pass = _rim
	if draws_itself:
		var visual: Node3D
		if ResourceLoader.exists(MODEL):
			visual = (load(MODEL) as PackedScene).instantiate()
		else:
			visual = Placeholder.box(Vector3(1.6, 0.33, 1.0), Color(0.42, 0.24, 0.2))
		add_child(visual)
		ToonLook.apply(visual, paint)
	for i in wants.size():
		var slot := Slot.new()
		slot.kind = PlantKinds.named(wants[i])
		slot.place = spots[i]
		slot.seedling = MeshInstance3D.new()
		slot.seedling.mesh = slot.kind.mesh
		add_child(slot.seedling)
		_slots.append(slot)
		_show_seedling(slot)


func is_full() -> bool:
	return _slots.all(func(slot: Slot) -> bool: return slot.seeds >= seeds_needed)


## How many more seeds of this kind it wants.
func accepts(kind: PlantKind) -> int:
	var sum := 0
	if not is_open:
		return sum
	for slot in _slots:
		if slot.kind.id == kind.id:
			sum += seeds_needed - slot.seeds
	return sum


## Close enough over the soil to pour.
func is_over(point: Vector3) -> bool:
	return global_position.y - 0.1 < point.y and _distance(point) < POUR_REACH


func _distance(point: Vector3) -> float:
	var at := to_local(point)
	var nearest := Vector3(clampf(at.x, -soil.x, soil.x), spots[0].y, clampf(at.z, -soil.y, soil.y))
	return to_global(nearest).distance_to(point)


func pour_point(kind: PlantKind) -> Vector3:
	var slot := _open_slot(kind)
	return to_global(slot.place) if slot != null else global_position


func _open_slot(kind: PlantKind) -> Slot:
	for slot in _slots:
		if slot.kind.id == kind.id and slot.seeds < seeds_needed:
			return slot
	return null


func pour(kind: PlantKind) -> void:
	var slot := _open_slot(kind)
	if slot == null:
		return
	slot.seeds += 1
	_show_seedling(slot)
	var tween := slot.seedling.create_tween()
	var size := slot.seedling.scale
	slot.seedling.scale = size * Vector3(1.2, 0.8, 1.2)
	tween.tween_property(slot.seedling, ^"scale", size, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if slot.seeds < seeds_needed:
		return
	_plant(slot).start_from_seed(GROW_SECONDS, _seedling_size(slot))
	spot_filled.emit(_slots.find(slot))
	if is_full():
		_show_rim()
		filled.emit()


## What it still wants stirs once, softly.
func nudge() -> void:
	for slot in _slots:
		if slot.seeds < seeds_needed:
			var tween := slot.seedling.create_tween()
			var size := slot.seedling.scale
			tween.tween_property(slot.seedling, ^"scale", size * 1.5, 0.4).set_trans(Tween.TRANS_SINE)
			tween.tween_property(slot.seedling, ^"scale", size, 0.8).set_trans(Tween.TRANS_SINE)
	var rim := create_tween()
	rim.tween_method(func(w: float) -> void: _rim.set_shader_parameter(&"thickness", w), 0.009, 0.022, 0.4)
	rim.tween_method(func(w: float) -> void: _rim.set_shader_parameter(&"thickness", w), 0.022, 0.009, 0.8)


func _seedling_size(slot: Slot) -> float:
	return lerpf(SEEDLING_SIZE, 0.35, float(slot.seeds) / seeds_needed)


## Plants keep their size in metres whatever the size of the bed.
func _plant_scale(slot: Slot) -> float:
	return slot.kind.bed_scale / global_basis.get_scale().x


func _show_seedling(slot: Slot) -> void:
	slot.seedling.visible = slot.seeds < seeds_needed
	slot.seedling.scale = Vector3.ONE * _seedling_size(slot) * _plant_scale(slot)
	# Hanging plants stand on their tip here.
	slot.seedling.position = slot.place - Vector3.UP * minf(0.0, slot.kind.bounds.position.y + 0.05) * slot.seedling.scale.x


func _show_rim() -> void:
	_rim.set_shader_parameter(&"line_color", Color(0.06, 0.04, 0.1) if is_full() else rim_color)
	_rim.set_shader_parameter(&"thickness", 0.0035 if is_full() else 0.009)


func _plant(slot: Slot) -> Plant:
	slot.plant = Plant.new()
	slot.plant.kind = slot.kind
	slot.plant.in_bed = true
	slot.plant.scale = Vector3.ONE * _plant_scale(slot)
	slot.plant.position = slot.place - Vector3.UP * minf(0.0, slot.kind.bounds.position.y + 0.05) * slot.plant.scale.x
	add_child(slot.plant)
	return slot.plant


func plants() -> Array[Plant]:
	var out: Array[Plant] = []
	for slot in _slots:
		if slot.plant != null:
			out.append(slot.plant)
	return out


## Seeds in each spot, for the save file.
func get_seeds() -> Array[int]:
	var out: Array[int] = []
	for slot in _slots:
		out.append(slot.seeds)
	return out


## Restores a save. Full spots stand grown at once and no signals are sent.
func set_seeds(saved: Array) -> void:
	for i in mini(saved.size(), _slots.size()):
		var slot := _slots[i]
		slot.seeds = clampi(int(saved[i]), 0, seeds_needed)
		if slot.plant != null:
			slot.plant.queue_free()
			slot.plant = null
		_show_seedling(slot)
		if slot.seeds >= seeds_needed:
			_plant(slot)
	_show_rim()
