extends SceneTree
## Moving, turning, shrinking and vanishing things, and the calls other scripts use on the player.
## godot --headless --xr-mode off -s tests/player_moving_test.gd

const Rig := preload("res://tests/player_rig.gd")

var rig: Rig
var heard: Array[String] = []


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	rig.box(Vector3(60, 0.2, 60), Vector3(0, -0.1, 0))
	await physics_frame
	await physics_frame

	_code_moved_vine()
	_turning_sail()
	_first_touch()
	_passed_on()
	_vanishing()
	await _shrinking()
	await _growing()
	_bounce()
	_rising_air()
	_calls()
	await _real_platforms()
	quit(1 if rig.failed else 0)


## Hangs by the left hand from something 2 m up.
func _hang_from(body: PhysicsBody3D) -> void:
	rig.left = Vector3(-0.2, 0.3, -0.1)
	rig.right = Vector3(0.25, -0.3, -0.3)
	rig.start(body.position - Vector3(-0.2, 1.11, -0.1))
	rig.player.left_hand.grip = 1.0
	rig.run(0.1)
	rig.check("holds on to it", rig.player.left_hand.state == PlayerHand.GRIPPING)


## A static body moved by code only, like the vines and rising stems.
func _code_moved_vine() -> void:
	print("- vine moved by code")
	var vine := rig.box(Vector3(0.4, 0.2, 0.4), Vector3(0, 2.3, 0))
	_hang_from(vine)
	var off := rig.player.left_hand.spot - vine.position
	var head_off := rig.eyes() - vine.position
	var slip := 0.0
	var lag := 0.0
	for i in 90:
		var t := (i + 1) / 90.0
		vine.position = Vector3(1.5 * (1.0 - cos(t * PI)), 2.3, 0)
		rig.tick()
		slip = maxf(slip, rig.player.left_hand.spot.distance_to(vine.position + off))
		lag = maxf(lag, rig.eyes().distance_to(vine.position + head_off))
		if i == 44:
			break
	rig.check("the hand follows exactly", slip < 0.00001, "%.6f m" % slip)
	rig.check("the body follows exactly", lag < 0.0005, "%.6f m" % lag)
	rig.check("Player.velocity shows the ride", absf(rig.player.velocity.x - 1.5 * PI) < 0.1, "%.2f m/s" % rig.player.velocity.x)
	rig.player.left_hand.grip = 0.0
	rig.tick()
	rig.check("letting go flings at the vine's speed", rig.player.velocity.x > 4.4 and rig.player.velocity.x < 4.8, "%.2f m/s, vine 4.71" % rig.player.velocity.x)
	rig.finish()
	vine.free()


## A big slowly turning body, like the windmill sails.
func _turning_sail() -> void:
	print("- turning sail")
	var sail := rig.box(Vector3(6, 0.2, 0.4), Vector3(0, 5, 0))
	rig.left = Vector3(-0.2, 0.3, -0.1)
	rig.right = Vector3(0.25, -0.3, -0.3)
	rig.start(Vector3(2.6, 3.89, 0.1))
	rig.player.left_hand.grip = 1.0
	rig.run(0.1)
	var on_sail := sail.transform.affine_inverse() * rig.player.left_hand.spot
	var slip := 0.0
	for i in 45:
		sail.rotate_z(-0.628 / 90.0)
		rig.tick()
		slip = maxf(slip, rig.player.left_hand.spot.distance_to(sail.transform * on_sail))
	rig.check("the hand turns with the body", slip < 0.0001 and rig.player.left_hand.state == PlayerHand.GRIPPING, "%.6f m" % slip)
	rig.player.left_hand.grip = 0.0
	rig.tick()
	var want := on_sail.length() * 0.628
	rig.check("letting go flings at the speed at the hand", absf(rig.player.velocity.length() - want) < 0.15, "%.2f m/s, sail %.2f" % [rig.player.velocity.length(), want])
	rig.finish()
	sail.free()


