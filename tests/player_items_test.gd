extends SceneTree
## Holster, feel values, feel panel, turning and recentring.
## godot --headless --xr-mode off -s tests/player_items_test.gd

const Rig := preload("res://tests/player_rig.gd")


## Stands in for the knife. Has its own _ready, like the real one may.
class Tool extends Holdable:
	var log: Array[String] = []
	var held_steps := 0

	func _ready() -> void:
		log.append("ready")

	func _on_taken(_hand: PlayerHand) -> void:
		log.append("taken")

	func _on_stowed() -> void:
		log.append("stowed")

	func _on_held(_hand: PlayerHand, _delta: float) -> void:
		held_steps += 1


var rig: Rig


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	rig.box(Vector3(60, 0.2, 60), Vector3(0, -0.1, 0))
	rig.box(Vector3(6, 4, 0.2), Vector3(0, 2, -5.1))
	rig.box(Vector3(3, 0.2, 3), Vector3(20, 2.3, 0))
	await physics_frame
	await physics_frame

	await _holster()
	_values()
	_panel()
	_turning()
	_recentre()
	await _real_loop()
	quit(1 if rig.failed else 0)


func _holster() -> void:
	print("- holster")
	var tool := Tool.new()
	tool.grip_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.05))
	tool.position = Vector3(5, 5, 5)
	rig.add_child(tool)
	rig.start()
	await process_frame
	rig.run(0.5)
	var player := rig.player
	var place := player.holster_place(&"chest")
	rig.check("goes to the chest by itself", tool.global_position.distance_to(place.origin) < 0.001, "%.3f m below the eyes" % (rig.eyes().y - tool.global_position.y))

	rig.player.right_hand.grip = 1.0
	rig.run(0.1)
	rig.check("squeezing away from it takes nothing", player.right_hand.held == null)
	rig.player.right_hand.grip = 0.0
	var chest := Vector3(0.05, -0.28, -0.15)
	rig.glide(0.2, rig.left, chest)
	rig.player.right_hand.grip = 1.0
	rig.tick()
	rig.check("squeezing at the chest takes it", player.right_hand.held == tool and tool.hand == player.right_hand and tool.log == ["ready", "taken"], str(tool.log))
	rig.glide(0.2, rig.left, Vector3(0.3, -0.2, -0.5))
	var want := player.right_hand.global_transform * tool.grip_in(player.right_hand)
	rig.check("sits in the hand at grip_offset", tool.global_position.distance_to(want.origin) < 0.0001 and tool.held_steps > 15, "%d held steps" % tool.held_steps)

	# The hand with the item pushes off things, but cannot grip them.
	rig.glide(0.2, rig.left, Vector3(0.3, 0.0, -0.3))
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0, -4.6)))
	rig.glide(1.0, rig.left, Vector3(0.3, 0.0, -0.42))
	rig.check("a hand with an item plants but does not grip", player.right_hand.state == PlayerHand.PLANTED and player.right_hand.held == tool)
	rig.player.right_hand.grip = 0.0
	rig.tick()
	rig.check("letting go stows it", player.right_hand.held == null and tool.hand == null and tool.log[-1] == "stowed")
	rig.run(0.2)
	rig.check("it is back at the chest within 0.2 s", tool.global_position.distance_to(player.holster_place(&"chest").origin) < 0.001)

	# Smooth: moving the head fast moves the holster just as far, never more, and small looks do not turn it.
	rig.player.teleport(Transform3D.IDENTITY)
	rig.player.head.basis = Basis(Vector3.UP, deg_to_rad(15.0))
	rig.run(0.5)
	rig.check("a small look around does not turn the holster", tool.global_position.x > -0.001 and absf(tool.global_position.x) < 0.001, "%.4f m" % tool.global_position.x)
	for i in 45:
		rig.player.head.basis = Basis(Vector3.UP, deg_to_rad(lerpf(15.0, 90.0, (i + 1) / 45.0)))
		rig.tick()
	rig.run(1.0)
	rig.check("turning around takes it along", tool.global_position.x < -0.11, "%s" % tool.global_position)
	tool.free()
	rig.tick()
	rig.check("an item that is freed leaves no trace", player.right_hand.held == null)
	rig.finish()


