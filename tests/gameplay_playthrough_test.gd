extends SceneTree
## The whole game, from the first frame to the crown over the farm, with the real scene, player, knife, seeds,
## music and save file. Only head and hands are scripted, and the ways between places are skipped by
## teleporting. Seven times the game is quit and started again. Places come from World.item(), so the cave
## may change its shape.
## godot --headless --xr-mode off --fixed-fps 72 -s tests/gameplay_playthrough_test.gd

const Rig := preload("res://tests/player_rig.gd")
const Cuts := preload("res://tests/gameplay_cuts.gd")
const FILE := "user://playthrough_test.json"
const TICK := 1.0 / 72.0
const SWING_SPEED := 4.0
## Hand and eyes in front of the point where the edge goes in.
const HAND_BEFORE := 0.2
const EYES_BEFORE := 0.65
const EYES_ABOVE := 0.15
const AT_REST := [Vector3(-0.2, -0.3, -0.35), Vector3(0.2, -0.3, -0.35)]

## For its checks and questions about space.
var rig: Rig
var main: Node3D
var world: World
var story: Story
var harvest: Harvest
var knife: Knife
var player: Player
## From the eyes, turned with the room.
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Hangs in the air where it was put. Off: falls, stands and rides like everybody.
var hovers := true
var time := 0.0
var cuts := 0
## Controller to knife, once it is in the hand.
var _grip := Basis.IDENTITY
var _flip := false
## Every state a save had or could have had on the way, without the seeds round the wrist.
var _states: Dictionary[String, bool] = {}


func _init() -> void:
	_play.call_deferred()


func _play() -> void:
	var real := Time.get_ticks_msec()
	rig = Rig.new()
	root.add_child(rig)
	DirAccess.remove_absolute(FILE)
	await _start()
	rig.check("a new game", story.waves_done == 0 and knife.is_standing() and harvest.total() == 0)

	print("- the seed bed")
	await _pull_knife()
	await _gather(&"mushroom_cap", 2)
	await _pour_bed(0, 2)
	await _quit(true, "after two seeds")
	rig.check("two seeds are in the bed and the knife is on the chest", story.beds[0].get_seeds() == ([2] as Array[int]) and not knife.is_standing())
	await _take_knife()
	await _gather(&"mushroom_cap", 2)
	await _pour_bed(0)
	await _quit(false, "while the light runs to the flower")
	rig.check("the flower stands open after it", world.gates[0].is_open and story.beds[1].is_open)

	print("- layer 1")
	await _hold_heart(1)
	await _frames(72 * 2)
	await _quit(true, "while wave 1 gathers")
	rig.check("the heart waits again", story.waves_done == 0 and story.hearts[0].state == Heart.State.READY)
	await _hold_heart(1)
	await _wave(1)
	await _take_knife()
	await _fill_bed(1)
	await _fill_bed(2)
	await _gate(1)

	print("- layer 2")
	await _hold_heart(2)
	await _wave(2)
	await _fill_bed(3)
	await _gather(&"crop_spiral", 9)
	await _quit(false, "with seeds round the wrist")
	await _take_knife()
	await _fill_bed(4)
	await _gate(2)

	print("- layer 3")
	await _hold_heart(3)
	await _wave(3)
	await _fill_bed(5)
	await _fill_bed(6)
	await _gate(3)

	print("- the giant root")
	for number in 3:
		await _fill_knot(number)
	await _quit(false, "while the light runs in")
	await _ride(true)
	await _quit(true, "in the middle of the ride")
	await _ride(false)
	await _quit(true, "at the end")
	rig.check("everything is there: %s" % [story.state()], story.waves_done == 4 and story.beds.all(func(bed: Bed) -> bool: return bed.is_full())
			and story._finale.crown.state == Crown.State.UP and range(1, 5).all(story.wave.is_awake))
	_never_stuck()
	DirAccess.remove_absolute(FILE)
	print("%d cuts, %.0f minutes of play in %.0f s" % [cuts, time / 60.0, (Time.get_ticks_msec() - real) / 1000.0])
	quit(1 if rig.failed else 0)


# --- Starting and quitting ---

