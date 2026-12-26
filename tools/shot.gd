extends SceneTree
## Takes a picture of a scene without a headset.
## xvfb-run -a godot --xr-mode off -s tools/shot.gd -- <scene> <out.png> [camera x,y,z] [look at x,y,z]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 1000)
	root.add_child((load(args[0]) as PackedScene).instantiate())
	await process_frame
	if args.size() > 3:
		var cam := Camera3D.new()
		root.add_child(cam)
		cam.look_at_from_position(_vec(args[2]), _vec(args[3]))
		cam.near = 0.02
		cam.make_current()
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	print("saved ", args[1], " ", error_string(root.get_texture().get_image().save_png(args[1])))
	quit()


func _vec(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2])
