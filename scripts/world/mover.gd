class_name Mover
extends StaticBody3D
## A solid thing that moves by itself. A hand holding it, or a body standing on it, goes along.
## It is moved by code in the physics step, before the player's own step, so hands and thing never drift
## apart. (An AnimatableBody3D reports its place late, and riders trail it by up to 2.5 cm.)

signal arrived
## Sent whenever the place or the colour changed, for the MoverCrowd that draws it.
signal changed

## Multiplies the colours of the model.
var tint := Color.WHITE:
	set(value):
		if value != tint:
			tint = value
			changed.emit()

var _path: Callable
var _time := 0.0
var _seconds := 0.0


func _init() -> void:
	collision_layer = 1
	collision_mask = 0
	process_physics_priority = -20


func _ready() -> void:
	set_physics_process(false)


## Follows a path in its parent's space. `path` gets a number from 0 to 1 and returns a Transform3D.
## With 0 seconds it is there at once.
func travel(path: Callable, seconds: float) -> void:
	_path = path
	_time = 0.0
	_seconds = seconds
	if is_inside_tree() and seconds > 0.0:
		set_physics_process(true)
	else:
		_time = seconds
		_step()


func is_moving() -> bool:
	return is_physics_processing()


func _physics_process(delta: float) -> void:
	_time = minf(_time + delta, _seconds)
	_step()


func _step() -> void:
	var done := _time >= _seconds
	transform = _path.call(1.0 if done else _time / _seconds)
	changed.emit()
	if done:
		set_physics_process(false)
		arrived.emit()