func _start() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	story = main.get_node(^"Story")
	story.save_path = FILE
	root.add_child(main)
	world = main.get_node(^"World")
	player = main.get_node(^"Player")
	harvest = main.get_node(^"Player/Harvest")
	knife = main.get_node(^"Knife")
	knife.cut_made.connect(func(_width: float) -> void: cuts += 1)
	hands.assign(AT_REST)
	hovers = false
	await _until("the game starts", 30.0, func() -> bool: return story.is_ready)
	await _frames(10)
	rig.check("the player stands at the start", player.global_position.distance_to(world.item(&"START").global_position) < 0.5 and player.ground() != null)


## Ends the game like the headset does. With `told` it hears of it first, else it is just gone.
func _quit(told: bool, when: String) -> void:
	var before := story.state()
	if told:
		main.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	main.free()
	for left: StringName in [PieceManager.GROUP, Sounds.GROUP]:
		if get_first_node_in_group(left) != null:
			get_first_node_in_group(left).free()
	var music := root.get_node(^"Music")
	var script: Script = music.get_script()
	music.free()
	AudioServer.remove_bus(AudioServer.get_bus_index("Music"))
	music = script.new()
	music.name = "Music"
	root.add_child(music)
	await process_frame
	await _start()
	var after := story.state()
	for key: String in ["beds", "waves", "knots", "knife"]:
		_same("quit %s: %s" % [when, key], before[key], after[key])
	if told:
		_same("quit %s: seeds carried" % when, before.carried, after.carried)


func _same(what: String, before: Variant, after: Variant) -> void:
	rig.check(what + " as before", JSON.stringify(before) == JSON.stringify(after), "%s, now %s" % [before, after])


# --- Head and hands ---

func _frames(count: int) -> void:
	for i in count:
		if hovers:
			# A speed of its own in every step, so there is no gravity.
			player.velocity = Vector3.UP * (0.0001 if i % 2 == 0 else -0.0001)
		for k in 2:
			_place_hand(player.hands[k], hands[k])
		await physics_frame
		await process_frame
		time += TICK
		if story.is_ready and Engine.get_process_frames() % 24 == 0:
			var now := story.state()
			now.erase("carried")
			_states[JSON.stringify(now)] = true


## Waits for something to happen. If it never does the player is stuck, and the test is over.
func _until(what: String, seconds: float, done: Callable) -> void:
	var from := time
	while not done.call():
		await _frames(1)
		if time - from > seconds:
			await _give_up(what, "not after %.0f s" % seconds)
	rig.check(what, true, "%.1f s" % (time - from))


func _give_up(what: String, why: String) -> void:
	rig.check(what, false, "%s. State %s" % [why, story.state()])
	quit(1)
	# Nothing after this runs.
	await create_timer(1e6).timeout


## The controller goes where the palm ends up at this place.
func _place_hand(hand: PlayerHand, from_eyes: Vector3) -> void:
	var feel := player.feel
	var head := player.head.position
	var chest := head + Vector3(0, -0.2, 0)
	var turn := hand.controller.basis * Basis(Vector3.RIGHT, deg_to_rad(feel.hand_tilt))
	hand.controller.position = chest + (head + from_eyes - chest) / feel.reach - turn * Vector3(0, -0.01, -feel.hand_forward)


## Eyes at a place, looking along the ground towards a point.
func _go(eyes: Vector3, look_at: Vector3) -> void:
	hovers = true
	hands.assign(AT_REST)
	for hand in player.hands:
		hand.controller.basis = Basis.IDENTITY
	var way := look_at - eyes
	way.y = 0.0
	var facing := Basis.looking_at(way) if way.length() > 0.01 else Basis.IDENTITY
	for k in 2:
		_place_hand(player.hands[k], hands[k])
	player.teleport(Transform3D(facing, eyes - Vector3.UP * player.feel.body_height))


func _reach(k: int, at: Vector3) -> void:
	hands[k] = player.head.get_parent_node_3d().global_basis.inverse() * (at - player.head.global_position)


## A place for the eyes near a point: free, with room for the chest, and nothing between them.
## Nearest to the middle of the cave first. Without one a player could hardly get there either.
func _spot_near(what: String, point: Vector3, away: float, up: float) -> Vector3:
	var inwards := Vector3(-point.x, 0.0, -point.z).normalized()
	if inwards == Vector3.ZERO:
		inwards = Vector3.BACK
	for higher: float in [0.0, 0.2, 0.4]:
		for i in 16:
			var side := inwards.rotated(Vector3.UP, TAU / 16.0 * (i + 1) / 2 * (1 if i % 2 == 0 else -1))
			var eyes := point + side * away + Vector3.UP * (up + higher)
			if _is_free(eyes) and not rig.crosses(eyes, point):
				return eyes
	await _give_up("there is room at %s" % what, "nowhere near %s" % point)
	return Vector3.INF


