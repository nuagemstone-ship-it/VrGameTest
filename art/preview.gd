extends SceneTree
## Contact sheet of models with the game's toon and outline look. One row per model, one column per angle.
## xvfb-run -a godot --xr-mode off -s art/preview.gd -- <out.png> <model,model,...> [yaw/pitch,yaw/pitch,...] [options]
## Needs Vulkan (apt install mesa-vulkan-drivers); without it Godot falls back to OpenGL and the colours are wrong.
## Options:  tile=400  cols=1 (models per row)  dark (cave light)  col (show collision)  zoom=1.0  eye=x,y,z look=x,y,z (metres)  fov=40

var _opt := {"tile": "400", "cols": "1", "zoom": "1.0", "fov": "35"}
var _view := SubViewport.new()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args.slice(2):
		if a.contains("="):
			_opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
		elif not a.contains("/"):
			_opt[a] = ""
	var angles := PackedStringArray(["35/20", "125/10", "215/35", "0/0"])
	if args.size() > 2 and args[2].contains("/"):
		angles = args[2].split(",")
	if _opt.has("eye"):
		angles = PackedStringArray(["0/0"])
	var names := args[1].split(",")
	var tile := int(_opt.tile)
	# Own viewport: the window can refuse a size, which would stretch the picture.
	_view.size = Vector2i(tile, tile)
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_light()
	var cam := Camera3D.new()
	_view.add_child(cam)
	cam.fov = float(_opt.fov)
	cam.make_current()
	var cols := int(_opt.cols)
	var rows := ceili(names.size() / float(cols))
	var sheet := Image.create(tile * angles.size() * cols, tile * rows, false, Image.FORMAT_RGB8)
	for n in names.size():
		if not ResourceLoader.exists("res://assets/models/%s.glb" % names[n]):
			print("res:// no model ", names[n])
			continue
		var model := (load("res://assets/models/%s.glb" % names[n]) as PackedScene).instantiate() as Node3D
		_view.add_child(model)
		var box := _dress(model)
		var r := box.size.length() * 0.5
		for a in angles.size():
			var yaw := deg_to_rad(float(angles[a].get_slice("/", 0)))
			var pitch := deg_to_rad(float(angles[a].get_slice("/", 1)))
			var away := r / sin(deg_to_rad(cam.fov * 0.5)) * 0.92 / float(_opt.zoom)
			var dir := Vector3(0, 0, -1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
			cam.near = maxf(0.01, r * 0.01)
			cam.far = 400.0
			if _opt.has("eye"):
				cam.look_at_from_position(_vec(_opt.eye), _vec(_opt.look))
			else:
				cam.look_at_from_position(box.get_center() + dir * away, box.get_center(), Vector3.UP if absf(pitch) < 1.5 else Vector3.FORWARD)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := _view.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(0, 0, tile, tile), Vector2i(tile * (a + angles.size() * (n % cols)), tile * (n / cols)))
		_view.remove_child(model)
		model.queue_free()
	print("saved ", args[0], " ", error_string(sheet.save_png(args[0])))
	quit()


func _vec(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _place(n: Node3D, top: Node3D) -> Transform3D:
	return n.transform if n == top or n.get_parent() == top else _place(n.get_parent() as Node3D, top) * n.transform


func _light() -> void:
	var dark := _opt.has("dark")
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b1838") if dark else Color("8fd3e8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8f8ad8") if dark else Color("a9b4e6")
	env.ambient_light_energy = 0.75 if dark else 0.55
	world.environment = env
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 150, 0)
	sun.light_energy = 0.7 if dark else 1.1
	sun.light_color = Color("cfe4ff") if dark else Color("fff1d6")
	sun.shadow_enabled = not dark
	sun.directional_shadow_max_distance = 80.0
	_view.add_child(sun)


static func toon_material(thickness: float) -> ShaderMaterial:
	# The game's own shaders, plus the glow mask in vertex colour alpha if they do not read it yet.
	var toon := ShaderMaterial.new()
	var code: String = (load("res://shaders/toon.gdshader") as Shader).code
	if not code.contains("COLOR.a"):
		code = code.replace("ALBEDO = c;", "ALBEDO = c * COLOR.a;\n\tEMISSION = c * (1.0 - COLOR.a) * 1.15;")
	toon.shader = Shader.new()
	toon.shader.code = code
	var line := ShaderMaterial.new()
	line.shader = load("res://shaders/outline.gdshader")
	line.set_shader_parameter("thickness", thickness)
	toon.next_pass = line
	return toon


func _dress(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var b := _place(m, model) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var line := clampf(box.size.length() * 0.0035, 0.0012, 0.03)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.material_override = toon_material(line)
		m.visible = not _opt.has("col")
	if _opt.has("col"):
		for c: CollisionShape3D in model.find_children("*", "CollisionShape3D", true, false):
			var show := MeshInstance3D.new()
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			for p in (c.shape as ConcavePolygonShape3D).get_faces():
				st.add_vertex(p)
			st.generate_normals()
			show.mesh = st.commit()
			show.material_override = StandardMaterial3D.new()
			c.add_child(show)
	return box
