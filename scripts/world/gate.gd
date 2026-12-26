class_name Gate
extends Node3D
## Six stone petals that close the shaft. They swing down and hang as a curtain you can climb.
## The flower on the farm opens up and out instead.

signal opened

const DOWN := deg_to_rad(-85.0)
const UP_AND_OUT := deg_to_rad(150.0)

## 0 is the flower on the farm, 1 to 3 close layers 1 to 3.
var number := 0
## True from the moment it starts to open.
var is_open := false
var petals: Array[Mover] = []

var _hinges: Array[Transform3D] = []


## A petal in its closed place. -Z points to the middle and the hinge is at its origin.
func add_petal(petal: Mover, closed: Transform3D) -> void:
	petal.transform = closed
	petals.append(petal)
	_hinges.append(closed)
	add_child(petal)


func open(seconds := 2.4) -> void:
	is_open = true
	petals[-1].arrived.connect(opened.emit, CONNECT_ONE_SHOT)
	_swing(UP_AND_OUT if number == 0 else DOWN, seconds)


## Shut at once, for a new game.
func close() -> void:
	is_open = false
	_swing(0.0, 0.0)


## Metres from the middle to the hinges.
func reach() -> float:
	return Vector2(_hinges[0].origin.x, _hinges[0].origin.z).length()


func _swing(angle: float, seconds: float) -> void:
	for i in petals.size():
		var hinge := _hinges[i]
		petals[i].travel(func(t: float) -> Transform3D:
			return hinge * Transform3D(Basis(Vector3.RIGHT, angle * smoothstep(0.0, 1.0, t)), Vector3.ZERO), seconds)
