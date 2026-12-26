extends SceneTree
## The playground in the engine's own loop, with the real knife.
## godot --headless --xr-mode off -s tests/player_playground_test.gd

var failed := false


func _init() -> void:
	var level := (load("res://scenes/player/playground.tscn") as PackedScene).instantiate()
	root.add_child(level)
	var player: Player = level.get_node("Player")
	var knife: Holdable = level.get_node("Knife")
	var shuttle: Node3D = level.get_node("Course/Shuttle")
	var beam: Node3D = level.get_node("Course/Beam")
	var from := shuttle.position
	for i in 90:
		await physics_frame
	_check("stands on the ground at the start", absf(player.head.global_position.y - 0.65) < 0.003 and absf(player.global_position.z - 5.0) < 0.01, str(player.global_position))
	_check("platforms move and the beam turns", shuttle.position.distance_to(from) > 0.5 and absf(beam.rotation.z) > 0.2)
	_check("the knife finds the chest by itself", knife.global_position.distance_to(player.holster_place(&"chest").origin) < 0.001)

	# Take it with each hand. The blade must point forward and up, and mean the same in both.
	for hand in player.hands:
		var side := hand.model.side
		hand.controller.position = player.head.position + Vector3(0.0, -0.3, -0.1)
		await _wait(5)
		hand.grip = 1.0
		await _wait(3)
		_check("%s takes it" % hand.name, hand.held == knife)
		hand.controller.position = player.head.position + Vector3(-0.25 * side, -0.2, -0.4)
		await _wait(20)
		var blade := -knife.global_basis.z
		var edge := -knife.global_basis.y
		_check("  blade up and forward, edge down and forward", blade.y > 0.6 and blade.z < -0.3 and edge.y < -0.3 and edge.z < -0.6, "blade %s edge %s" % [blade, edge])
		hand.grip = 0.0
		await _wait(15)
		_check("  back at the chest after letting go", hand.held == null and knife.global_position.distance_to(player.holster_place(&"chest").origin) < 0.001)

	# Ride the moving platform and hang from the turning beam.
	player.teleport(Transform3D(Basis.IDENTITY, shuttle.global_position + Vector3(0, 0.15, 0)))
	# Dropping onto something that already moves takes a moment to get up to its speed.
	await _wait(60)
	var off := player.global_position - shuttle.global_position
	var worst := 0.0
	for i in 120:
		await physics_frame
		worst = maxf(worst, (player.global_position - shuttle.global_position).distance_to(off))
	_check("rides the platform", player.ground() == shuttle and worst < 0.001, "%.3f m" % worst)
	level.free()
	quit(1 if failed else 0)


func _wait(steps: int) -> void:
	for i in steps:
		await physics_frame


func _check(what: String, ok: bool, detail := "") -> void:
	print("PASS " if ok else "FAIL ", what, "" if detail.is_empty() else "  [%s]" % detail)
	failed = failed or not ok
