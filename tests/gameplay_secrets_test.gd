extends SceneTree
## The knife in the first mushroom, light moths, note runs, beds of your own and the quiet hint, with a
## scripted player in the real world. Everything is saved and shown once. GAME_PLAN 6, 7, 8.5 and 10.
## godot --headless --xr-mode off --fixed-fps 72 -s tests/gameplay_secrets_test.gd

const Rig := preload("res://tests/player_rig.gd")
const FILE := "user://secrets_test.json"
const AWAY := Vector3(12.0, 3.0, 5.0)

var rig: Rig
var world: World
var story: Story
var knife: Knife
var player: Player


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var music := root.get_node_or_null(^"Music")
	if music != null:
		music.free()
	DirAccess.remove_absolute(FILE)
	world = load("res://scenes/world/world.tscn").instantiate()
	# The rig brings its own player and puts it where the test wants.
	world.place_player = false
	root.add_child(world)
	root.add_child(FarmSky.new())
	knife = load("res://scenes/gameplay/knife.tscn").instantiate()
	root.add_child(knife)
	root.add_child(Harvest.new())
	story = load("res://scenes/gameplay/story.tscn").instantiate()
	story.save_path = FILE
	root.add_child(story)
	while not story.is_ready:
		await process_frame
	rig = Rig.new()
	root.add_child(rig)
	rig.start(world.item(&"START").global_position, 72.0)
	player = rig.player
	player.set_physics_process(true)
	await _frames(20)
	await _knife()
	await _hint()
	await _moths()
	await _runs()
	await _hollows()
	DirAccess.remove_absolute(FILE)
	quit(1 if rig.failed else 0)


func _frames(count: int) -> void:
	for i in count:
		rig.apply()
		await physics_frame
		await process_frame


## Moves the player so that the left hand is at a place.
func _reach(at: Vector3) -> void:
	rig.left = Vector3(-0.1, -0.25, -0.4)
	rig.right = Vector3(0.3, -0.5, 0.1)
	player.velocity = Vector3.ZERO
	player.teleport(Transform3D(Basis.IDENTITY, at - rig.left - Vector3.UP * player.feel.body_height))


func _load_again() -> void:
	story.save()
	story.restore(Save.read(FILE))


func _knife() -> void:
	print("- the knife in the mushroom")
	var cap := world.item(&"C1") as Plant
	var handle := knife.global_transform * Knife.HANDLE
	rig.check("a new game: it stands in the first mushroom", knife.is_standing() and handle.distance_to(cap.global_position) < 1.2, "handle %.2f m over the ground" % (handle.y - cap.global_position.y))
	rig.check("the handle is towards the start", handle.distance_to(rig.eyes()) < (knife.global_transform * Vector3(0, 0, -0.22)).distance_to(rig.eyes()), "%.2f m away" % handle.distance_to(rig.eyes()))
	rig.check("the blade goes into the cap", rig.crosses(handle, knife.global_transform * Vector3(0, 0, -0.222)))
	player.right_hand.grip = 1.0
	await _frames(3)
	player.right_hand.grip = 0.0
	await _frames(3)
	rig.check("a grip on the chest finds nothing yet", knife.hand == null)
	_load_again()
	rig.check("still there after loading", knife.is_standing())
	_reach(knife.global_transform * Knife.HANDLE + Vector3(0, 0.06, 0.08))
	await _frames(1)
	player.left_hand.grip = 1.0
	await _frames(3)
	rig.check("a hand pulls it out", not knife.is_standing() and knife.hand == player.left_hand)
	var time := 0
	while PieceManager.of(root).pieces.is_empty() and time < 60:
		OS.delay_msec(2)
		await _frames(1)
		time += 1
	rig.check("and the front of the cap comes off", not PieceManager.of(root).pieces.is_empty() and cap.stump != cap.kind.data)
	player.left_hand.grip = 0.0
	await _frames(40)
	rig.check("let go, it is on the chest", knife.hand == null and knife.global_position.distance_to(player.holster_place(&"chest").origin) < 0.05)
	_load_again()
	await _frames(3)
	rig.check("and there after loading", not knife.is_standing() and knife.global_position.distance_to(player.head.global_position) < 0.8)


func _hint() -> void:
	print("- the hint")
	player.teleport(Transform3D(Basis.IDENTITY, world.item(&"START").global_position))
	await _frames(20)
	var bed := story.beds[0]
	var most := 0.0
	var first := -1.0
	for i in 72 * 66:
		await _frames(1)
		var thick: float = bed._rim.get_shader_parameter(&"thickness")
		if thick > 0.0095 and first < 0.0:
			first = i / 72.0
		most = maxf(most, thick)
	rig.check("after a quiet minute the seed bed stirs once", first > 55.0 and first < 62.0 and most > 0.02, "after %.0f s" % first)


