class_name Sails
extends StaticBody3D
## The windmill's sails. One solid moving body: grip a sail and it takes you round.

## Turns a minute once the farm is awake.
@export var full_speed := 6.0
## Turns a minute right now.
var speed := 0.0

var _wanted := 0.0
var _change := 1.0


func _init() -> void:
	collision_layer = 1
	collision_mask = 0
	process_physics_priority = -20


## 1 is full speed, 0 stands still. Reached softly.
func spin(amount: float, seconds := 6.0) -> void:
	_wanted = amount * full_speed
	_change = absf(_wanted - speed) / maxf(seconds, 0.001)


func _physics_process(delta: float) -> void:
	speed = move_toward(speed, _wanted, _change * delta)
	if speed != 0.0:
		transform = transform.rotated_local(Vector3.BACK, TAU * speed / 60.0 * delta).orthonormalized()