func _is_free(eyes: Vector3) -> bool:
	return not rig.inside(eyes, 0.2) and not rig.inside(eyes + Vector3.DOWN * 0.3, 0.2)


# --- The knife ---

func _pull_knife() -> void:
	var handle := knife.global_transform * Knife.HANDLE
	var eyes := await _spot_near("the knife", handle + Vector3.UP * 0.1, 0.45, 0.35)
	_go(eyes, handle)
	_reach(1, handle + Vector3.UP * 0.08)
	await _frames(4)
	player.right_hand.grip = 1.0
	await _until("a hand pulls the knife out of the mushroom", 1.0, func() -> bool: return knife.hand == player.right_hand)
	await _learn_grip()


func _take_knife() -> void:
	player.right_hand.grip = 0.0
	await _frames(20)
	_reach(1, knife.global_position)
	await _frames(20)
	player.right_hand.grip = 1.0
	await _until("a hand takes the knife from the chest", 1.0, func() -> bool: return knife.hand == player.right_hand)
	await _learn_grip()


func _learn_grip() -> void:
	hands[1] = Vector3(0.45, -0.1, -0.3)
	hovers = true
	await _frames(30)
	_grip = player.right_hand.controller.global_basis.inverse() * knife.global_basis


## Where the surface comes nearest when you look along `ahead`, of all points on a plane through a shape.
func _edge_in(data: SliceMesh, place: Transform3D, plane: Plane, ahead: Vector3) -> Vector3:
	var best := Vector3.INF
	var near := INF
	var points := place * data.positions
	for t in range(0, data.triangles.size(), 3):
		for k in 3:
			var a := points[data.triangles[t + k]]
			var b := points[data.triangles[t + (k + 1) % 3]]
			var over := plane.distance_to(a)
			var under := plane.distance_to(b)
			if over * under < 0.0:
				var at := a.lerp(b, over / (over - under))
				if at.dot(ahead) < near:
					near = at.dot(ahead)
					best = at
	return best


## One stroke through a shape along a plane, from wherever there is room for it. False if there is none.
func _slash(data: SliceMesh, place: Transform3D, plane: Plane) -> bool:
	var outwards := place.origin * Vector3(1, 0, 1)
	var first := (outwards if outwards.length() > 0.5 else Vector3.FORWARD).slide(plane.normal).normalized()
	if first == Vector3.ZERO:
		first = plane.normal.cross(Vector3.RIGHT).normalized()
	for half: float in [0.35, 0.22]:
		for i in 16:
			var ahead := first.rotated(plane.normal, TAU / 16.0 * (i + 1) / 2 * (1 if i % 2 == 0 else -1))
			var at := _edge_in(data, place, plane, ahead)
			if at == Vector3.INF:
				return false
			_flip = not _flip
			var way := plane.normal.cross(ahead) * (1.0 if _flip else -1.0)
			var from := at - ahead * HAND_BEFORE - way * half
			var to := from + way * half * 2.0
			var eyes := at - ahead * EYES_BEFORE + Vector3.UP * EYES_ABOVE
			if _is_free(eyes) and not rig.inside(from, 0.07) and not rig.inside(to, 0.07) and not rig.crosses(eyes, from) and not rig.crosses(from, to):
				await _swing(eyes, from, to, ahead)
				return true
	return false


func _swing(eyes: Vector3, from: Vector3, to: Vector3, ahead: Vector3) -> void:
	_go(eyes, eyes + ahead)
	var way := (to - from).normalized()
	var own := Basis(knife.edge_facing, Vector3.FORWARD, knife.edge_facing.cross(Vector3.FORWARD))
	player.right_hand.controller.global_basis = Basis(way, ahead, way.cross(ahead)) * own.inverse() * _grip.inverse()
	_reach(1, from)
	await _frames(3)
	var steps := ceili(from.distance_to(to) / SWING_SPEED / TICK)
	for i in steps:
		_reach(1, from.lerp(to, (i + 1.0) / steps))
		await _frames(1)
	await _frames(1)
	await Cuts.finish(self)


# --- Gathering ---