## Landing, planting and gripping on something that is already on the move, like jumping onto a platform.
func _first_touch() -> void:
	print("- first touch of a moving thing")
	for speed: Vector3 in [Vector3(2.8, 0, 0), Vector3(0, 1.5, 0), Vector3(0, -1.5, 0)]:
		for way: String in ["landing", "planting", "gripping"]:
			for rate: float in [72.0, 120.0]:
				var lift := rig.box(Vector3(20, 0.25, 4), Vector3(0, 1, 0))
				rig.left = Vector3(-0.2, -0.2, -0.3) if way == "landing" else Vector3(-0.2, -0.6, -0.3)
				rig.right = Vector3(0.2, -0.2, -0.3)
				rig.start(Vector3(0, 1.4 if way == "landing" else 1.6, 0), rate)
				rig.player.left_hand.grip = 1.0 if way == "gripping" else 0.0
				var fastest := 0.0
				var last := rig.eyes() - lift.position
				var on := 0
				for i in roundi(rate):
					lift.position += speed / rate
					rig.tick()
					# Keeps the squeeze fresh until there is something to hold.
					if way == "gripping" and rig.player.left_hand.state != PlayerHand.GRIPPING:
						rig.player.left_hand._squeeze_age = 0.0
						rig.player.left_hand._squeeze_used = false
					var now := rig.eyes() - lift.position
					var touching := rig.player.ground() != null or rig.player.is_supported()
					on = on + 1 if touching else 0
					if on > 1:
						fastest = maxf(fastest, Vector2(now.x - last.x, now.z - last.z).length() * rate)
					last = now
				rig.check("%s, moving %s m/s, %.0f Hz: never thrown faster than it moves" % [way, speed, rate], on > 5 and fastest < Vector2(speed.x, speed.z).length() + 0.05, "%.2f m/s" % fastest)
				rig.finish()
				lift.free()


## A grip that goes over to another body, like from a plant to the part of it that floats off.
func _passed_on() -> void:
	print("- grip passed on to another body")
	for way: String in ["gripping", "planted"]:
		for kind: String in ["static", "rigid"]:
			for rate: float in [72.0, 120.0]:
				var speed := Vector3(1.5, 0.6 if way == "gripping" else 0.0, 0)
				var old := rig.box(Vector3(3, 0.2, 3), Vector3(0, 2.3 if way == "gripping" else 0.9, 0))
				rig.left = Vector3(-0.2, 0.3 if way == "gripping" else -0.3, -0.1)
				rig.right = Vector3(0.25, -0.3, -0.3)
				rig.start(Vector3(0, 1.19 if way == "gripping" else 1.0, 0), rate)
				var player := rig.player
				var hand := player.left_hand
				if way == "gripping":
					hand.grip = 1.0
				else:
					rig.glide(0.2, Vector3(-0.2, -0.61, -0.1), rig.right)
				rig.run(0.1)
				for i in roundi(rate * 0.5):
					old.position += speed / rate
					rig.tick()
				# Halfway through a step: the old body has already moved, and the new one was only just made and put there.
				var spot := hand.spot
				var seen := hand.global_position
				var pace := player.velocity
				old.position += speed / rate
				var body: PhysicsBody3D = RigidBody3D.new() if kind == "rigid" else StaticBody3D.new()
				if kind == "rigid":
					(body as RigidBody3D).freeze = true
				var fresh := rig.box(Vector3(3, 0.2, 3), Vector3(0, 9, 0), Vector3.ZERO, body)
				fresh.position = old.position
				var state := hand.state
				var count := hand.contacts
				var passed := hand.pass_grip(fresh)
				old.free()
				var jump := 0.0
				var seen_jump := 0.0
				var slower := 0.0
				for i in roundi(rate * 0.5):
					rig.tick()
					spot += speed / rate
					seen += speed / rate
					jump = maxf(jump, hand.spot.distance_to(spot))
					seen_jump = maxf(seen_jump, hand.global_position.distance_to(seen))
					slower = maxf(slower, player.velocity.distance_to(pace))
					fresh.position += speed / rate
				var name := "%s to %s, %.0f Hz: " % [way, kind, rate]
				rig.check(name + "still held, by the new body", passed and hand.state == state and state != PlayerHand.FREE and hand.contacts == count and hand.surface.node == fresh)
				rig.check(name + "no jump in place or speed", jump < 0.0001 and seen_jump < 0.0005 and slower < 0.01, "spot %.6f m, seen %.6f m, speed %.4f m/s" % [jump, seen_jump, slower])
				if way == "gripping":
					hand.grip = 0.0
					rig.tick()
					rig.check(name + "flings at the full speed", player.velocity.distance_to(speed) < 0.2, "%s" % player.velocity)
				rig.check(name + "a free hand has nothing to pass on", not player.right_hand.pass_grip(fresh) and player.right_hand.state == PlayerHand.FREE)
				rig.finish()
				fresh.free()


