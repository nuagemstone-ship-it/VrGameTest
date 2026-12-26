class_name WakeWave
extends Node
## The cave waking up. A wave is a few legs, and each leg is one front of light that moves along a way:
## up, down, around, or outwards. Where the front is depends only on the clock it is given, so light and
## music can not drift apart. The look is in shaders/toon.gdshaderinc, with the same sums as here.

## The front has reached something. `leg` is the number in the wave.
signal passed(node: Node3D, leg: int)
signal leg_started(leg: int)
signal finished

enum { UP, DOWN, AROUND, FLOOR, BALL }
## How bright a place is before and after the front.
const DIMMED := 0.0
const ASLEEP := 1.0
const AWAKE := 2.0
## A point needs this many seconds to brighten, however fast the front is.
const SOFT := 0.5
const THINNEST := 1.5

var _legs: Array[Leg] = []
var _clock: Callable
var _now := -1
var _waiting: Array[Node3D] = []
## Areas that are awake for good, one bit each. The farm always is.
var _awake := 1


class Leg:
	var shape := UP
	var origin := Vector3.ZERO
	## On the wave's clock, where 0 is the drop.
	var start := 0.0
	## Metres a second, or degrees a second when it goes around.
	var speed := 4.0
	## How far it goes.
	var length := 20.0
	## Areas it changes, and awake areas where only the rim is seen. One bit each.
	var moving := 0
	var crossed := 0
	var levels := Vector2(ASLEEP, AWAKE)
	## The rim goes through these on its way.
	var colors: Array[Color] = [Color.WHITE]
	## 0 hides the rim.
	var rim := 1.0
	## What it reports through `passed`.
	var things: Array[Node3D] = []

	func width() -> float:
		return maxf(THINNEST, speed * SOFT)

	func front(clock: float) -> float:
		return (clock - start) * speed

	## The last edge has gone by here.
	func end() -> float:
		return start + (length + width() * 2.0) / speed

	## How far along the way a point lies. The same as wake_way() in the shader.
	func way(at: Vector3) -> float:
		var from := at - origin
		match shape:
			UP: return from.y
			DOWN: return -from.y
			AROUND: return fposmod(rad_to_deg(atan2(from.z, from.x)) - origin.y, 360.0)
			FLOOR:
				# Over the floor, up the wall and back in under the ceiling. The origin's x is how far the
				# wall is from the middle, and its z how high the ceiling is.
				var out := Vector2(at.x, at.z).length()
				return lerpf(out + from.y, origin.x * 2.0 + origin.z - out, smoothstep(origin.z * 0.75, origin.z, from.y))
		return from.length()

	func color_at(t: float) -> Color:
		var step := clampf(t, 0.0, 1.0) * (colors.size() - 1)
		var i := mini(int(step), maxi(colors.size() - 2, 0))
		return colors[i].lerp(colors[mini(i + 1, colors.size() - 1)], step - i)


static func bits(areas: Array) -> int:
	var out := 0
	for area: int in areas:
		out |= 1 << area
	return out


func _ready() -> void:
	set_process(false)
	_show_awake()


func is_playing() -> bool:
	return is_processing()


func is_awake(area: int) -> bool:
	return (_awake >> area) & 1 == 1


## Areas awake or asleep at once, without a wave.
func set_awake(areas: int) -> void:
	_awake = areas | 1
	stop()
	_show_awake()


## Starts a wave. `clock` returns the seconds since the drop, negative before it. Legs are in order of time.
func play(legs: Array[Leg], clock: Callable) -> void:
	_legs = legs
	_clock = clock
	_now = -1
	set_process(true)
	_process(0.0)


## How bright an area is on the whole, for its lamps: 0 asleep, 1 awake, a little below 0 when dimmed.
func brightness(area_bit: int) -> float:
	var level := AWAKE if _awake & area_bit else ASLEEP
	if _now >= 0:
		var leg := _legs[_now]
		if leg.moving & area_bit:
			level = lerpf(leg.levels.x, leg.levels.y, clampf(leg.front(_clock.call()) / leg.length, 0.0, 1.0))
	return level - 1.0 if level > 1.0 else (level - 1.0) * 0.2


func stop() -> void:
	_legs = []
	_now = -1
	_waiting.clear()
	set_process(false)
	_send(&"wake_moving", 0)
	_send(&"wake_crossed", 0)


func _process(_delta: float) -> void:
	var time: float = _clock.call()
	# A slow frame may skip ahead, but nothing on the way may be missed.
	while _now + 1 < _legs.size() and time >= _legs[_now + 1].start - _legs[_now + 1].width() * 0.5 / _legs[_now + 1].speed:
		_finish_leg()
		_now += 1
		_start_leg()
	if _now < 0:
		return
	var leg := _legs[_now]
	_move(leg, leg.front(time))
	if _now == _legs.size() - 1 and time >= leg.end():
		_finish_leg()
		stop()
		_show_awake()
		finished.emit()


func _start_leg() -> void:
	var leg := _legs[_now]
	_waiting = leg.things.duplicate()
	# The next one to reach is always at the end.
	_waiting.sort_custom(func(a: Node3D, b: Node3D) -> bool: return leg.way(a.global_position) > leg.way(b.global_position))
	_send(&"wake_shape", leg.shape)
	_send(&"wake_origin", leg.origin)
	_send(&"wake_width", leg.width())
	_send(&"wake_levels", leg.levels)
	_send(&"wake_moving", leg.moving)
	_send(&"wake_crossed", leg.crossed)
	leg_started.emit(_now)


## Everything the leg changed stays as it left it.
func _finish_leg() -> void:
	if _now < 0:
		return
	var leg := _legs[_now]
	_tell(leg, INF)
	if leg.levels.y >= AWAKE:
		_awake |= leg.moving
	else:
		_awake &= ~leg.moving
	_show_awake()


func _move(leg: Leg, front: float) -> void:
	var color := leg.color_at(front / leg.length)
	color.a = leg.rim
	_send(&"wake_radius", front)
	_send(&"wake_color", color)
	_tell(leg, front)


func _tell(leg: Leg, front: float) -> void:
	while not _waiting.is_empty():
		var node := _waiting[-1]
		if is_instance_valid(node):
			if leg.way(node.global_position) > front:
				return
			passed.emit(node, _now)
		_waiting.pop_back()


func _show_awake() -> void:
	_send(&"wake_awake", _awake)


func _send(what: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(what, value)