func _values() -> void:
	print("- feel values")
	var path := "user://feel_test.tres"
	var feel := Feel.new()
	feel.jump = 1.4
	feel.snap_turn = 0.0
	feel.hand_forward = -0.03
	feel.save(path)
	var back := Feel.load_saved(path)
	rig.check("saving and loading keeps them", is_equal_approx(back.jump, 1.4) and back.snap_turn == 0.0 and is_equal_approx(back.hand_forward, -0.03) and back.weight == Feel.new().weight)
	feel.weight = 900.0
	feel.jump = NAN
	feel.save(path)
	back = Feel.load_saved(path)
	rig.check("a broken file is made safe", back.weight == 16.0 and is_finite(back.jump), "weight %.1f, jump %.2f" % [back.weight, back.jump])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var off := ""
	for v in feel.values():
		var steps: float = (Feel.new().get(v.name) - v.low) / v.step
		if absf(steps - roundf(steps)) > 0.01 or Feel.new().get(v.name) < v.low or Feel.new().get(v.name) > v.high:
			off += v.name + " "
	rig.check("every default sits on its own slider", off.is_empty() and feel.values().size() == 18, "%d values %s" % [feel.values().size(), off])


func _panel() -> void:
	print("- feel panel")
	var saved := FileAccess.get_file_as_bytes(Feel.PATH) if FileAccess.file_exists(Feel.PATH) else PackedByteArray()
	rig.start()
	rig.run(0.2)
	var player := rig.player
	var panel: FeelPanel = player.get_node("FeelPanel")
	player.left_hand.stick_click = true
	rig.run(0.1)
	rig.check("one stick alone does nothing", not panel.visible)
	player.right_hand.stick_click = true
	rig.run(0.1)
	rig.check("both sticks show it in front of you", panel.visible and panel.global_position.distance_to(rig.eyes()) < 0.6, "%.2f m away" % panel.global_position.distance_to(rig.eyes()))
	player.left_hand.stick_click = false
	player.right_hand.stick_click = false

	var before := player.feel.jump
	_reach(panel.knob_place(&"jump"), panel)
	rig.check("near the panel a hand does not grab the world", player.right_hand.busy)
	player.right_hand.trigger = 1.0
	rig.run(0.05)
	rig.check("pinching a knob does not change the value", player.feel.jump == before)
	_reach(panel.knob_place(&"jump") + Vector3(0.05, 0, 0), panel)
	rig.check("dragging right raises it at once", player.feel.jump > before + 0.15, "%.2f to %.2f" % [before, player.feel.jump])
	player.right_hand.trigger = 0.0
	rig.run(0.05)
	rig.check("letting go saves it", is_equal_approx(Feel.load_saved().jump, player.feel.jump))
	var on_first := PackedStringArray()
	for row in panel._rows:
		if row.label.visible:
			on_first.append(row.name)
	on_first.sort()
	rig.check("the first page has only the four main values", ",".join(on_first) == "body_height,jump,speed_cap,weight", ",".join(on_first))
	_reach(panel.page_place(), panel)
	player.right_hand.trigger = 1.0
	rig.run(0.3)
	player.right_hand.trigger = 0.0
	rig.run(0.05)
	var turn_before := player.feel.snap_turn
	_reach(panel.knob_place(&"snap_turn"), panel)
	player.right_hand.trigger = 1.0
	rig.run(0.05)
	_reach(panel.knob_place(&"snap_turn") + Vector3(-0.1, 0, 0), panel)
	player.right_hand.trigger = 0.0
	rig.run(0.05)
	rig.check("one pinch opens the second page, and its sliders work", panel._page == 1 and turn_before == 45.0 and player.feel.snap_turn == 0.0, "turn %.0f" % player.feel.snap_turn)
	_reach(panel.reset_place(), panel)
	player.right_hand.grip = 1.0
	rig.run(0.3)
	rig.check("a short hold does not reset", player.feel.jump > before)
	rig.run(0.5)
	rig.check("holding reset brings both pages back", player.feel.jump == before and player.feel.snap_turn == 45.0 and Feel.load_saved().jump == before)
	player.right_hand.grip = 0.0
	player.teleport(Transform3D(Basis.IDENTITY, Vector3(4, 0, 0)))
	rig.tick()
	rig.check("it hides when you go away", not panel.visible and not player.right_hand.busy)
	rig.finish()
	if saved.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Feel.PATH))
	else:
		FileAccess.open(Feel.PATH, FileAccess.WRITE).store_buffer(saved)


## Moves the right hand until its pinch point is at a place on the panel.
func _reach(place: Vector3, panel: FeelPanel) -> void:
	for i in 40:
		var off := panel.global_transform * place - rig.player.right_hand.pinch_point()
		rig.right += rig.player._rig.global_basis.inverse() * off.limit_length(0.03)
		rig.tick()


