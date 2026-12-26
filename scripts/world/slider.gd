class_name Slider3D
extends Mover
## A solid thing that waits out of sight and slides out: the light steps in the wall of layer 3 and the
## beds in the ground of the farm.

## Where it is when it is out.
var out_place := Transform3D.IDENTITY
## How far away it hides, in the parent's space.
var hide_by := Vector3.ZERO
## Switched off completely while it is in. For things that nothing covers.
var vanish := false

var is_out := true


func slide_out(seconds := 0.8) -> void:
	is_out = true
	_exist(true)
	_slide(out_place, seconds)


func slide_in(seconds := 3.0) -> void:
	is_out = false
	_slide(out_place.translated(hide_by), seconds)
	if vanish:
		if is_moving():
			arrived.connect(func() -> void: _exist(is_out), CONNECT_ONE_SHOT)
		else:
			_exist(false)


func _slide(to: Transform3D, seconds: float) -> void:
	var from := transform
	travel(func(t: float) -> Transform3D: return Transform3D(to.basis, from.origin.lerp(to.origin, smoothstep(0.0, 1.0, t))), seconds)


func _exist(on: bool) -> void:
	visible = on
	collision_layer = 1 if on else 0
