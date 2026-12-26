extends SceneTree
## Renders art/icon.png: our hand with the knife in front of a glowing mushroom.
## xvfb-run -a godot --xr-mode off -s art/icon.gd

const Preview := preload("res://art/preview.gd")
const SIZE := 512


func _init() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE) * 2
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2a1a6e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b3a4ff")
	env.ambient_light_energy = 0.6
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 38, 0)
	sun.light_color = Color("fff0d0")
	sun.light_energy = 1.2
	view.add_child(sun)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.0
	cam.position = Vector3(0, 0, 4)
	cam.make_current()

	# flat burst of light behind everything
	_disc(view, 0.47, Color("5a34c9"), -2.0, 40, 0.0)
	_disc(view, 0.41, Color("ff4f9a"), -1.95, 24, 0.16)
	_disc(view, 0.30, Color("ffd23f"), -1.9, 40, 0.0)

	var cap := _model(view, "mushroom_cap", 0.0075)
	cap.scale = Vector3.ONE * 1.12
	cap.position = Vector3(0.02, -0.40, -0.9)
	cap.rotation_degrees = Vector3(-14, 25, 4)

	# hand and knife share one holder, so the grip stays right when the pose is turned
	var fist := Node3D.new()
	view.add_child(fist)
	var hand := _model(fist, "hand_right", 0.0028)
	for m: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
		(m.material_override as ShaderMaterial).set_shader_parameter("albedo", Color("ff8c33"))
	var bones: Skeleton3D = hand.find_children("*", "Skeleton3D", true, false)[0]
	for b in bones.get_bone_count():
		var n := bones.get_bone_name(b)
		var bend := 0.0
		if n.begins_with("Finger"):
			bend = -72.0 if n.ends_with("1") else -88.0
		if n.begins_with("Thumb"):
			bend = -28.0
		if bend != 0.0:
			var rest := bones.get_bone_global_rest(b).basis
			var axis := (rest.inverse() * Vector3.RIGHT).normalized()
			bones.set_bone_pose_rotation(b, bones.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(axis, deg_to_rad(bend)))
	var knife := _model(fist, "knife", 0.0028)
	knife.position = Vector3(0.0, -0.033, -0.035)
	knife.rotation_degrees = Vector3(0, 90, 0)
	fist.scale = Vector3.ONE * 2.6
	fist.position = Vector3(0.05, -0.17, 0.6)
	fist.rotation_degrees = Vector3(62, -8, 18)

	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	print("icon ", error_string(img.save_png("res://art/icon.png")))
	quit()


func _model(parent: Node, file: String, line: float) -> Node3D:
	var m := (load("res://assets/models/%s.glb" % file) as PackedScene).instantiate() as Node3D
	parent.add_child(m)
	for part: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		part.material_override = Preview.toon_material(line)
	return m


func _disc(parent: Node, r: float, colour: Color, z: float, points: int, star: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points:
		for k in [[0.0, 0], [1.0, i + 1], [1.0, i]]:
			var a: float = TAU * k[1] / points
			var q: float = r * k[0] * (1.0 if int(k[1]) % 2 == 0 else 1.0 - star)
			st.add_vertex(Vector3(sin(a) * q, cos(a) * q, z))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = colour
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	parent.add_child(node)