func _moths() -> void:
	print("- moths")
	var moths := story._moths
	var free := 0
	for i in Moths.PLACES.size():
		free += int(not rig.inside(Moths.PLACES[i], 0.1))
	rig.check("all seven are in the open", free == 7, "%d" % free)
	rig.check("the hidden one is not seen", not moths._moths[Moths.HIDDEN].body.visible)
	_reach(Moths.PLACES[Moths.HIDDEN])
	await _frames(2)
	rig.check("nor touched in the dark", moths.count() == 0)
	knife.light_up(Color.WHITE)
	_reach(Moths.PLACES[Moths.HIDDEN])
	await _frames(2)
	rig.check("a lit blade shows it", moths.count() == 1)
	for i in Moths.PLACES.size():
		if i != Moths.HIDDEN:
			_reach(Moths.PLACES[i])
			await _frames(2)
			if i == 0:
				_load_again()
				rig.check("two are home after loading", moths.count() == 2 and not moths._moths[0].body.visible)
	rig.check("a touch wakes each", moths.count() == 7)
	player.teleport(Transform3D(Basis.IDENTITY, AWAY))
	var seconds := 0.0
	while moths._moths.any(func(m: Moths.Moth) -> bool: return m.flying >= 0.0) and seconds < 40.0:
		await _frames(1)
		seconds += 1.0 / 72.0
	rig.check("they all fly home to the tree", seconds < 30.0, "the last after %.0f s" % seconds)
	var lit := moths._buds.filter(func(b: MeshInstance3D) -> bool: return b.material_override == moths._bud_paint).size()
	rig.check("seven buds are lit", lit == 7)
	var sky: FarmSky = root.find_children("*", "FarmSky", true, false)[0]
	var tree := world.item(Moths.TREE)
	rig.check("the tree is solid from the start", not ((tree.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces().is_empty())
	# Changing the farm gives the trees their shape again.
	sky.set_stage(FarmSky.BED_1, 0.1)
	await _frames(20)
	for on: bool in [true, false]:
		# The trunk leans, so look for it.
		var hit := {}
		for step in 21:
			var trunk := tree.global_position + Vector3((step - 10) * 0.1, 1.2, -1.0)
			hit = root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(trunk + Vector3(0, 0, 3.0), trunk, 1))
			if not hit.is_empty() and hit.collider == tree and hit.normal.z > 0.8:
				break
		_reach(hit.position + Vector3(0, 0, 0.25))
		await _frames(1)
		for step in 12:
			rig.left.z -= 0.03
			await _frames(1)
		rig.check("a hand on the trunk brings the %s" % ("night" if on else "day"), sky.is_night == on and moths.is_night == on)
		if on:
			_load_again()
			rig.check("and it stays after loading", sky.is_night)
		await _frames(int(72 * 4.2))


func _runs() -> void:
	print("- note runs")
	var runs := story._runs
	rig.check("none are there in a sleeping cave", runs._dots.all(func(d: MeshInstance3D) -> bool: return not d.visible))
	runs.set_open([true, true, true, true])
	for i in 3:
		_reach(NoteRuns.RUNS[0][i])
		await _frames(2)
	rig.check("three notes in a row", runs._at[0] == 3)
	player.teleport(Transform3D(Basis.IDENTITY, AWAY))
	await _frames(int(72 * 5.2))
	rig.check("too slow, and the first one hums again", runs._at[0] == 0 and runs._dots[0].position == NoteRuns.RUNS[0][0])
	for i in 8:
		_reach(NoteRuns.RUNS[0][i])
		await _frames(2)
	rig.check("all eight finish it", runs.state()[0] and not runs._dots[0].visible and runs._chimes[0].visible)
	_load_again()
	rig.check("the chime hangs there after loading", runs.state() == [true, false, false, false] and runs._chimes[0].visible and runs._ribbons[0] != null)


func _hollows() -> void:
	print("- beds of your own")
	var hollow := story._hollows[0]
	var place := world.item(&"HO1") as Slider3D
	var melon := PlantKinds.named(&"crop_melon")
	rig.check("not before the finale", not place.is_out and hollow.accepts(melon) == 0)
	var full := []
	for i in 7:
		full.append([4] if i == 0 else [10, 10, 10])
	story.restore({"beds": full, "waves": 4, "knots": [10, 10, 10], "crown": true, "knife": true})
	rig.check("after it, any plant will do", place.is_out and hollow.accepts(melon) == 10 and hollow.accepts(PlantKinds.named(&"mushroom_cap")) == 10)
	hollow.pour(melon)
	rig.check("then only more of the same", hollow.accepts(melon) == 9 and hollow.accepts(PlantKinds.named(&"mushroom_cap")) == 0)
	for i in 9:
		hollow.pour(melon)
	await _frames(int(72 * 2.6))
	rig.check("it grows", hollow.plant != null and not hollow.plant.is_growing())
	_load_again()
	rig.check("and is there after loading", hollow.plant != null and hollow.kind.id == &"crop_melon")
	await _frames(3)
	hollow.plant.cut(Plane(Vector3.UP, hollow.plant.global_position + Vector3.UP * 0.5 * hollow.plant.scale.y), Vector3(3, 0, 0), 9001)
	await _wait_for_cut()
	rig.check("a high cut leaves it", hollow.plant != null)
	while hollow.plant.is_growing():
		await _frames(1)
	hollow.plant.cut(Plane(Vector3.UP, hollow.plant.global_position), Vector3(3, 0, 0), 9002)
	await _wait_for_cut()
	rig.check("a cut at the soil clears it", hollow.plant == null and hollow.accepts(PlantKinds.named(&"crop_vine")) == 10)


func _wait_for_cut() -> void:
	while not PieceManager.of(root)._jobs.is_empty():
		OS.delay_msec(1)
		await _frames(1)
	await _frames(3)
