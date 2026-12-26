class_name Knot
extends Node3D
## A bud on the giant root that drinks seeds, GAME_PLAN 8.2. It takes any plant of its layer.
## Goes as a child on the small bed that World makes.

signal filled
signal poured

const SEEDS := 10
const PLACE := Vector3(0, 0.36, 0)
const RADIUS := 0.24
const REACH := 0.6
const KINDS: Array[Array] = [
	[],
	[&"mushroom_cap", &"crop_glowbulb", &"mushroom_tower"],
	[&"crop_vine", &"mushroom_puff", &"crop_spiral"],
	[&"crop_crystalroot", &"crop_melon"],
]

var layer := 1
var color := Color.WHITE
var is_open := false
var seeds := 0

var _ball := MeshInstance3D.new()
var _shine := StandardMaterial3D.new()
var _rim := ShaderMaterial.new()
var _swell := 0.0


func _ready() -> void:
	add_to_group(Harvest.TARGET_GROUP)
	var ball := SphereMesh.new()
	ball.radius = RADIUS
	ball.height = RADIUS * 2.0
	ball.radial_segments = 20
	ball.rings = 10
	_shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shine.disable_fog = true
	ball.material = _shine
	_ball.mesh = ball
	_ball.position = PLACE
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ball)
	var visual := get_parent().get_node_or_null(^"Visual") as MeshInstance3D
	if visual != null:
		_rim.shader = preload("res://shaders/outline.gdshader")
		var paint: ShaderMaterial = visual.material_override.duplicate()
		paint.next_pass = _rim
		visual.material_override = paint
	_show()


func is_full() -> bool:
	return seeds >= SEEDS


func set_seeds(count: int) -> void:
	seeds = clampi(count, 0, SEEDS)
	_show()


func accepts(kind: PlantKind) -> int:
	return SEEDS - seeds if is_open and KINDS[layer].has(kind.id) else 0


func is_over(point: Vector3) -> bool:
	return point.distance_to(_ball.global_position) < REACH


func pour_point(_kind: PlantKind) -> Vector3:
	return _ball.global_position


func pour(_kind: PlantKind) -> void:
	if is_full():
		return
	seeds += 1
	_swell = 1.0
	poured.emit()
	if is_full():
		filled.emit()


func beat() -> void:
	_swell = maxf(_swell, 0.5)


func _process(delta: float) -> void:
	if _swell > 0.0:
		_swell = move_toward(_swell, 0.0, delta * 3.0)
		_show()


func _show() -> void:
	var full := float(seeds) / SEEDS
	_ball.scale = Vector3.ONE * (lerpf(0.45, 1.0, full) * (1.0 + 0.18 * _swell))
	# Deep while it is thirsty, bright when it has had enough.
	_shine.albedo_color = color.darkened(0.45).lerp(color.lightened(0.35), full)
	_rim.set_shader_parameter(&"line_color", color)
	_rim.set_shader_parameter(&"thickness", 0.004 if is_full() else 0.012)
