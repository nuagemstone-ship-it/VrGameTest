extends SceneTree
## Jumps, falls, climbs and flings come out right, and the same at every refresh rate.
## godot --headless --xr-mode off -s tests/player_speed_test.gd

const Rig := preload("res://tests/player_rig.gd")
const RATES: Array[float] = [72.0, 90.0, 120.0]

var rig: Rig
var launches: Array[float] = []


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	rig.box(Vector3(60, 0.2, 60), Vector3(0, -0.1, 0))
	rig.box(Vector3(6, 12, 0.3), Vector3(20, 6, -0.65))
	rig.mesh_box(Vector3(3, 0.2, 3), Vector3(-20, 4.1, 0))
	await physics_frame
	await physics_frame

	for speed: float in [2.0, 4.0]:
		_same("push-off at %.0f m/s launches at 1.1 x hand speed" % speed, _jump.bind(speed), speed * 1.1, 0.07)
	_same("push-off faster than the cap stops at 6.5 m/s", _jump.bind(9.0), 6.5, 0.02)
	_same("a swinging push launches at its measured speed", _swing_jump, 0.0, 0.0)
	_same("jump height from a 3 m/s push", _height, 0.0, 0.0)
	_same("falling 2 m takes 0.64 s", _fall, sqrt(2.0 * 2.0 / 9.8), 0.02)
	_same("landing stops the body without a long slide", _landing, 0.0, 0.0)
	_same("flung from a grip at 3 m/s x 1.1", _fling, 3.3, 0.03)
	_same("wall climbed by pushing only, 6 strokes", _climb, 0.0, 0.0)
	_slow_push()
	_no_fall_penalty()
	quit(1 if rig.failed else 0)


## Runs one measurement at 72, 90 and 120 Hz. They must agree, and match `want` if there is one.
func _same(what: String, measure: Callable, want: float, slack: float) -> void:
	var got: Array[float] = []
	for rate in RATES:
		launches.clear()
		got.append(measure.call(rate))
		rig.finish()
	var low: float = got.min()
	var high: float = got.max()
	var detail := "72 Hz %.3f, 90 Hz %.3f, 120 Hz %.3f" % got
	rig.check(what, want == 0.0 or (low > want * (1.0 - slack) and high < want * (1.0 + slack)), detail)
	rig.check("  same at every refresh rate", high > 0.0 and (high - low) / high < 0.05, "%.1f%% apart" % ((high - low) / high * 100.0))


func _begin(rate: float, at := Vector3.ZERO) -> void:
	rig.left = Vector3(-0.2, -0.45, -0.3)
	rig.right = Vector3(0.2, -0.45, -0.3)
	rig.start(at, rate)
	rig.player.launched.connect(func(speed: float) -> void: launches.append(speed))
	rig.run(0.3)


## Moves both hands down at an exact speed.
func _push(speed: float, distance: float) -> void:
	for i in roundi(distance / speed * rig.hz):
		rig.left.y -= speed / rig.hz
		rig.right.y -= speed / rig.hz
		rig.tick()


## Both hands push straight down at an even speed, then come back up.
func _jump(rate: float, speed: float) -> float:
	_begin(rate)
	_push(speed, 0.15 + maxf(0.12 * speed, 0.3))
	rig.glide(0.2, Vector3(-0.2, -0.3, -0.3), Vector3(0.2, -0.3, -0.3))
	return launches[0] if not launches.is_empty() else 0.0


## A natural arm stroke: speeds up, slows down, pulls back.
func _swing_jump(rate: float) -> float:
	_begin(rate)
	var from := rig.left.y
	for i in roundi(rate * 0.35):
		var t := (i + 1.0) / (rate * 0.35)
		rig.left.y = from - 0.45 * smoothstep(0.0, 1.0, t)
		rig.right.y = rig.left.y
		rig.tick()
	rig.glide(0.2, Vector3(-0.2, -0.3, -0.3), Vector3(0.2, -0.3, -0.3))
	return launches[0] if not launches.is_empty() else 0.0


