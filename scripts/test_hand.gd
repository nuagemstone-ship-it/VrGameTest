class_name TestHand
extends XRController3D
## Shows a hand on the controller and bends its skeleton with the buttons.
## Grip curls the two fingers, trigger curls the thumb.

const OUTLINE := preload("res://shaders/outline.gdshader")
const TOON := preload("res://shaders/toon.gdshader")
const KNUCKLE := deg_to_rad(65.0)
const JOINT := deg_to_rad(80.0)
const FOLLOW_SPEED := 22.0

@export var hand_color := Color(0.52, 0.23, 0.17)

var _fingers := 0.0
var _thumb := 0.0

@onready var _model: Node3D = $Model
@onready var _skeleton: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0]
## The thumb folds towards the fingers, which is the opposite way on each hand.
@onready var _thumb_side := 1.0 if tracker == &"left_hand" else -1.0


func _ready() -> void:
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	var skin := ShaderMaterial.new()
	skin.shader = TOON
	skin.set_shader_parameter("albedo", hand_color)
	skin.next_pass = line
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = skin


func _process(delta: float) -> void:
	var follow := 1.0 - exp(-FOLLOW_SPEED * delta)
	_fingers = lerpf(_fingers, get_float("grip"), follow)
	_thumb = lerpf(_thumb, get_float("trigger"), follow)
	set_curl(_fingers, _thumb)


func set_curl(fingers: float, thumb: float) -> void:
	for f in ["FingerA", "FingerB"]:
		_bend(f + "1", Vector3.RIGHT, -fingers * KNUCKLE)
		_bend(f + "2", Vector3.RIGHT, -fingers * JOINT)
	var axis := Vector3(-0.6, _thumb_side, 0.0).normalized()
	_bend("Thumb1", axis, thumb * deg_to_rad(28.0))
	_bend("Thumb2", axis, thumb * deg_to_rad(40.0))


## Turns a bone around an axis given in the hand's own space.
func _bend(bone: String, axis: Vector3, angle: float) -> void:
	var i := _skeleton.find_bone(bone)
	var rest := _skeleton.get_bone_global_rest(i).basis
	var local := rest.inverse() * Basis(axis, angle) * rest
	_skeleton.set_bone_pose_rotation(i, (_skeleton.get_bone_rest(i).basis * local).get_rotation_quaternion())
