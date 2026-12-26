extends SceneTree
## The farm changes as the plan's section 5 says.
## godot --headless --xr-mode off -s tests/world_sky_test.gd

var _failed := false


func _init() -> void:
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	var sky := FarmSky.new()
	var camera := Camera3D.new()
	root.add_child(world)
	root.add_child(sky)
	root.add_child(camera)
	await world.built
	camera.global_position = Vector3(0, 1, 12)
	sky.settle()
	_check("trees are solid from the start", _solid(world.trees[0]) > 0.5 and _misfit(world.trees[0]) < 0.1)
	_check("starts pale", _top(sky) == Color("#a9b9c4") and is_equal_approx(sky.sun.light_energy, 0.6 * sky.sun_strength))
	_check("the sun stands 50 degrees high over +X +Z", absf(rad_to_deg(asin(sky.sun.global_basis.z.y)) - 50.0) < 0.1 and sky.sun.global_basis.z.x > 0.0 and sky.sun.global_basis.z.z > 0.0)
	_check("dry grass and still sails", _green(world) == 0.0 and world.sails.speed == 0.0)
	sky.set_stage(FarmSky.WAVE_1, 0.0)
	_check("wave 1: blue, green for 9 m", _top(sky) == Color("#7fc4e8") and _green(world) == 9.0)
	sky.set_stage(FarmSky.BED_1, 0.2)
	for i in 40:
		await physics_frame
	var before := world.sails.basis
	for i in 72:
		await physics_frame
	_check("bed 1: the sails do 6 turns a minute", absf(rad_to_deg(before.get_rotation_quaternion().angle_to(world.sails.basis.get_rotation_quaternion())) - 36.0) < 1.5)
	sky.set_stage(FarmSky.BED_4, 0.2)
	await create_timer(0.4).timeout
	var tree := world.trees[0]
	var drawn := (tree.get_node("Visual") as MeshInstance3D)
	_check("bed 4: trees are 15 percent bigger, and so is their solid shape", absf(drawn.scale.x / 1.2 - 1.15) < 0.001 and _misfit(tree) < 0.1)
	sky.set_stage(FarmSky.FINALE, 1.0)
	await create_timer(0.5).timeout
	var closed: float = sky._dome_paint.get_shader_parameter(&"closed")
	_check("finale: the dusk closes over the sky", closed > 0.2 and closed < 0.8)
	await create_timer(0.8).timeout
	_check("and stays", _top(sky) == Color("#2a2f7a") and sky._stars.visible and sky._dome_paint.get_shader_parameter(&"closed") == 1.0)
	sky.set_stage(FarmSky.START, 0.0)
	_check("a loaded save sizes the solid trees at once: small", _misfit(tree) < 0.1)
	sky.set_stage(FarmSky.FINALE, 0.0)
	_check("and big", absf(drawn.scale.x / 1.2 - 1.15) < 0.001 and _misfit(tree) < 0.1)
	sky.set_night(true, 0.0)
	_check("night", _top(sky) == FarmSky.NIGHT.top)
	sky.set_night(false, 0.0)
	_check("and back", _top(sky) == Color("#2a2f7a"))
	camera.global_position = Vector3(0, -30, 0)
	await process_frame
	await process_frame
	sky.settle()
	_check("no sun and no clouds deep in the cave", not sky.sun.visible and not sky._clouds.visible)
	quit(1 if _failed else 0)


## Height of the solid shape of a tree.
func _solid(tree: Node3D) -> float:
	var top := 0.0
	for p in ((tree.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces():
		top = maxf(top, p.y)
	return top


## Metres between the top you see and the top you touch.
func _misfit(tree: Node3D) -> float:
	var drawn := tree.get_node("Visual") as MeshInstance3D
	return absf((drawn.transform * drawn.mesh.get_aabb()).end.y - _solid(tree))


func _top(sky: FarmSky) -> Color:
	return sky._dome_paint.get_shader_parameter(&"top")


func _green(world: World) -> float:
	return world.paints(&"farm")[0].get_shader_parameter(&"green_radius")


func _check(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed = _failed or not ok
