@tool
extends PlaygroundBlock
## A playground block that goes back and forth, turns, or both.
## Use it on a StaticBody3D: an AnimatableBody3D reports its place one step late, so riders trail it a little.

@export var travel := Vector3.ZERO
## Time to go there and back.
@export var seconds := 8.0
## Degrees per second around its own Z axis.
@export var spin := 0.0

var _home := Vector3.ZERO
var _time := 0.0


func _ready() -> void:
	super()
	_home = position
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	_time += delta
	position = _home + travel * (0.5 - 0.5 * cos(TAU * _time / seconds))
	rotate_object_local(Vector3.BACK, deg_to_rad(spin) * delta)