## Cuts plants of a kind until enough seeds circle the wrist.
func _gather(id: StringName, count: int) -> void:
	var from := time
	var want := count + harvest.counts.get(id, 0) as int
	var used := {}
	while harvest.counts.get(id, 0) < want:
		var plant := _next_plant(id, used)
		if plant != null:
			used[plant] = true
			await _harvest(plant)
		else:
			# Let them grow back.
			used.clear()
			await _frames(72)
		await _chop_up()
		await _frames(int(72 * 1.6))
		if time - from > 240.0:
			await _give_up("%d seeds of %s" % [count, id], "%d after 4 minutes" % harvest.counts.get(id, 0))
	rig.check("%d seeds of %s" % [count, id], true, "%.0f s, %d plants" % [time - from, used.size()])


func _next_plant(id: StringName, used: Dictionary) -> Plant:
	for plant: Plant in main.find_children("*", "Plant", true, false):
		if plant.kind.id == id and not plant.is_asleep and not plant.is_growing() and not used.has(plant):
			return plant
	return null


## Slices from the far end to the root.
func _harvest(plant: Plant) -> void:
	var slices := plant.kind.most_seeds + 1
	var root_y := plant.global_position.y
	for i in slices:
		var low := INF
		var high := -INF
		for p in plant.global_transform * plant.stump.positions:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		# The end away from the root goes first.
		var from := high if high - root_y > root_y - low else low
		var y := lerpf(from, root_y, 1.0 / (slices - i + 1))
		await _slash(plant.stump, plant.global_transform, Plane(Vector3.UP, y))


## Big pieces stay where they are until they are cut smaller.
func _chop_up() -> void:
	var pieces := PieceManager.of(root)
	for i in 30:
		var big: LoosePiece = null
		for piece in pieces.pieces:
			if piece.is_big() or piece.mover != null:
				big = piece
				break
		if big == null:
			return
		var box := big.data.aabb()
		var place := big.global_transform * Transform3D(Basis.IDENTITY, big.shift)
		var axis := Vector3.ZERO
		axis[box.get_longest_axis_index()] = 1.0
		if not await _slash(big.data, place, Plane((place.basis * axis).normalized(), place * box.get_center())):
			await _frames(20)


# --- Beds, gates, hearts ---

func _fill_bed(bed: int) -> void:
	await _until("bed %d is up" % bed, 20.0, func() -> bool: return story.beds[bed].is_open)
	var wants: Dictionary[StringName, int] = {}
	for id in story.beds[bed].wants:
		wants[id] = wants.get(id, 0) + story.beds[bed].seeds_needed
	for id in wants:
		await _until("%s is awake" % id, 40.0, func() -> bool: return _next_plant(id, {}) != null)
		if harvest.counts.get(id, 0) < wants[id]:
			await _gather(id, wants[id] - harvest.counts.get(id, 0))
	await _pour_bed(bed)


## Holds the free hand over the soil until the bed is full, or has this many seeds.
func _pour_bed(bed: int, count := 0) -> void:
	var soil := story.beds[bed]
	var over := soil.global_position + Vector3.UP * 0.8 * soil.global_basis.get_scale().y
	var eyes := await _spot_near("bed %d" % bed, over, 0.6, 0.4)
	_go(eyes, over)
	_reach(0, over)
	var sum := func() -> int: return soil.get_seeds().reduce(func(a: int, b: int) -> int: return a + b)
	await _until("bed %d drinks" % bed, 15.0, func() -> bool: return soil.is_full() or count > 0 and sum.call() >= count)


func _gate(number: int) -> void:
	var middle := story._gate_middle(number)
	_go(middle + Vector3.UP * 3.0, middle + Vector3.FORWARD)
	await _until("gate %d opens" % number, 40.0, func() -> bool: return world.gates[number].is_open)
	await _frames(72 * 3)


func _hold_heart(layer: int) -> void:
	var heart := story.hearts[layer - 1]
	var eyes := await _spot_near("heart %d" % layer, heart.global_position + Vector3.UP * 0.35, 0.55, 0.25)
	_go(eyes, heart.global_position)
	_reach(0, eyes.lerp(heart.global_position, 0.3))
	await _until("heart %d fills" % layer, 4.0, func() -> bool: return story.wave_now == layer)


func _wave(number: int) -> void:
	await _until("wave %d wakes the cave" % number, 60.0, func() -> bool: return story.waves_done == number)


# --- The end ---

