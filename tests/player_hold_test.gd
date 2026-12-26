extends SceneTree
## Planted and gripping hands are fixed points: no drift, no jitter, no sliding.
## godot --headless --xr-mode off -s tests/player_hold_test.gd

const Rig := preload("res://tests/player_rig.gd")

var rig: Rig


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	rig.box(Vector3(20, 0.2, 20), Vector3(0, -0.1, 0))
	rig.mesh_box(Vector3(3, 0.2, 3), Vector3(6, 2.3, 0))
	await physics_frame
	await physics_frame

	rig.start()
	rig.run(1.0)
	rig.check("stands at body height", absf(rig.eyes().y - rig.player.feel.body_height) < 0.001, "%.4f m" % rig.eyes().y)
	var stood := rig.eyes()
	rig.run(5.0)
	rig.check("standing does not drift", rig.eyes().distance_to(stood) < 0.0005, "%.6f m" % rig.eyes().distance_to(stood))
	rig.finish()

	for shake: float in [0.0, 0.001]:
		for both: bool in [false, true]:
			_planted(shake, both)
	for shake: float in [0.0, 0.001]:
		for both: bool in [false, true]:
			_hanging(shake, both)
	_two_hands()
	_free_hand_swings()
	quit(1 if rig.failed else 0)


## Hands pressed on the floor hold the body up for ten seconds.
func _planted(shake: float, both: bool) -> void:
	rig.left = Vector3(-0.2, -0.45, -0.3)
	rig.right = Vector3(0.2, -0.45 if both else -0.2, -0.3)
	rig.start()
	rig.glide(0.4, Vector3(-0.2, -0.8, -0.3), Vector3(0.2, -0.8, -0.3) if both else rig.right)
	rig.noise = shake
	rig.run(0.5)
	var what := "%s planted, %.0f mm shake: " % ["two hands" if both else "one hand", shake * 1000.0]
	rig.check(what + "holds the body up", rig.player.left_hand.state == PlayerHand.PLANTED and rig.eyes().y > 0.8, "head %.3f m" % rig.eyes().y)
	_watch(what, both, 0.001 if shake == 0.0 else 0.006)
	rig.finish()


## Hands gripping a ceiling carry the body for ten seconds.
func _hanging(shake: float, both: bool) -> void:
	_hang(both)
	rig.noise = shake
	rig.run(0.5)
	var what := "%s hanging, %.0f mm shake: " % ["two hands" if both else "one hand", shake * 1000.0]
	rig.check(what + "holds on to the ceiling", rig.player.left_hand.state == PlayerHand.GRIPPING and rig.eyes().y > 1.8, "head %.3f m" % rig.eyes().y)
	_watch(what, both, 0.001 if shake == 0.0 else 0.006)
	rig.finish()


func _hang(both: bool) -> void:
	rig.left = Vector3(-0.2, 0.3, -0.1)
	rig.right = Vector3(0.2, 0.3, -0.1) if both else Vector3(0.25, -0.3, -0.3)
	rig.start(Vector3(6, 1.24, 0))
	rig.player.left_hand.grip = 1.0
	rig.player.right_hand.grip = 1.0 if both else 0.0
	rig.run(0.1)


## Ten seconds: hands must not move at all, the head may only follow real shake and never wander.
func _watch(what: String, both: bool, head_limit: float) -> void:
	var left := rig.player.left_hand
	var right := rig.player.right_hand
	var spots: Array[Vector3] = [left.spot, right.spot]
	var seen := left.global_position
	var tip := left.model.global_transform * left.model.fingertip()
	var middle := rig.eyes()
	var first := Vector3.ZERO
	var last := Vector3.ZERO
	var drift := 0.0
	var seen_drift := 0.0
	var tip_drift := 0.0
	var sway := 0.0
	var steps := int(rig.hz * 10.0)
	for i in steps:
		rig.tick()
		drift = maxf(drift, left.spot.distance_to(spots[0]))
		if both:
			drift = maxf(drift, right.spot.distance_to(spots[1]))
		seen_drift = maxf(seen_drift, left.global_position.distance_to(seen))
		tip_drift = maxf(tip_drift, (left.model.global_transform * left.model.fingertip()).distance_to(tip))
		sway = maxf(sway, rig.eyes().distance_to(middle))
		if i < rig.hz:
			first += rig.eyes() / rig.hz
		elif i >= steps - rig.hz:
			last += rig.eyes() / rig.hz
	rig.check(what + "hand drift over 10 s is zero", drift == 0.0, "%.7f m" % drift)
	rig.check(what + "visible hand and fingertip stay put", seen_drift < 0.0002 and tip_drift < 0.0002, "%.6f / %.6f m" % [seen_drift, tip_drift])
	rig.check(what + "head does not wander", first.distance_to(last) < 0.0005, "%.6f m" % first.distance_to(last))
	rig.check(what + "head shake stays small", sway < head_limit, "%.4f m" % sway)


## Both hands grip, then one pulls: neither slides and the body goes in between.
func _two_hands() -> void:
	_hang(true)
	rig.run(0.2)
	var spots: Array[Vector3] = [rig.player.left_hand.spot, rig.player.right_hand.spot]
	var before := rig.eyes()
	rig.glide(0.3, rig.left, rig.right + Vector3(0, -0.2, 0))
	rig.check("two grips: one hand pulls 20 cm, body goes half way", absf(rig.eyes().y - before.y - 0.1) < 0.01, "%.3f m" % (rig.eyes().y - before.y))
	rig.check("two grips: neither hand slides", rig.player.left_hand.spot == spots[0] and rig.player.right_hand.spot == spots[1])
	var held := rig.eyes()
	rig.player.right_hand.grip = 0.0
	var jump := 0.0
	for i in 30:
		var was := rig.eyes()
		rig.tick()
		jump = maxf(jump, rig.eyes().distance_to(was))
	rig.check("letting one hand go does not pop the body", jump < 0.002 and rig.eyes().distance_to(held) < 0.004, "%.4f m" % jump)
	rig.finish()


## The free hand swinging around does not disturb a hanging body.
func _free_hand_swings() -> void:
	_hang(false)
	rig.run(0.2)
	var held := rig.eyes()
	var worst := 0.0
	for i in 200:
		rig.right = Vector3(0.25 + 0.2 * sin(i * 0.2), -0.3 + 0.2 * cos(i * 0.31), -0.3)
		rig.tick()
		worst = maxf(worst, rig.eyes().distance_to(held))
	rig.check("swinging the free hand does not move a hanging body", worst < 0.0005, "%.6f m" % worst)
	rig.finish()
