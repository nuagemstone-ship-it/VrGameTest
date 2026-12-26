extends SceneTree
## The world stands as planned and can be touched. Uses the real player.
## godot --headless --xr-mode off -s tests/world_build_test.gd

const Rig := preload("res://tests/player_rig.gd")

var rig: Rig
var world: World
var camera := Camera3D.new()


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	root.add_child(camera)
	world = load("res://scenes/world/world.tscn").instantiate()
	world.place_player = false
	var started := Time.get_ticks_msec()
	var longest := 0
	root.add_child(world)
	while not world.is_built:
		var at := Time.get_ticks_usec()
		await process_frame
		longest = maxi(longest, Time.get_ticks_usec() - at)
	print("built in %d ms, longest frame %.0f ms (this machine)" % [Time.get_ticks_msec() - started, longest / 1000.0])
	await _settle()
	_items()
	_ledges()
	_areas()
	await _near_and_far()
	await _gates()
	await _light_steps()
	await _beds()
	await _real_player()
	quit(1 if rig.failed else 0)


func _settle() -> void:
	for i in 3:
		await physics_frame


func _items() -> void:
	var missing := []
	var off := []
	var not_solid := []
	for area in World.AREAS:
		for row in Layout.items(area):
			var node := world.item(row.id)
			if node == null:
				missing.append(row.id)
				continue
			var at := (node as Slider3D).out_place.origin if node is Slider3D else node.global_position
			if row.model == "crop_spiral":
				at.y += 4.6
			if at.distance_to(row.at) > 0.001:
				off.append(row.id)
			if node is CollisionObject3D and not node.collision_layer & 1 and not (node is Slider3D and not node.is_out):
				not_solid.append(row.id)
	rig.check("every row of the tables stands in the world", missing.is_empty(), str(missing))
	rig.check("at its place", off.is_empty(), str(off))
	rig.check("on layer 1", not_solid.is_empty(), str(not_solid))
	rig.check("unknown ids give nothing", world.item(&"nothing") == null)


## What you stand on is where the table says, in the solid shape too.
func _ledges() -> void:
	var wrong := []
	for area in World.AREAS:
		for row in Layout.items(area):
			if row.model.begins_with("cave_ledge"):
				var out := world.item(row.id).global_transform * (Vector3(0.45, 0, -0.45) * row.scale.x)
				var hit := _ray(out + Vector3.UP * 0.5, out + Vector3.DOWN)
				if hit.is_empty() or absf(hit.position.y - row.at.y) > 0.08:
					wrong.append([row.id, hit.get("position", Vector3.ZERO).y - row.at.y])
	rig.check("every ledge has its top where the plan says", wrong.is_empty(), str(wrong))


func _areas() -> void:
	var got: Array[StringName] = []
	for y: float in [0.6, -0.3, -10, -20.5, -40.9, -41.1, -61, -63, -82]:
		got.append(World.area_of(y))
	rig.check("areas by height", got == ([&"farm", &"farm", &"layer1", &"layer2", &"layer2", &"layer3", &"layer3", &"root", &"root"] as Array[StringName]))


func _look_from(at: Vector3) -> void:
	camera.global_position = at
	camera.make_current()
	for i in 3:
		await process_frame
	world._show_near(at)


func _shown(what: String) -> String:
	var out := ""
	for area in World.AREAS:
		out += "1" if (world.get_node(String(area).to_pascal_case() + "/" + what) as Node3D).visible else "0"
	return out


func _near_and_far() -> void:
	await _look_from(Vector3(0, 1.5, 0))
	rig.check("closed gates hide everything behind them", _shown("Scenery") == "10000", _shown("Scenery"))
	for gate in world.gates:
		gate.open(0.0)
	await _look_from(Vector3(0, -10, 0))
	rig.check("open gates show all scenery", _shown("Scenery") == "11111", _shown("Scenery"))
	rig.check("plants only here and next door", _shown("Things") == "11100", _shown("Things"))
	await _look_from(Vector3(0, -50, 0))
	rig.check("the same further down", _shown("Things") == "00111", _shown("Things"))
	await _look_from(Vector3(0, 0.6, 14))
	rig.check("the hole hides the cave from far across the grass", _shown("Scenery") == "10000", _shown("Scenery"))
	var lit := 0
	await _look_from(Vector3(0, -30, 0))
	for light: Light3D in world.find_children("*", "OmniLight3D", true, false):
		lit += int(light.visible)
	rig.check("at most four small lights", lit == 4, str(lit))
	for gate in world.gates:
		gate.close()
	await _settle()


