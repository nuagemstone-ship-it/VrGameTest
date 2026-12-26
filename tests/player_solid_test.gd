extends SceneTree
## Nothing goes through anything: fast hands, fast heads, thin walls, corners and clutter.
## godot --headless --xr-mode off -s tests/player_solid_test.gd

const Rig := preload("res://tests/player_rig.gd")

var rig: Rig
var _was := {}
var _head_in := 0
var _head_cross := 0
var _hand_in := 0
var _hand_cross := 0
var _finger_in := 0
var _slid := 0.0
var _steps := 0


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	rig.box(Vector3(60, 0.2, 60), Vector3(0, -0.1, 0))
	# 5 cm walls: one box, one triangle mesh.
	rig.box(Vector3(3, 4, 0.05), Vector3(0, 2, -0.8))
	rig.mesh_box(Vector3(3, 4, 0.05), Vector3(10, 2, -0.8))
	# 5 cm floor high up.
	rig.mesh_box(Vector3(4, 0.05, 4), Vector3(20, 6, 0))
	_clutter(Vector3(-20, 0, 0))
	await physics_frame
	await physics_frame

	for x: float in [0.0, 10.0]:
		for rate: float in [72.0, 120.0]:
			_punch(x, rate)
			_head_butt(x, rate)
	_drop()
	_corner()
	_push_head_into_ceiling()
	for rate: float in [72.0, 90.0, 120.0]:
		_fight(rate)
	quit(1 if rig.failed else 0)


## Swings hands at 12 m/s through a 5 cm wall, straight and at angles.
func _punch(x: float, rate: float) -> void:
	var worst := 10.0
	for aim: Vector3 in [Vector3(0, 0, -1), Vector3(0.7, 0, -1), Vector3(-0.3, 0.8, -1), Vector3(0.2, -0.6, -1)]:
		rig.left = Vector3(-0.2, -0.1, 0.2)
		rig.right = Vector3(0.2, -0.1, 0.2)
		rig.start(Vector3(x, 0, 0.1), rate)
		rig.run(0.1)
		var step := aim.normalized() * 12.0 / rate
		for i in roundi(rate * 1.0 / 12.0):
			rig.left += step
			rig.right += step
			rig.tick()
			worst = minf(worst, minf(rig.player.left_hand.spot.z, rig.player.right_hand.spot.z))
		rig.finish()
	rig.check("12 m/s hands stop at a 5 cm wall (%s, %.0f Hz)" % ["box" if x == 0.0 else "mesh", rate], worst > -0.775 + 0.045, "closest %.3f m from its middle" % (worst + 0.8))


## Real head thrown at the wall at 6 m/s.
func _head_butt(x: float, rate: float) -> void:
	rig.left = Vector3(-0.2, -0.3, 0.1)
	rig.right = Vector3(0.2, -0.3, 0.1)
	rig.start(Vector3(x, 0, 0), rate)
	rig.run(0.1)
	var nearest := 10.0
	for i in roundi(rate * 0.3):
		rig.head.z -= 6.0 / rate
		rig.tick()
		nearest = minf(nearest, rig.eyes().z)
	rig.check("a head moving 6 m/s stops at a 5 cm wall (%s, %.0f Hz)" % ["box" if x == 0.0 else "mesh", rate], nearest > -0.775 + 0.145, "%.3f m from its middle" % (nearest + 0.8))
	rig.finish()


## Falls at top speed onto a 5 cm floor without using hands.
func _drop() -> void:
	rig.left = Vector3(-0.2, 0.1, -0.1)
	rig.right = Vector3(0.2, 0.1, -0.1)
	rig.start(Vector3(20, 6.1, 0), 72.0)
	rig.player.feel.max_fall_speed = 30.0
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(20, 30, 0)))
	var fastest := 0.0
	for i in 300:
		rig.tick()
		fastest = maxf(fastest, -rig.player.velocity.y)
	rig.check("falling at %.0f m/s lands on a 5 cm floor" % fastest, absf(rig.eyes().y - 6.675) < 0.003, "head at %.3f m" % rig.eyes().y)
	rig.finish()


## Both hands driven deep into a corner. They stay put and the body backs off.
func _corner() -> void:
	rig.left = Vector3(-0.15, -0.1, -0.2)
	rig.right = Vector3(0.15, -0.1, -0.2)
	rig.start(Vector3(-23.6, 0, -3.6))
	_forget()
	rig.ticked = _look
	rig.glide(2.5, Vector3(-0.5, -0.1, -0.5), Vector3(-0.3, -0.1, -0.5))
	rig.run(0.3)
	rig.check("hands pressed into a corner stay planted and out of both walls", _hand_in == 0 and _head_in == 0
			and rig.player.left_hand.state == PlayerHand.PLANTED and rig.player.right_hand.state == PlayerHand.PLANTED)
	rig.finish()


## Pushing off the floor under a low ceiling: the head stops and hands do not break loose or shake.
func _push_head_into_ceiling() -> void:
	var lid := rig.box(Vector3(2, 0.1, 2), Vector3(30, 1.05, 0))
	rig.left = Vector3(-0.2, -0.55, -0.3)
	rig.right = Vector3(0.2, -0.55, -0.3)
	rig.start(Vector3(30, 0, 0))
	rig.run(0.2)
	rig.glide(0.3, Vector3(-0.2, -1.0, -0.3), Vector3(0.2, -1.0, -0.3))
	var top := rig.eyes().y
	var shake := 0.0
	for i in 90:
		rig.tick()
		shake = maxf(shake, absf(rig.eyes().y - top))
	rig.check("pushing the head against a ceiling stops it without shaking", top < 0.852 and top > 0.83 and shake < 0.0005, "head %.4f m, shake %.5f m" % [top, shake])
	rig.finish()
	lid.queue_free()


