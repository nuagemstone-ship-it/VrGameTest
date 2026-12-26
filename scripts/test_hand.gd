class_name TestHand
extends XRController3D
## Shows a hand on the controller and curls its fingers with the buttons.
## Grip curls the two fingers, trigger curls the thumb.

const OUTLINE := preload("res://shaders/outline.gdshader")
const TOON := preload("res://shaders/toon.gdshader")
const CURL := deg_to_rad(75.0)

@export var hand_color := Color(1.0, 0.55, 0.2)

@onready var _model: Node3D = $Model


func _ready() -> void:
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	var skin := ShaderMaterial.new()
	skin.shader = TOON
	skin.set_shader_parameter("albedo", hand_color)
	skin.next_pass = line
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = skin


func _process(_delta: float) -> void:
	set_curl(get_float("grip"), get_float("trigger"))


func set_curl(fingers: float, thumb: float) -> void:
	_part("FingerA").rotation.x = -fingers * CURL
	_part("FingerB").rotation.x = -fingers * CURL
	_part("Thumb").rotation.x = -thumb * CURL * 0.5


func _part(part: String) -> Node3D:
	return _model.find_child(part, true, false) as Node3D
