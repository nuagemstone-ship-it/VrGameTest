class_name Hollow
extends Node3D
## A bed of your own, after the finale: it takes any plant, and gives it up again when the stump is cut
## at soil level. GAME_PLAN 8.5. Goes as a child on the small bed that World makes.

signal changed

const SEEDS := 10
const PLACE := Vector3(0, 0.33, 0)
const REACH := 0.7
const COLOR := Color("#fff1c4")
## A stump lower than this many times the plant's lowest one comes out with its root.
const LOW := 1.35

var is_open := false
var kind: PlantKind
var seeds := 0
var plant: Plant

var _seedling := MeshInstance3D.new()
var _rim := ShaderMaterial.new()


func _ready() -> void:
	add_to_group(Harvest.TARGET_GROUP)
	add_child(_seedling)
	var visual := get_parent().get_node_or_null(^"Visual") as MeshInstance3D
	if visual != null:
		_rim.shader = preload("res://shaders/outline.gdshader")
		_rim.set_shader_parameter(&"line_color", COLOR)
		var paint: ShaderMaterial = visual.material_override.duplicate()
		paint.next_pass = _rim
		visual.material_override = paint
	_show()


## The name of the plant and its seeds, for the save file.
func state() -> Array:
	return ["" if kind == null else String(kind.id), seeds]


func restore(saved: Array, open: bool) -> void:
	is_open = open
	_clear()
	if saved.size() == 2 and PlantKinds.TABLE.has(StringName(saved[0])):
		kind = PlantKinds.named(StringName(saved[0]))
		seeds = clampi(int(saved[1]), 0, SEEDS)
		if seeds >= SEEDS:
			_plant()
	_show()


## Any kind while it is empty, then more of the same.
func accepts(what: PlantKind) -> int:
	return SEEDS - seeds if is_open and (kind == null or kind.id == what.id) else 0


func is_over(point: Vector3) -> bool:
	return point.distance_to(global_transform * PLACE) < REACH


func pour_point(_what: PlantKind) -> Vector3:
	return global_transform * PLACE


func pour(what: PlantKind) -> void:
	if accepts(PlantKinds.named(what.id)) <= 0:
		return
	kind = PlantKinds.named(what.id)
	seeds += 1
	if seeds >= SEEDS:
		_plant().start_from_seed(Bed.GROW_SECONDS, 0.35)
		changed.emit()
	_show()


func _plant() -> Plant:
	plant = Plant.new()
	plant.kind = kind
	plant.in_bed = true
	plant.scale = Vector3.ONE * kind.bed_scale / global_basis.get_scale().x
	plant.position = _foot(plant.scale.x)
	plant.harvested.connect(_on_harvested)
	add_child(plant)
	return plant


## Hanging plants stand on their tip.
func _foot(size: float) -> Vector3:
	return PLACE - Vector3.UP * minf(0.0, kind.bounds.position.y + 0.05) * size


func _on_harvested(_kind: PlantKind) -> void:
	var left := plant.stump.aabb()
	if (left.end.y if kind.up > 0.0 else -left.position.y) > kind.stump_height * LOW:
		return
	PieceManager.of(self).juice(plant.global_position, Vector3.UP, kind.rind_color, 10.0)
	Sounds.play(self, &"pop", plant.global_position, 0.6)
	_clear()
	_show()
	changed.emit()


func _clear() -> void:
	if plant != null:
		plant.queue_free()
		plant = null
	kind = null
	seeds = 0


func _show() -> void:
	_seedling.visible = kind != null and seeds < SEEDS
	if _seedling.visible:
		var size := lerpf(0.12, 0.35, float(seeds) / SEEDS) * kind.bed_scale
		_seedling.mesh = kind.mesh
		_seedling.scale = Vector3.ONE * size
		_seedling.position = _foot(size)
	_rim.set_shader_parameter(&"thickness", 0.0035 if seeds >= SEEDS else 0.009)
