extends SceneTree
## The lift on top of the giant root with a scripted player: it opens under you, carries you 80 m, and
## stepping off never breaks it. GAME_PLAN 8.4.
## godot --headless --xr-mode off --fixed-fps 72 -s tests/gameplay_crown_test.gd

const Rig := preload("res://tests/player_rig.gd")

var rig: Rig
var world: World
var finale: Finale
var crown: Crown
var mover: Mover


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world/world.tscn").instantiate()
	root.add_child(world)
	while not world.is_built:
		await process_frame
	for gate in world.gates:
		gate.open(0.0)
	finale = Finale.new(world)
	root.add_child(finale)
	crown = finale.crown
	mover = world.item(&"CROWN")
	rig = Rig.new()
	root.add_child(rig)
	await _frames(3)
	await _ride("standing on the bud", Vector3(0, -66.5, 0), false)
	await _ride("hanging on its side", Vector3(1.75, -69.3, 0), true)
	await _hop_off()
	await _glow()
	quit(1 if rig.failed else 0)


func _frames(count: int) -> void:
	for i in count:
		if rig.player != null and is_instance_valid(rig.player):
			rig.apply()
		await physics_frame


func _ride(what: String, at: Vector3, hangs: bool) -> void:
	print("- ", what)
	finale.restore([10, 10, 10], true, false, false)
	await _frames(2)
	rig.left = Vector3(-0.5, 0.1, 0) if hangs else Vector3(-0.2, -0.3, -0.35)
	rig.start(at, 72.0)
	rig.player.set_physics_process(true)
	if hangs:
		rig.player.left_hand.grip = 1.0
	await _frames(40)
	rig.check("on the bud", crown.is_ridden(), "%s" % rig.player.global_position)
	var most := 0.0
	var was := rig.eyes()
	crown.open(1.2)
	for i in 72 * 3:
		await _frames(1)
		# In the first moments the player's own legs also straighten, as the feet leave the root.
		if i > 10:
			most = maxf(most, rig.eyes().distance_to(was) * 72.0)
		was = rig.eyes()
	rig.check("it opens without a shove", most < 4.0, "%.1f m/s at most" % most)
	rig.check("still on it, and not inside it", rig.player.ground() == mover and not rig.inside(rig.eyes(), 0.08), "%s" % rig.player.global_position)
	var off := rig.eyes() - mover.global_position
	crown.leave()
	rig.check("it leaves", crown.state == Crown.State.RIDING)
	var worst := 0.0
	var sharpest := 0.0
	var speed := 0.0
	var fastest := 0.0
	was = rig.eyes()
	var time := 0.0
	while crown.state == Crown.State.RIDING:
		await _frames(1)
		time += 1.0 / 72.0
		var now := (rig.eyes().y - was.y) * 72.0
		sharpest = maxf(sharpest, absf(now - speed) * 72.0 if time > 0.1 else 0.0)
		speed = now
		fastest = maxf(fastest, now)
		was = rig.eyes()
		worst = maxf(worst, off.distance_to(rig.eyes() - mover.global_position))
	rig.check("carried all the way", worst < 0.05 and crown.is_ridden(), "%.3f m apart at most, %.1f s, %.2f m/s" % [worst, time, fastest])
	rig.check("softly: never more than 5 m/s2", sharpest < 5.0, "%.1f m/s2" % sharpest)
	rig.check("up over the farm", rig.player.global_position.y > 9.0, "feet at %.1f m" % rig.player.global_position.y)
	rig.finish()


func _hop_off() -> void:
	print("- stepping off")
	finale.restore([10, 10, 10], true, false, false)
	crown.heart.set_state(Heart.State.AWAKE)
	await _frames(2)
	rig.left = Vector3(-0.2, -0.3, -0.35)
	rig.start(Vector3(0, -66.5, 0), 72.0)
	rig.player.set_physics_process(true)
	await _frames(30)
	crown.open(1.2)
	await _frames(100)
	crown.leave()
	await _frames(72 * 5)
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(3.0, -50, 0)))
	while crown.state == Crown.State.RIDING:
		await _frames(1)
	rig.check("it goes on without you", absf(mover.global_position.y - Crown.TOP) < 0.01)

	finale.restore([10, 10, 10], true, false, false)
	crown.heart.set_state(Heart.State.AWAKE)
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(6.0, -82, 6)))
	await _frames(2)
	crown.open(1.2)
	await _frames(100)
	crown.leave()
	await _frames(200)
	rig.check("with nobody on it, it waits", crown.state == Crown.State.OPEN and mover.global_position.y < -68.9)
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, -67.4, 0)))
	await _frames(72 * 2 + 40)
	rig.check("and leaves when you come later", crown.state == Crown.State.RIDING)
	rig.finish()


func _glow() -> void:
	print("- hands in the dark")
	finale.restore([], true, false, false)
	rig.left = Vector3(-0.2, -1.5, -0.35)
	rig.start(Vector3(7.0, -82.9, 0), 72.0)
	rig.player.set_physics_process(true)
	await _frames(60)
	var lit := func() -> int: return finale._glows.filter(func(light: OmniLight3D) -> bool: return light.visible).size()
	rig.check("a planted hand leaves a glow", lit.call() > 0)
	rig.left = Vector3(-0.2, -0.3, -0.35)
	await _frames(1)
	await _frames(72 * 5)
	rig.check("that fades in 4 s", lit.call() == 0)
	rig.finish()