func _vanishing() -> void:
	print("- body freed while gripped and while planted on")
	var vine := rig.box(Vector3(0.4, 0.2, 0.4), Vector3(0, 2.3, 0))
	_hang_from(vine)
	heard.clear()
	rig.player.left_hand.ungripped.connect(func() -> void: heard.append("ungripped"))
	vine.free()
	rig.run(0.05)
	rig.check("lets go cleanly and falls", rig.player.left_hand.state == PlayerHand.FREE and rig.player.velocity.y < 0.0 and rig.player.velocity.length() < 1.0 and heard == ["ungripped"], "%s %s" % [rig.player.velocity, heard])
	rig.finish()

	var stump := rig.box(Vector3(0.6, 0.5, 0.6), Vector3(0, 0.25, -0.4))
	rig.left = Vector3(-0.1, 0.0, -0.4)
	rig.right = Vector3(0.1, 0.0, -0.4)
	rig.start(Vector3(0, 0, 0.1))
	rig.glide(1.5, Vector3(-0.1, -0.4, -0.5), Vector3(0.1, -0.4, -0.5))
	rig.run(0.1)
	rig.check("plants push back firmly", rig.player.is_supported() and rig.eyes().y > 0.69, "head %.3f m" % rig.eyes().y)
	stump.free()
	rig.run(0.3)
	rig.check("losing it drops the body back to the floor", absf(rig.eyes().y - 0.65) < 0.002 and not rig.player.left_hand.state == PlayerHand.GRIPPING, "head %.3f m" % rig.eyes().y)
	rig.finish()


func _shrinking() -> void:
	print("- body shrinks away while gripped")
	var vine := rig.box(Vector3(0.4, 0.4, 0.4), Vector3(0, 2.4, 0))
	_hang_from(vine)
	var fastest := 0.0
	for i in 60:
		vine.scale = Vector3.ONE * maxf(1.0 - i / 45.0, 0.01)
		await physics_frame
		rig.tick()
		if rig.player.is_supported():
			fastest = maxf(fastest, rig.player.velocity.length())
	rig.check("lets go without a jerk", not rig.player.is_supported() and fastest < 0.5, "%.2f m/s while held" % fastest)
	rig.finish()
	vine.free()


## A plant growing back under a planted hand pushes the hand out instead of swallowing it.
func _growing() -> void:
	print("- plant grows under a planted hand")
	var stump := rig.box(Vector3(0.6, 0.4, 0.6), Vector3(0, 0.2, -0.4))
	rig.left = Vector3(-0.1, 0.0, -0.4)
	rig.right = Vector3(0.1, 0.0, -0.4)
	rig.start(Vector3(0, 0, 0.1))
	rig.glide(1.5, Vector3(-0.1, -0.4, -0.5), Vector3(0.1, -0.4, -0.5))
	var deepest := 1.0
	for i in 90:
		stump.scale.y = 1.0 + i / 90.0
		stump.position.y = 0.2 * stump.scale.y
		await physics_frame
		rig.tick()
		deepest = minf(deepest, rig.player.left_hand.spot.y - 0.4 * stump.scale.y)
	rig.check("the hand rides up on it", deepest > 0.035 and rig.player.left_hand.is_touching(), "never lower than %.3f m above it" % deepest)
	rig.finish()
	stump.free()


## A mushroom cap that throws the player, from inside the planted signal and from landing.
func _bounce() -> void:
	print("- bounce from inside a signal")
	rig.left = Vector3(-0.2, -0.61, -0.2)
	rig.right = Vector3(0.2, -0.61, -0.2)
	rig.start(Vector3(0, 1.5, 0))
	var player := rig.player
	for hand in player.hands:
		hand.planted.connect(func(_at: Vector3, _n: Vector3, speed: float) -> void:
			if speed > 1.0:
				player.velocity = Vector3(1.0, 7.0, 0.0)
				for h in player.hands:
					h.release())
	var top := 0.0
	var start := 0.0
	for i in 200:
		rig.tick()
		if player.velocity.y > 6.0 and start == 0.0:
			start = rig.eyes().y
			for hand in player.hands:
				for c in hand.planted.get_connections():
					hand.planted.disconnect(c.callable)
		top = maxf(top, rig.eyes().y if start > 0.0 else 0.0)
	rig.check("hand bounce at 7 m/s goes 2.5 m high", absf(top - start - 2.5) < 0.08, "%.2f m" % (top - start))
	rig.finish()

	rig.left = Vector3(-0.2, 0.0, -0.2)
	rig.right = Vector3(0.2, 0.0, -0.2)
	rig.start(Vector3(0, 1.5, 0))
	var other := rig.player
	other.landed.connect(func(speed: float) -> void:
		heard.append("%.1f" % speed)
		other.velocity = Vector3(0, 5, 0), CONNECT_ONE_SHOT)
	heard.clear()
	top = 0.0
	for i in 120:
		rig.tick()
		if not heard.is_empty():
			top = maxf(top, rig.eyes().y)
	rig.check("body bounce at 5 m/s goes 1.28 m high", absf(top - 0.65 - 1.28) < 0.06 and heard.size() == 1, "%.2f m, landed at %s m/s" % [top - 0.65, heard])
	rig.finish()