func _height(rate: float) -> float:
	_begin(rate)
	_push(3.0, 0.6)
	rig.glide(0.2, Vector3(-0.2, -0.3, -0.3), Vector3(0.2, -0.3, -0.3))
	var top := 0.0
	for i in roundi(rate):
		rig.tick()
		top = maxf(top, rig.eyes().y)
	return top


func _fall(rate: float) -> float:
	_begin(rate, Vector3(0, 3, 0))
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 2, 0)))
	var ticks := 0
	while rig.player.ground() == null and ticks < 1000:
		rig.tick()
		ticks += 1
	return ticks / rate


## Lands at 4 m/s sideways and measures how far the body slides.
func _landing(rate: float) -> float:
	_begin(rate)
	rig.player.velocity = Vector3(4, 0, 0)
	var from := rig.eyes().x
	rig.run(1.0)
	var slid := rig.eyes().x - from
	rig.run(1.0)
	rig.check("  %.0f Hz: stops within 0.8 m and stays there" % rate, slid < 0.8 and absf(rig.eyes().x - from - slid) < 0.0005, "%.2f m" % slid)
	return slid


## Hangs from a ceiling, swings the body forward and lets go in the middle.
func _fling(rate: float) -> float:
	rig.left = Vector3(-0.2, 0.3, -0.2)
	rig.right = Vector3(0.2, -0.3, -0.3)
	rig.start(Vector3(-20, 3.04, 0.8), rate)
	rig.player.launched.connect(func(speed: float) -> void: launches.append(speed))
	rig.player.left_hand.grip = 1.0
	rig.run(0.1)
	for i in roundi(0.15 * rate):
		rig.left.z += 3.0 / rate
		rig.tick()
	rig.player.left_hand.grip = 0.0
	rig.glide(0.1, rig.left + Vector3(0, 0, 0.1), rig.right)
	rig.run(0.05)
	return Vector2(rig.player.velocity.x, rig.player.velocity.z).length()


## Climbs a wall hand over hand by pressing and pulling down, never gripping.
func _climb(rate: float) -> float:
	rig.left = Vector3(-0.2, 0.2, -0.15)
	rig.right = Vector3(0.2, -0.3, -0.15)
	rig.start(Vector3(20, 0, -0.2), rate)
	rig.run(0.2)
	var highest := 0.0
	for stroke in 6:
		var is_left := stroke % 2 == 0
		var up := Vector3(-0.2 if is_left else 0.2, 0.25, -0.2)
		var press := up + Vector3(0, -0.05, -0.05)
		var down := press + Vector3(0, -0.55, -0.04)
		var rest := Vector3(0.2 if is_left else -0.2, 0.2, -0.12)
		if is_left:
			rig.left = up
			rig.glide(0.05, press, rest)
			rig.glide(0.2, down, rest)
		else:
			rig.right = up
			rig.glide(0.05, rest, press)
			rig.glide(0.2, rest, down)
		highest = maxf(highest, rig.eyes().y)
	return highest - 0.65


func _slow_push() -> void:
	_begin(90.0)
	launches.clear()
	rig.glide(1.5, rig.left + Vector3(0, -0.45, 0), rig.right + Vector3(0, -0.45, 0))
	var top := rig.eyes().y
	rig.run(0.2)
	rig.check("a slow push lifts but does not throw", launches.is_empty() and absf(rig.eyes().y - top) < 0.002, "head %.3f m" % rig.eyes().y)
	rig.finish()


## Falling onto your hands and pushing at once must jump as well as pushing from rest.
func _no_fall_penalty() -> void:
	var speeds: Array[float] = []
	for height: float in [0.0, 1.5]:
		_begin(90.0)
		rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, height, 0)))
		rig.left.y = -0.61
		rig.right.y = -0.61
		while not rig.player.is_supported():
			rig.tick()
		launches.clear()
		_push(3.5, 0.28)
		rig.glide(0.2, Vector3(-0.2, -0.3, -0.3), Vector3(0.2, -0.3, -0.3))
		speeds.append(launches.max() if not launches.is_empty() else 0.0)
		rig.finish()
	rig.check("a fall does not eat the jump right after it", speeds[1] > speeds[0] * 0.95 and speeds[0] > 2.5, "from rest %.2f, after a 1.5 m fall %.2f m/s" % speeds)
