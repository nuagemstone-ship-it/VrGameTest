extends Node3D
## Checks the build works on the headset: look around, see your hands, move.
## The thumbstick movement here is only for this room. The real game has none.

const SPEED := 2.5
const SNAP := deg_to_rad(45.0)
const DEADZONE := 0.2
const ROOM_LIMIT := 4.6

var _can_snap := true

@onready var _origin: XROrigin3D = $XROrigin3D
@onready var _camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var _left: TestHand = $XROrigin3D/LeftHand
@onready var _right: TestHand = $XROrigin3D/RightHand
@onready var _info: Label3D = $Info


func _process(delta: float) -> void:
	move(_left.get_vector2("primary"), delta)
	turn(_right.get_vector2("primary").x)
	_info.text = "TEST ROOM\nversion %s\n%d fps\n\nleft stick: move\nright stick: turn\ngrip + trigger: fingers" % [
		ProjectSettings.get_setting("application/config/version"), Engine.get_frames_per_second()]


func move(stick: Vector2, delta: float) -> void:
	if stick.length() < DEADZONE:
		return
	var yaw := _camera.global_basis.get_euler().y
	_origin.global_position += Vector3(stick.x, 0.0, -stick.y).rotated(Vector3.UP, yaw) * SPEED * delta
	var head := _camera.global_position
	_origin.global_position.x += clampf(head.x, -ROOM_LIMIT, ROOM_LIMIT) - head.x
	_origin.global_position.z += clampf(head.z, -ROOM_LIMIT, ROOM_LIMIT) - head.z


func turn(x: float) -> void:
	if absf(x) < 0.4:
		_can_snap = true
	elif absf(x) > 0.7 and _can_snap:
		_can_snap = false
		var head := _camera.global_position
		_origin.global_rotate(Vector3.UP, -signf(x) * SNAP)
		_origin.global_position += head - _camera.global_position