func _gates() -> void:
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	(ball.shape as SphereShape3D).radius = 0.15
	ball.collision_mask = 1
	ball.motion = Vector3.DOWN * 2.0
	for gate in world.gates:
		var y := gate.petals[0].global_position.y
		var holes := 0
		for i in 60:
			var out := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (gate.reach() - 0.35) * sqrt((i + 0.5) / 60.0)
			# As wide as a head: the seams themselves may be a few centimetres open.
			ball.transform.origin = out + Vector3.UP * (y + 1.0)
			if root.world_3d.direct_space_state.cast_motion(ball)[0] == 1.0:
				holes += 1
		rig.check("gate %d is closed without gaps" % gate.number, holes == 0, "%d of 60 places open" % holes)
		gate.open(2.4)
	await create_timer(1.2).timeout
	var half := world.gates[1].petals[0].global_basis.get_euler().x
	await create_timer(1.4).timeout
	await _settle()
	rig.check("they swing for 2.4 s", absf(half) > 0.3 and absf(half) < 1.2 and not world.gates[1].petals[0].is_moving(), "%.0f degrees halfway" % rad_to_deg(half))
	for gate in world.gates:
		var y := gate.petals[0].global_position.y
		rig.check("gate %d leaves the middle free" % gate.number, _ray(Vector3(1.5, y + 1, 1), Vector3(1.5, y - 1, 1)).is_empty())
		var tip: Vector3 = gate.petals[0].global_transform * Vector3(0, 0, -gate.reach())
		var want := 1.75 if gate.number == 0 else -5.48
		rig.check("gate %d tip hangs right" % gate.number, absf(tip.y - y - want) < 0.05, "%.2f m" % (tip.y - y))


func _light_steps() -> void:
	var step: Slider3D = world.item(&"X1")
	var hidden := step.global_position
	rig.check("light steps wait 1.2 m back in the wall", absf(hidden.distance_to(step.out_place.origin) - 1.2) < 0.001 and Vector2(hidden.x, hidden.z).length() > Vector2(step.out_place.origin.x, step.out_place.origin.z).length())
	step.slide_out()
	await create_timer(0.9).timeout
	rig.check("and are out after 0.8 s", step.global_position.is_equal_approx(step.out_place.origin) and step.is_out)
	step.slide_in()
	await create_timer(3.1).timeout
	rig.check("back in after 3 s", step.global_position.is_equal_approx(hidden))


func _beds() -> void:
	var bed: Slider3D = world.item(&"BED1")
	rig.check("bed 1 is not there at the start, the seed bed is", bed.collision_layer == 0 and not bed.visible and world.item(&"BED0").visible)
	bed.slide_out(0.2)
	await create_timer(0.3).timeout
	rig.check("bed 1 rises", bed.collision_layer == 1 and bed.visible and bed.global_position.is_equal_approx(bed.out_place.origin))


func _real_player() -> void:
	# Falls onto the heart ledge.
	var ledge := Vector3(-2.9, -18.2, 4.5)
	rig.start(ledge + Vector3.UP * 1.5)
	rig.run(1.5)
	rig.check("stands on M7", absf(rig.player.global_position.y - ledge.y) < 0.1, "%.3f m off" % (rig.player.global_position.y - ledge.y))
	rig.finish()
	# Falls onto the grass at the start.
	var start := world.item(&"START").global_position
	rig.start(start + Vector3.UP)
	rig.run(1.5)
	rig.check("stands on the grass at START", absf(rig.player.global_position.y - start.y) < 0.15, "%.3f m off" % (rig.player.global_position.y - start.y))
	rig.finish()
	# Holds a light step while it slides out.
	var step: Slider3D = world.item(&"X4")
	step.slide_out(0.0)
	await _settle()
	var top := _ray(step.global_position + Vector3.UP * 1.5, step.global_position)
	rig.left = Vector3(-0.1, 0.1, -0.2)
	rig.right = Vector3(0.3, -0.3, -0.1)
	rig.start(top.position + Vector3(0.1, -0.65 - 0.1 + 0.03, 0.2), 72.0)
	rig.player.left_hand.grip = 1.0
	rig.run(0.2)
	var held := rig.player.left_hand.state == PlayerHand.GRIPPING
	rig.check("grips a light step", held)
	if held:
		var spot := rig.player.left_hand.spot - step.global_position
		step.slide_in(1.0)
		var slip := 0.0
		for i in 60:
			await physics_frame
			rig.tick()
			slip = maxf(slip, rig.player.left_hand.spot.distance_to(step.global_position + spot))
		rig.check("and is carried by it without slipping", slip < 0.03, "%.4f m" % slip)
	rig.finish()
	# Holds a petal while its gate opens.
	var gate := world.gates[2]
	gate.close()
	await _settle()
	var petal := gate.petals[1]
	var edge := petal.global_transform * Vector3(0, 0, -3.0)
	rig.left = Vector3(-0.15, -0.66, -0.2)
	rig.start(Vector3(edge.x + 0.1, petal.global_position.y + 0.05, edge.z), 72.0)
	rig.player.left_hand.grip = 1.0
	rig.run(0.3)
	rig.check("grips a closed petal", rig.player.left_hand.state == PlayerHand.GRIPPING)
	var local := petal.global_transform.affine_inverse() * rig.player.left_hand.spot
	gate.open(2.4)
	var off := 0.0
	for i in 190:
		await physics_frame
		rig.tick()
		if rig.player.left_hand.state == PlayerHand.GRIPPING:
			off = maxf(off, rig.player.left_hand.spot.distance_to(petal.global_transform * local))
	rig.check("still holds it when it hangs", rig.player.left_hand.state == PlayerHand.GRIPPING and off < 0.06, "%.3f m" % off)
	rig.finish()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