func _turning() -> void:
	print("- snap turn")
	rig.right = Vector3(0.2, -0.3, -0.35)
	rig.start()
	rig.run(0.2)
	var eyes := rig.eyes()
	var player := rig.player
	player.right_hand.stick.x = 1.0
	rig.run(0.2)
	var yaw := rad_to_deg(player.head.global_basis.get_euler().y)
	rig.check("stick right turns 45 degrees once, on the spot", absf(yaw + 45.0) < 0.01 and rig.eyes().distance_to(eyes) < 0.0005, "%.1f degrees" % yaw)
	player.right_hand.stick.x = 0.0
	rig.tick()
	player.feel.snap_turn = 0.0
	player.right_hand.stick.x = 1.0
	rig.tick()
	rig.check("0 turns it off", absf(rad_to_deg(player.head.global_basis.get_euler().y) - yaw) < 0.01)
	rig.finish()

	# Turning or arriving next to a wall leaves the real hand behind it. That must not throw the player.
	for rate: float in [72.0, 120.0]:
		rig.right = Vector3(0.45, -0.2, -0.1)
		rig.left = Vector3(-0.2, -0.3, 0.0)
		rig.start(Vector3(0, 0, -4.75), rate)
		rig.run(0.2)
		eyes = rig.eyes()
		rig.player.right_hand.stick.x = -1.0
		rig.run(0.5)
		rig.check("turning a hand into a wall does not push you off it (%.0f Hz)" % rate, rig.eyes().distance_to(eyes) < 0.01
				and rig.player.right_hand.spot.z > -4.96, "%.3f m" % rig.eyes().distance_to(eyes))
		rig.glide(0.25, rig.left, rig.right + Vector3(0.2, 0, 0))
		rig.check("pushing with that hand still works (%.0f Hz)" % rate, rig.eyes().z > eyes.z + 0.1, "%.3f m" % (rig.eyes().z - eyes.z))
		rig.finish()
	rig.right = Vector3(0.2, -0.3, -0.5)
	rig.start()
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0, -4.8)))
	rig.run(0.5)
	rig.check("arriving with a hand behind a wall does not push you off it", absf(rig.eyes().z + 4.8) < 0.01, "%.3f m" % (rig.eyes().z + 4.8))
	rig.finish()

	rig.right = Vector3(0.2, -0.3, -0.35)
	rig.left = Vector3(-0.2, 0.3, -0.1)
	rig.start(Vector3(20, 1.24, 0))
	rig.player.left_hand.grip = 1.0
	rig.run(0.2)
	var spot := rig.player.left_hand.spot
	rig.player.right_hand.stick.x = 1.0
	rig.run(0.2)
	var hand := rig.player.left_hand
	rig.check("turning while hanging keeps the hand on its spot and the real hand with it",
			hand.spot == spot and hand.state == PlayerHand.GRIPPING and hand.slack.length() < 0.001, "%.4f m apart" % hand.slack.length())
	rig.finish()


## The headset moves its zero point. The player must stay where they are, not land in a wall.
func _recentre() -> void:
	print("- recentring")
	for asked: bool in [true, false]:
		rig.left = Vector3(-0.2, -0.3, -0.3)
		rig.right = Vector3(0.2, -0.3, -0.3)
		rig.start(Vector3(0, 0, -4.75))
		rig.run(0.3)
		var player := rig.player
		var before := player.head.global_transform
		if asked:
			player._recentring = 1.0
		# The room origin jumps and turns: head and hands get new numbers without really moving.
		var jump := Transform3D(Basis(Vector3.UP, deg_to_rad(70.0)), Vector3(-0.9, 0.0, 0.7) if asked else Vector3(-2.0, 0.1, 1.0))
		var worst := 0.0
		player.head.transform = jump * player.head.transform
		player.left_hand.controller.transform = jump * player.left_hand.controller.transform
		player.right_hand.controller.transform = jump * player.right_hand.controller.transform
		for i in 45:
			player.step(1.0 / 90.0)
			worst = maxf(worst, player.head.global_position.distance_to(before.origin))
		rig.check("%s: the view stays put next to a wall" % ("recentre button" if asked else "tracking jump"),
				worst < 0.001 and player.head.global_basis.is_equal_approx(before.basis) and not rig.inside(rig.eyes(), 0.145), "%.5f m" % worst)
		rig.finish()


## Runs the untouched scene in the engine's own loop, the way the game will.
func _real_loop() -> void:
	print("- the scene in the real loop")
	var player: Player = Rig.PLAYER.instantiate()
	player.position = Vector3(3, 1.0, 2)
	rig.add_child(player)
	for i in 80:
		await physics_frame
	rig.check("drops to the floor and stands there", absf(player.head.global_position.y - player.feel.body_height) < 0.002 and player.ground() != null, "%.3f m" % player.head.global_position.y)
	rig.check("is in group player, and its body is on layer 3 only", player.is_in_group(&"player") and player.collision_layer == 4)
	rig.check("the node stands at the player's feet", player.global_position.distance_to(Vector3(3, 0, 2)) < 0.002, str(player.global_position))
	player.free()
