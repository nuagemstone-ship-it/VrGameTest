extends SceneTree
## Pictures and measured cost of every area, from the eye height of a player.
## xvfb-run -a godot --rendering-method mobile --xr-mode off -s tests/world_pictures.gd -- <folder> <asleep|awake> [name of one view]

## name: eye, looked at, area whose sleep matters, how far the farm has changed
const VIEWS := {
	"farm-start": [Vector3(0, 0.05, 12.3), Vector3(-0.8, 0.6, 0), 0],
	"farm-late": [Vector3(0, 0.05, 12.3), Vector3(-0.8, 0.9, 0), 6],
	"farm-dusk": [Vector3(13, 1.2, 8), Vector3(-6, 1.8, -3), 9],
	"farm-house": [Vector3(-3, 1.0, 13.5), Vector3(-10, 2.0, 4), 6],
	"farm-edge": [Vector3(5, 1.2, -16.5), Vector3(-2, 1.0, 2), 6],
	"hole": [Vector3(0.6, 1.1, 4.4), Vector3(0, -5, -0.5), 6],
	"layer1-top": [Vector3(3.6, -5.7, 3.8), Vector3(-2.5, -11, -3), 2],
	"layer1-heart": [Vector3(-2.9, -17.45, 4.6), Vector3(1.0, -12.5, -2.5), 2],
	"layer1-caps": [Vector3(-3.2, -15.8, -3.2), Vector3(-0.6, -11.8, 5.5), 2],
	"layer2-heart": [Vector3(3.0, -27.1, -7.3), Vector3(-2.5, -28.5, 5), 5],
	"layer2-floor": [Vector3(5.5, -40.3, -4.5), Vector3(-3.5, -34, 3.9), 5],
	"layer2-ceiling": [Vector3(-6.2, -23.8, 0.5), Vector3(3, -24.5, -5), 5],
	"layer3-heart": [Vector3(2.0, -49.7, -4.6), Vector3(-1.5, -56, 4), 7],
	"layer3-floor": [Vector3(0.2, -60.1, 4.6), Vector3(-2, -52, -5), 7],
	"root-gate": [Vector3(4.6, -61.3, 0.5), Vector3(-1, -72, -0.5), 8],
	"root-floor": [Vector3(6.5, -82.2, 6.5), Vector3(-0.5, -76, -0.5), 8],
	"root-knot": [Vector3(4.2, -76, 3.6), Vector3(0, -74, -1), 8],
	"shaft-down": [Vector3(1.4, -4.5, 1.2), Vector3(-0.3, -30, -0.4), 8],
	"shaft-up": [Vector3(0.5, -58, 0.5), Vector3(0, -20, 0), 8],
}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var awake := args.size() < 2 or args[1] == "awake"
	root.size = Vector2i(320, 220)
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	var sky := FarmSky.new()
	var started := Time.get_ticks_msec()
	root.add_child(world)
	root.add_child(sky)
	var camera := Camera3D.new()
	camera.fov = 90.0
	camera.near = 0.05
	root.add_child(camera)
	camera.make_current()
	await world.built
	root.size = Vector2i(1440, 1000)
	print("built in %d ms" % (Time.get_ticks_msec() - started))
	for area in World.AREAS:
		world.set_awake(area, 1.0 if awake else 0.0)
		print("%s: %d triangles of scenery" % [area, world.triangles(area)])
	RenderingServer.global_shader_parameter_set(&"wake_awake", 31 if awake else 1)
	for gate in world.gates:
		gate.open(0.0)
	if awake:
		var breath := Breath.new()
		root.add_child(breath)
		breath.set_reach(-67.5)
		breath.is_awake = true
		breath.strength = 1.0
		for step in world.light_steps:
			step.slide_out(0.0)
	for id in ["BED1", "BED2", "BED3", "BED4", "BED5", "BED6"]:
		(world.item(id) as Slider3D).slide_out(0.0)
	var stamp := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-").left(13)
	for view: String in VIEWS:
		if args.size() > 2 and not view.contains(args[2]):
			continue
		var v: Array = VIEWS[view]
		camera.look_at_from_position(v[0], v[1])
		sky.set_stage(v[2] if awake else 0, 0.0)
		for i in 4:
			await process_frame
		sky.settle()
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s-world-%s-%s.png" % [args[0], stamp, view, "awake" if awake else "asleep"]
		root.get_texture().get_image().save_png(path)
		var info := func(what: Viewport.RenderInfo) -> int: return root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, what)
		var shade := root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		print("%-16s %4d draw calls %7d triangles, shadows %d calls %d triangles" % [view, info.call(Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), info.call(Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), shade, root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	quit()
