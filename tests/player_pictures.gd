extends SceneTree
## Takes pictures of the hands and the feel panel in the playground, without a headset.
## xvfb-run -a godot --xr-mode off -s tests/player_pictures.gd -- progress/20261226-1500

const Rig := preload("res://tests/player_rig.gd")

var rig: Rig
var camera := Camera3D.new()
var prefix := "progress/player"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		prefix = args[0]
	root.size = Vector2i(1280, 960)
	rig = Rig.new()
	root.add_child(rig)
	var level := (load("res://scenes/player/playground.tscn") as PackedScene).instantiate()
	var spare := level.get_node("Player")
	level.remove_child(spare)
	spare.free()
	root.add_child(level)
	root.add_child(camera)
	camera.near = 0.02
	await physics_frame
	await physics_frame

	# Standing with loose hands, seen through the player's eyes.
	rig.left = Vector3(-0.17, -0.2, -0.4)
	rig.right = Vector3(0.17, -0.2, -0.4)
	rig.start(Vector3(0, 0, 5))
	rig.run(0.4)
	_eyes(-15.0)
	await _shoot("hands-free")

	# Resting on the floor.
	rig.glide(0.8, Vector3(-0.2, -0.62, -0.32), Vector3(0.2, -0.62, -0.32))
	rig.run(0.4)
	_eyes(-50.0)
	await _shoot("hands-planted-floor")
	_beside(rig.player.right_hand.spot, Vector3(0.38, 0.12, -0.06))
	await _shoot("hand-planted-floor-side")
	rig.finish()

	# Pressed on a wall.
	rig.left = Vector3(-0.18, 0.05, -0.25)
	rig.right = Vector3(0.18, 0.05, -0.25)
	rig.start(Vector3(0, 0, -16.3))
	rig.glide(1.5, Vector3(-0.18, 0.05, -0.42), Vector3(0.18, 0.05, -0.42))
	rig.run(0.3)
	_eyes(0.0)
	await _shoot("hands-planted-wall")
	_beside(rig.player.right_hand.spot, Vector3(0.4, 0.05, 0.12))
	await _shoot("hand-planted-wall-side")
	rig.finish()

	# Climbing: one hand over a hold, one on the bare wall.
	rig.left = Vector3(-0.35, 0.5, -0.2)
	rig.right = Vector3(0.35, 0.2, -0.2)
	rig.start(Vector3(-1.65, 0.0, -16.2))
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(-1.65, 1.2, -16.2)))
	for i in 12:
		rig.left.z -= 0.025 if i < 9 else 0.0
		rig.right.z -= 0.025
		rig.left.y -= 0.0 if i < 9 else 0.02
		rig.player.velocity = Vector3.ZERO
		_squeeze(1.0 if i > 9 else 0.0)
		rig.tick()
	rig.run(0.4)
	_eyes(10.0)
	await _shoot("hands-gripping-wall")
	_beside(rig.player.right_hand.spot, Vector3(0.32, 0.12, 0.25))
	await _shoot("hand-gripping-wall-side")
	_beside(rig.player.left_hand.spot, Vector3(-0.3, 0.14, 0.2))
	await _shoot("hand-gripping-hold-side")
	_squeeze(0.0)
	rig.finish()

	# Hanging from the ceiling.
	rig.left = Vector3(-0.2, 0.4, -0.2)
	rig.right = Vector3(0.2, 0.4, -0.2)
	rig.start(Vector3(8, 0, -7))
	rig.player.teleport(Transform3D(Basis.IDENTITY, Vector3(8, 0.63, -7)))
	_squeeze(1.0)
	rig.run(0.4)
	_eyes(40.0)
	await _shoot("hands-gripping-ceiling")
	_beside(rig.player.right_hand.spot, Vector3(0.4, -0.15, 0.1))
	await _shoot("hand-gripping-ceiling-side")
	_squeeze(0.0)
	rig.finish()

	# Taking the knife from the chest, with either hand.
	for hand_name: String in ["right", "left"]:
		var way := 1.0 if hand_name == "right" else -1.0
		var other := Vector3(-0.2 * way, -0.25, -0.35)
		var near := Vector3(0.05 * way, -0.28, -0.15)
		var out := Vector3(0.1 * way, -0.12, -0.36)
		rig.left = other if way > 0.0 else near
		rig.right = near if way > 0.0 else other
		rig.start(Vector3(0, 0, 5))
		rig.player.add_holdable(level.get_node("Knife"))
		rig.run(0.3)
		if way > 0.0:
			_eyes(-45.0)
			await _shoot("knife-at-chest")
		var hand := rig.player.right_hand if way > 0.0 else rig.player.left_hand
		hand.grip = 1.0
		rig.run(0.05)
		rig.glide(0.4, other if way > 0.0 else out, out if way > 0.0 else other)
		_eyes(-10.0)
		await _shoot("knife-in-%s-hand" % hand_name)
		_beside(hand.spot, Vector3(-0.35 * way, 0.05, 0.02))
		await _shoot("knife-in-%s-hand-side" % hand_name)
		_beside(hand.spot, Vector3(0.1 * way, 0.12, -0.33))
		await _shoot("knife-in-%s-hand-front" % hand_name)
		_squeeze(0.0)
		if way > 0.0:
			rig.finish()

	# The feel panel.
	rig.run(0.3)
	rig.player.left_hand.stick_click = true
	rig.player.right_hand.stick_click = true
	rig.tick()
	rig.player.left_hand.stick_click = false
	rig.player.right_hand.stick_click = false
	var panel: FeelPanel = rig.player.get_node("FeelPanel")
	_reach(panel, panel.knob_place(&"weight"))
	_eyes(-20.0)
	await _shoot("feel-panel-first-page")
	_reach(panel, panel.page_place())
	rig.player.right_hand.trigger = 1.0
	rig.run(0.1)
	rig.player.right_hand.trigger = 0.0
	rig.run(0.2)
	_eyes(-20.0)
	await _shoot("feel-panel-second-page")
	rig.finish()
	quit()


func _squeeze(amount: float) -> void:
	for hand in rig.player.hands:
		hand.grip = amount


func _reach(panel: FeelPanel, place: Vector3) -> void:
	for i in 60:
		var off := panel.global_transform * place - rig.player.right_hand.pinch_point()
		rig.right += off.limit_length(0.03)
		rig.tick()


## Looks through the player's eyes, tipped up or down.
func _eyes(tip: float) -> void:
	camera.fov = 80.0
	camera.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tip)), rig.eyes())


func _beside(at: Vector3, from: Vector3) -> void:
	camera.fov = 45.0
	camera.look_at_from_position(at + from, at)


func _shoot(what: String) -> void:
	camera.make_current()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "%s-%s.png" % [prefix, what]
	print(path, " ", error_string(root.get_texture().get_image().save_png(path)), "  L", rig.player.left_hand.state, " R", rig.player.right_hand.state)