## A walled room full of boxes, slopes, thin sheets and a low ceiling.
func _clutter(at: Vector3) -> void:
	rig.box(Vector3(8, 0.2, 8), at + Vector3(0, 3.0, 0))
	for side: float in [-1.0, 1.0]:
		rig.box(Vector3(0.2, 3, 8), at + Vector3(4.1 * side, 1.5, 0))
		rig.mesh_box(Vector3(8, 3, 0.2), at + Vector3(0, 1.5, 4.1 * side))
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for i in 26:
		var size := Vector3(random.randf_range(0.05, 1.2), random.randf_range(0.05, 1.2), random.randf_range(0.05, 1.2))
		var place := at + Vector3(random.randf_range(-3.5, 3.5), random.randf_range(0.2, 2.6), random.randf_range(-3.5, 3.5))
		if place.distance_to(at + Vector3(0, 0.6, 0)) < 1.3:
			continue
		var turn := Vector3(random.randf_range(-60, 60), random.randf_range(0, 180), random.randf_range(-60, 60))
		if i % 2 == 0:
			rig.box(size, place, turn)
		else:
			rig.mesh_box(size, place, turn)


## Forty seconds of wild random play: fast swings, grips, turns and leaning.
func _fight(rate: float) -> void:
	rig.left = Vector3(-0.2, -0.3, -0.3)
	rig.right = Vector3(0.2, -0.3, -0.3)
	rig.start(Vector3(-20, 0, 0), rate)
	_forget()
	rig.noise = 0.001
	rig.ticked = _look
	var random := RandomNumberGenerator.new()
	random.seed = int(rate)
	for i in 160:
		var far := 0.75
		var to_left := Vector3(random.randf_range(-far, 0.3), random.randf_range(-0.8, 0.5), random.randf_range(-far, 0.3))
		var to_right := Vector3(random.randf_range(-0.3, far), random.randf_range(-0.8, 0.5), random.randf_range(-far, 0.3))
		var to_head := Vector3(random.randf_range(-0.6, 0.6), random.randf_range(1.0, 1.7), random.randf_range(-0.6, 0.6)) if i % 4 == 0 else rig.head
		rig.player.left_hand.grip = 1.0 if random.randf() < 0.35 else 0.0
		rig.player.right_hand.grip = 1.0 if random.randf() < 0.35 else 0.0
		rig.player.right_hand.stick.x = 1.0 if random.randf() < 0.1 else 0.0
		if random.randf() < 0.05:
			rig.player.velocity = Vector3(random.randf_range(-6, 6), random.randf_range(0, 9), random.randf_range(-6, 6))
		rig.glide(random.randf_range(0.09, 0.4), to_left, to_right, to_head)
	var name := "wild play, %.0f Hz: " % rate
	rig.check(name + "head never inside or through geometry", _head_in == 0 and _head_cross == 0, "%d in, %d through, %d steps" % [_head_in, _head_cross, _steps])
	rig.check(name + "hands never inside or through geometry", _hand_in == 0 and _hand_cross == 0, "%d in, %d through" % [_hand_in, _hand_cross])
	rig.check(name + "a touching hand never slides", _slid == 0.0, "%.6f m" % _slid)
	rig.check(name + "fingers stay out of what the hand rests on", _finger_in < _steps / 50, "%d of %d steps" % [_finger_in, _steps])
	var at := rig.eyes() - Vector3(-20, 0, 0)
	rig.check(name + "still in the room", absf(at.x) < 4.0 and absf(at.z) < 4.0 and at.y > 0.0 and at.y < 3.0, "%s" % at)
	rig.finish()


func _forget() -> void:
	_was.clear()
	_head_in = 0
	_head_cross = 0
	_hand_in = 0
	_hand_cross = 0
	_finger_in = 0
	_slid = 0.0
	_steps = 0


## Runs after every step and counts everything that is somewhere it may not be.
func _look() -> void:
	_steps += 1
	var eyes := rig.eyes()
	if rig.inside(eyes, 0.145):
		_head_in += 1
	if _was.has("head") and rig.crosses(_was.head, eyes):
		_head_cross += 1
	_was.head = eyes
	for hand in rig.player.hands:
		if rig.inside(hand.spot, PlayerHand.RADIUS - 0.004):
			_hand_in += 1
		if _was.has(hand):
			var before: Dictionary = _was[hand]
			# A hand that came unstuck goes back along a swept path from the head, not in a straight line.
			var came_free: bool = hand.state == PlayerHand.FREE and (before.state != PlayerHand.FREE or before.count != hand.contacts)
			if not came_free and before.turned == rig.player._rig.global_basis and rig.crosses(before.spot, hand.spot):
				_hand_cross += 1
			if before.surface == hand.surface.get_instance_id() and before.state != 0 and hand.state != 0 and before.count == hand.contacts:
				_slid = maxf(_slid, before.spot.distance_to(hand.spot))
		if hand.is_touching() and hand._settle <= 0.0:
			var tip := hand.model.global_transform * hand.model.fingertip()
			if (tip - hand._touch.shown().origin).dot(hand.normal) < -0.004:
				_finger_in += 1
		_was[hand] = {spot = hand.spot, state = hand.state, surface = hand.surface.get_instance_id(), count = hand.contacts, turned = rig.player._rig.global_basis}