func _fill_knot(number: int) -> void:
	var knot := story._finale.knots[number]
	var sum := func() -> int:
		var all := 0
		for id: StringName in Knot.KINDS[knot.layer]:
			all += harvest.counts.get(id, 0)
		return all
	var kinds: Array = Knot.KINDS[knot.layer].duplicate()
	while sum.call() < Knot.SEEDS:
		await _gather(kinds.pop_front(), mini(6, Knot.SEEDS - sum.call()))
	var eyes := await _spot_near("knot %d" % (number + 1), knot.pour_point(null), 0.65, 0.2)
	_go(eyes, knot.global_position)
	_reach(0, eyes.lerp(knot.pour_point(null), 0.45))
	await _until("knot %d drinks" % (number + 1), 10.0, knot.is_full)
	await _frames(72 * 4)


## Drops on to the bud, holds it and rides it, without any help. `half` stops on the way.
func _ride(half: bool) -> void:
	var crown := story._finale.crown
	await _until("the crown can be held", 20.0, func() -> bool: return crown.heart.state == Heart.State.READY)
	_go(crown.global_position + Vector3.UP * 4.2, crown.global_position + Vector3.FORWARD * 5.0)
	hovers = false
	await _until("the player lands on the bud", 5.0, func() -> bool: return player.ground() == world.item(&"CROWN"))
	# Down on it with one hand. The first time it only leans on it, then it holds tight until it opens.
	for i in 40:
		hands[0] = AT_REST[0].lerp(Vector3(-0.2, -1.5, -0.2), i / 39.0)
		await _frames(1)
		if player.left_hand.is_touching():
			break
	player.left_hand.grip = 0.0 if half else 1.0
	await _until("the crown is held", 5.0, func() -> bool: return story.wave_now == 4)
	if half:
		hands.assign(AT_REST)
	await _until("it opens", 10.0, func() -> bool: return crown.state == Crown.State.OPEN)
	rig.check("with the player still at it", player.global_position.distance_to(crown.global_position) < 4.0, "at %s" % player.global_position)
	hands.assign(AT_REST)
	player.left_hand.grip = 0.0
	await _until("it leaves with the player", 20.0, func() -> bool: return crown.state == Crown.State.RIDING)
	if half:
		await _frames(72 * 9)
		rig.check("half way up", crown.state == Crown.State.RIDING and player.ground() == world.item(&"CROWN"), "at %.0f m" % player.global_position.y)
		return
	await _wave(4)
	await _until("the crown is over the farm", 20.0, func() -> bool: return crown.state == Crown.State.UP)
	rig.check("and the player on it", player.ground() == world.item(&"CROWN") and player.global_position.y > 10.0, "at %.1f m" % player.global_position.y)


# --- No way to get stuck ---

## Loads the game from every moment there was, and looks for something that can be done next.
func _never_stuck() -> void:
	story.saves = false
	var stuck: Array[String] = []
	var steps := {}
	for text in _states:
		story.restore(JSON.parse_string(text))
		var step := _next_step()
		steps[step] = steps.get(step, 0) + 1
		if step == "":
			stuck.append(text)
	rig.check("quit at any of %d moments, there is always a next step: %s" % [_states.size(), steps], stuck.is_empty(), "stuck in %s" % [stuck.slice(0, 3)] if not stuck.is_empty() else "")


func _next_step() -> String:
	var crown := story._finale.crown
	if story.waves_done == 4:
		return "the end" if crown.state == Crown.State.UP or crown.state == Crown.State.OPEN else ""
	if knife.is_standing():
		return "knife"
	for i in 4:
		if story.hearts[i].state == Heart.State.READY and _can_get_to(World.AREAS[i + 1]) and (i < 3 or crown.state == Crown.State.BUD):
			return "heart"
	for bed in story.beds:
		if bed.is_open and not bed.is_full() and bed.wants.all(_can_be_cut):
			return "bed"
	for knot in story._finale.knots:
		if knot.is_open and not knot.is_full() and _can_get_to(&"root") and Knot.KINDS[knot.layer].any(_can_be_cut):
			return "knot"
	return ""


func _can_get_to(area: StringName) -> bool:
	return world.gates.slice(0, World.AREAS.find(area)).all(func(gate: Gate) -> bool: return gate.is_open)


func _can_be_cut(id: StringName) -> bool:
	return main.find_children("*", "Plant", true, false).any(func(plant: Plant) -> bool:
		return plant.kind.id == id and not plant.is_asleep and _can_get_to(World.area_of(plant.global_position.y)))
