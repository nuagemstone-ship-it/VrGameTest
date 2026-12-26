class_name MotionTrail
extends RefCounted
## Remembers the last moves so speed can be measured over time, not over a number of frames.
## That makes a jump the same at 72, 90 and 120 Hz.

const SIZE := 64

var _moves := PackedVector3Array()
var _times := PackedFloat32Array()
var _next := 0


func _init() -> void:
	_moves.resize(SIZE)
	_times.resize(SIZE)


func add(move: Vector3, seconds: float) -> void:
	_moves[_next] = move
	_times[_next] = seconds
	_next = (_next + 1) % SIZE


## Average velocity over exactly the last `window` seconds. Time before the first move counts as still.
func average(window: float) -> Vector3:
	var sum := Vector3.ZERO
	var left := window
	for i in SIZE:
		var k := posmod(_next - 1 - i, SIZE)
		var t := _times[k]
		if t <= 0.0:
			break
		if t >= left:
			sum += _moves[k] * (left / t)
			break
		sum += _moves[k]
		left -= t
	return sum / window


## Forgets movement into a surface, so a fall does not eat the jump right after it.
func drop_into(normal: Vector3) -> void:
	for i in SIZE:
		_moves[i] -= normal * minf(_moves[i].dot(normal), 0.0)


## Pretends the body has been moving like this for a while.
func fill(speed: Vector3) -> void:
	for i in SIZE:
		_moves[i] = speed * 0.01
		_times[i] = 0.01


func clear() -> void:
	_moves.fill(Vector3.ZERO)
	_times.fill(0.0)