## Setting the speed every step, like the breath: it must be exact and not fight gravity.
func _rising_air() -> void:
	print("- rising air")
	rig.start(Vector3(0, 0, 0))
	for i in 180:
		rig.player.velocity.y = move_toward(rig.player.velocity.y, 5.0, 12.0 / 90.0)
		rig.tick()
	rig.check("holds exactly 5 m/s up", absf(rig.player.velocity.y - 5.0) < 0.001, "%.3f m/s" % rig.player.velocity.y)
	var climbed := rig.eyes().y - 0.65
	rig.check("speeds up at 12 m/s2 as asked", absf(climbed - (10.0 - 25.0 / 24.0)) < 0.15, "%.2f m in 2 s" % climbed)
	rig.run(3.0)
	rig.check("falls again after, no faster than 12 m/s", rig.player.velocity.y >= -12.0)
	rig.finish()


func _calls() -> void:
	print("- calls")
	var vine := rig.box(Vector3(0.4, 0.2, 0.4), Vector3(0, 2.3, 0))
	_hang_from(vine)
	rig.check("is_supported while gripping", rig.player.is_supported())
	rig.player.left_hand.release()
	rig.run(0.3)
	rig.check("release() drops a grip and does not grab again while still squeezed", not rig.player.is_supported() and rig.player.left_hand.squeezing)
	rig.check("max_fall_speed is 12", rig.player.feel.max_fall_speed == 12.0)
	rig.player.teleport(Transform3D(Basis(Vector3.UP, PI), Vector3(3, 1, 4)))
	rig.check("teleport puts the feet there, facing -Z of the target, at rest", rig.eyes().distance_to(Vector3(3, 1.65, 4)) < 0.0001 and rig.player.velocity == Vector3.ZERO
			and (-rig.player.head.global_basis.z).distance_to(Vector3(0, 0, 1)) < 0.001)
	rig.finish()
	vine.free()


## Engine-moved platforms with the real physics loop: standing, planted and gripping.
func _real_platforms() -> void:
	print("- animated platform with the real physics loop")
	Engine.physics_ticks_per_second = 90
	for sync: bool in [true, false]:
		for way: String in ["standing", "planted", "gripping"]:
			var body := AnimatableBody3D.new()
			body.sync_to_physics = sync
			var lift := rig.box(Vector3(2, 0.2, 2), Vector3(0, 0.9, 0), Vector3.ZERO, body)
			rig.left = Vector3(-0.2, -0.3 if way == "standing" else -0.61, -0.3)
			rig.right = Vector3(0.2, -0.3, -0.3)
			rig.start(Vector3(0, 1, 0), 90.0)
			if way == "gripping":
				rig.player.left_hand.grip = 1.0
			elif way == "planted":
				rig.left.y = -0.62
			for i in 10:
				await physics_frame
				rig.tick()
			var head_off := rig.eyes() - lift.position
			var hand_off := rig.player.left_hand.global_position - lift.position
			var worst := 0.0
			var worst_hand := 0.0
			for i in 90:
				var t := (i + 1) / 90.0
				lift.position = Vector3(sin(t * PI) * 1.0, 0.9 + 0.3 * (1.0 - cos(t * PI)), 0)
				await physics_frame
				rig.tick()
				worst = maxf(worst, rig.eyes().distance_to(lift.global_position + head_off))
				if way != "standing":
					rig.player._process(0.0)
					worst_hand = maxf(worst_hand, rig.player.left_hand.global_position.distance_to(lift.global_position + hand_off))
			rig.check("%s, %s: carried along" % [way, "synced" if sync else "unsynced"], worst < 0.05, "at most %.3f m behind" % worst)
			if way != "standing":
				rig.check("  the visible hand stays on it exactly", worst_hand < 0.002, "%.4f m" % worst_hand)
			rig.finish()
			lift.free()
			await physics_frame
