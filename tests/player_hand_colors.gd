extends SceneTree
## One sheet with both hands in every kind of light: columns are poses, rows are lights.
## xvfb-run -a godot --xr-mode off --rendering-method mobile -s tests/player_hand_colors.gd -- progress/name.png [toon shader to try]

const LIGHTS: Array[String] = ["sun", "full shade", "cave", "cave, lamp near", "cave, lamp far", "cave asleep"]
const CELL := Vector2i(420, 260)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(CELL.x * 4, CELL.y * LIGHTS.size())
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_size(root.size)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	player.set_physics_process(false)
	root.add_child(player)
	await process_frame
	var cells: Array[SubViewport] = []
	for y in LIGHTS.size():
		for x in 4:
			cells.append(_cell(player, x, y, load(args[1]) if args.size() > 1 else null))
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var sheet := Image.create(CELL.x * 4, CELL.y * LIGHTS.size(), false, Image.FORMAT_RGB8)
	for i in cells.size():
		var shot := cells[i].get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		@warning_ignore("integer_division")
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % 4 * CELL.x, i / 4 * CELL.y))
		if i % 4 == 1:
			@warning_ignore("integer_division")
			print("%-16s palm: orange %s  blue %s" % [LIGHTS[i / 4], _middle(shot, 0.35), _middle(shot, 0.65)])
	print("saved ", error_string(sheet.save_png(args[0])))
	quit()


## Most common colour around a column of the picture.
func _middle(shot: Image, x: float) -> String:
	var seen := {}
	for i in range(-12, 13):
		for j in range(-12, 13):
			var c := shot.get_pixel(int(shot.get_width() * x) + i, int(shot.get_height() * 0.45) + j).to_html(false)
			seen[c] = seen.get(c, 0) + 1
	var best: String = seen.keys()[0]
	for c: String in seen:
		if seen[c] > seen[best]:
			best = c
	return best


func _cell(player: Player, pose: int, light: int, shader: Shader) -> SubViewport:
	var view := SubViewport.new()
	view.size = CELL
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var cave := light >= 2
	env.background_color = Color(0.09, 0.06, 0.17) if cave else Color(0.36, 0.72, 0.45)
	env.ambient_light_color = Color(0.45, 0.35, 0.8) if cave else Color(0.75, 0.8, 1.0)
	env.ambient_light_energy = 0.4 if cave else 0.45
	if LIGHTS[light] == "cave asleep":
		env.background_color = Color(0.06, 0.07, 0.1)
		env.ambient_light_color = Color(0.45, 0.52, 0.65)
		env.ambient_light_energy = 0.2
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	if not cave:
		var sun := DirectionalLight3D.new()
		view.add_child(sun)
		sun.rotation_degrees = Vector3(-50, 30, 0)
		sun.shadow_enabled = true
		if LIGHTS[light] == "full shade":
			var roof := MeshInstance3D.new()
			roof.mesh = BoxMesh.new()
			(roof.mesh as BoxMesh).size = Vector3(20, 0.2, 20)
			roof.position.y = 3.0
			roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			view.add_child(roof)
	elif LIGHTS[light].begins_with("cave, lamp"):
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.7, 0.35)
		lamp.omni_range = 4.0
		# The far one only just reaches the hands, so nothing should change much.
		lamp.position = Vector3(0.6, 0.9, -1.0) if LIGHTS[light] == "cave, lamp near" else Vector3(1.5, 2.2, -2.4)
		view.add_child(lamp)

	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 40.0
	camera.near = 0.02
	var low := pose == 1 or pose == 3
	camera.look_at_from_position(Vector3(0, -0.45 if low else 0.45, 0.3 if low else 0.25), Vector3(0, 0, 0.0))
	for hand in player.hands:
		var model := hand.model.duplicate() as HandModel
		model.transform = Transform3D(Basis.IDENTITY, Vector3(-0.09 if hand == player.left_hand else 0.09, 0, -0.03))
		view.add_child(model)
		if shader != null:
			for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				(mesh.material_override as ShaderMaterial).shader = shader
				(mesh.material_override as ShaderMaterial).set_shader_parameter("fill", Color(0.75, 0.2, 0.03) if model.side > 0.0 else Color(0.02, 0.18, 0.7))
		var shut := 1.0 if pose >= 2 else 0.0
		model.bend(shut, shut, 0.0, 0.0, Basis.IDENTITY, 0.0, 0.0)
	return view
