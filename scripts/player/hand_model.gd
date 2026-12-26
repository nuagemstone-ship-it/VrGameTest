class_name HandModel
extends Node3D
## Bends the skeleton inside one hand mesh. Lengths come from the bones, so the model can change.

const OUTLINE := preload("res://shaders/outline.gdshader")
const TOON := preload("res://shaders/toon.gdshader")
const KNUCKLE_CURL := deg_to_rad(65.0)
const JOINT_CURL := deg_to_rad(80.0)
## Half the thickness of a finger: how high a bone sits above what it rests on.
const FINGER_DEPTH := 0.0155
## The knuckles bend back this far at most. The rest is up to the finger joints, so the skin never folds open.
const MOST_BACK := deg_to_rad(38.0)
## A gripping hand arches its fingers up from the knuckles and digs the tips in.
const CLAW_UP := deg_to_rad(28.0)
const CLAW_DOWN := deg_to_rad(42.0)
const FINGERS: Array[String] = ["FingerA", "FingerB"]

@export var color := Color(1.0, 0.55, 0.2)
## Colour of the light in the shade. Above 1 is brighter than white, so shaded orange turns red-orange, not brown.
@export var shade := Color(1.2, 0.55, 0.0)
## Colour the hand always has, so it never goes brown or black in a dark cave.
@export var fill := Color(0.75, 0.2, 0.03)
## 1 for the left hand, -1 for the right: which side the thumb is on.
@export var side := 1.0

## Middle of the two knuckles, in hand space.
var knuckles := Vector3.ZERO
## From the knuckles to the fingertips.
var finger_length := 0.0

var _skeleton: Skeleton3D
var _bone := {}
var _rest := {}


func _ready() -> void:
	_skeleton = find_children("*", "Skeleton3D", true, false)[0]
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	var skin := ShaderMaterial.new()
	skin.shader = TOON
	skin.set_shader_parameter("albedo", color)
	skin.set_shader_parameter("shade_tint", shade)
	skin.set_shader_parameter("fill", fill)
	skin.next_pass = line
	var reach_z := 0.0
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = skin
		reach_z = minf(reach_z, mesh.get_aabb().position.z)
	for i in _skeleton.get_bone_count():
		_bone[_skeleton.get_bone_name(i)] = i
		_rest[_skeleton.get_bone_name(i)] = _skeleton.get_bone_global_rest(i)
	knuckles = (_rest.FingerA1.origin + _rest.FingerB1.origin) * 0.5
	finger_length = knuckles.z - reach_z


## Bends the hand. All amounts are 0 to 1.
## `flat` moves the fingers from their free pose to lying along `flat_basis`, a turn from the straight hand.
## `slope` tips the first finger bones down towards the surface.
## `back` bends open fingers away from the palm, in radians. `hold` turns the flat hand into a claw.
func bend(fingers: float, thumb: float, back: float, flat: float, flat_basis: Basis, slope: float, hold: float) -> void:
	var claw := Basis(Vector3.RIGHT, hold * CLAW_UP - slope)
	for f in FINGERS:
		var first: Basis = _rest[f + "1"].basis
		var second: Basis = _rest[f + "2"].basis
		var free_first := Basis(Vector3.RIGHT, back - fingers * KNUCKLE_CURL) * first
		var free_second := Basis(Vector3.RIGHT, back - fingers * (KNUCKLE_CURL + JOINT_CURL)) * second
		var laid_first := flat_basis * claw * first
		var laid_second := flat_basis * Basis(Vector3.RIGHT, -hold * CLAW_DOWN) * second
		var now_first := _mix(free_first, laid_first, flat)
		var now_second := _mix(free_second, laid_second, flat)
		_set_bone(f + "1", _rest.Palm.basis, now_first)
		_set_bone(f + "2", now_first, now_second)
	var axis := Vector3(-0.6, side, 0.0).normalized()
	var t := lerpf(thumb, hold * 0.2, flat)
	var thumb_first: Basis = Basis(axis, t * deg_to_rad(28.0)) * _rest.Thumb1.basis
	_set_bone("Thumb1", _rest.Palm.basis, thumb_first)
	_set_bone("Thumb2", thumb_first, Basis(axis, t * deg_to_rad(68.0)) * _rest.Thumb2.basis)


## How high the knuckles are above a surface when the fingertips just reach it.
func knuckle_height(slope: float, hold: float) -> float:
	var first := first_bone() * sin(hold * CLAW_UP - slope)
	var second := (finger_length - first_bone()) * sin(-hold * CLAW_DOWN)
	return FINGER_DEPTH + maxf(-first - second, 0.0)


## Length of the first finger bone.
func first_bone() -> float:
	return (_rest.FingerA1.origin as Vector3).distance_to(_rest.FingerA2.origin)


## Where a fingertip is, in hand space.
func fingertip(finger := "FingerA") -> Vector3:
	var joint := _skeleton.get_bone_global_pose(_bone[finger + "2"])
	var length := finger_length - first_bone()
	return joint.origin + joint.basis.y * (length - FINGER_DEPTH)


func _mix(a: Basis, b: Basis, t: float) -> Basis:
	if t <= 0.0:
		return a
	return b if t >= 1.0 else a.orthonormalized().slerp(b.orthonormalized(), t)


## Sets a bone from where it should face in hand space and where its parent faces.
func _set_bone(bone: String, parent: Basis, faces: Basis) -> void:
	_skeleton.set_bone_pose_rotation(_bone[bone], (parent.inverse() * faces).get_rotation_quaternion())
