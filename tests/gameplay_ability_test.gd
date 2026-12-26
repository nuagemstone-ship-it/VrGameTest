extends SceneTree
## What each plant does to the player, GAME_PLAN 2.2 and 2.4, with a scripted player and real physics steps.
## godot --headless --xr-mode off --fixed-fps 72 -s tests/gameplay_ability_test.gd

const Rig := preload("res://tests/player_rig.gd")
const Cuts := preload("res://tests/gameplay_cuts.gd")
const STEP := 1.0 / 72.0

var rig: Rig
var knife: Knife
var things: Array[Node] = []


func _init() -> void:
	rig = Rig.new()
	root.add_child(rig)
	var ground := rig.box(Vector3(80, 0.2, 80), Vector3(0, -0.1, 0))
	knife = load("res://scenes/gameplay/knife.tscn").instantiate()
	root.add_child(knife)
	await _frames(3)
	# It stays where the test puts it, and off the players.
	knife.remove_from_group(&"holdable")

	await _cap()
	await _puff()
	await _vine()
	await _spiral()
	await _melon()
	await _tower()
	await _blade_light()
	await _in_beds()
	await _in_the_breath()
	await _too_many_big_ones()
	ground.free()
	quit(1 if rig.failed else 0)


func _frames(count: int) -> void:
	for i in count:
		if rig.player != null and is_instance_valid(rig.player):
			rig.apply()
		await physics_frame


func _player(at: Vector3) -> Player:
	rig.start(at, 72.0)
	rig.player.set_physics_process(true)
	return rig.player


func _plant(id: StringName, at: Vector3, size: float, turn := Basis.IDENTITY, in_bed := false) -> Plant:
	var plant := Plant.new()
	plant.kind = PlantKinds.named(id)
	plant.in_bed = in_bed
	plant.transform = Transform3D(turn.scaled(Vector3.ONE * size), at)
	root.add_child(plant)
	things.append(plant)
	return plant


func _clear() -> void:
	if is_instance_valid(rig.player):
		rig.finish()
	for thing in things:
		if is_instance_valid(thing):
			thing.free()
	things.clear()
	var pieces := PieceManager.of(root)
	for piece: LoosePiece in pieces.pieces.duplicate():
		pieces.recycle(piece)
	await _frames(2)


func _cut(what: Node, normal: Vector3, at: Vector3, way := Vector3(3, 0, 0), with: Knife = null) -> void:
	what.call(&"cut", Plane(normal.normalized(), at), way, 0, with)
	while not PieceManager.of(root)._jobs.is_empty():
		Cuts.wait_for_threads(self)
		await _frames(1)
	await _frames(2)


# --- Cap ---

func _cap() -> void:
	print("- mushroom_cap")
	for drop: Array in [[0.05, "a gentle touch is just ground", 0.0], [1.3, "body landing on the edge from 1.3 m", 0.0], [3.0, "body landing from 3 m", 0.0, -0.8], [0.9, "hand landing", -0.62]]:
		_plant(&"mushroom_cap", Vector3.ZERO, 1.8)
		await _frames(2)
		var top := PlantKinds.named(&"mushroom_cap").bounds.end.y * 1.8
		rig.left = Vector3(-0.1, drop[2], -0.1)
		rig.right = Vector3(0.1, drop[2], -0.1)
		var player := _player(Vector3(drop[3] if drop.size() > 3 else 0.0, top + drop[0], 0))
		var hit := 0.0
		var before := Vector3.ZERO
		for i in 200:
			before = player.velocity
			player.velocity.x = 1.0 if i == 0 else player.velocity.x
			await _frames(1)
			hit = maxf(hit, -before.y)
			if player.velocity.y > 2.0:
				break
		if drop[0] < 0.1:
			rig.check(drop[1], player.velocity.length() < 1.3, "%.2f m/s" % player.velocity.y)
		else:
			var want := clampf(1.2 * hit, 5.0, 8.0)
			rig.check("%s: up at 1.2 x the impact" % drop[1], absf(player.velocity.y - want) < 0.5, "%.1f m/s in, %.1f m/s up" % [hit, player.velocity.y])
			rig.check("and keeps its sideways speed", absf(player.velocity.x - 1.0) < 0.35, "%.2f m/s" % player.velocity.x)
			var from := rig.eyes().y
			var high := from
			var up := player.velocity.y
			for i in 90:
				await _frames(1)
				high = maxf(high, rig.eyes().y)
			rig.check("that is as high as it should be", absf(high - from - up * up / 19.6) < 0.25, "%.2f m" % (high - from))
		await _clear()
	var cut := _plant(&"mushroom_cap", Vector3.ZERO, 1.8)
	await _frames(2)
	await _cut(cut, Vector3.UP, Vector3(0, 0.5, 0))
	rig.left = Vector3(-0.1, 0, -0.1)
	rig.right = Vector3(0.1, 0, -0.1)
	var player := _player(Vector3(0, 2.0, 0))
	var fastest := 0.0
	for i in 90:
		await _frames(1)
		fastest = maxf(fastest, player.velocity.y)
	rig.check("no bounce once it is cut", fastest < 0.5, "%.2f m/s" % fastest)
	await _clear()


# --- Puff ---

func _puff() -> void:
	print("- mushroom_puff")
	# Out of a wall at x = 2, towards -x, like in the chimney.
	var puff := _plant(&"mushroom_puff", Vector3(2, 2.0, 0), 2.0, Basis(Vector3.BACK, PI / 2))
	var wall := rig.box(Vector3(0.2, 8, 4), Vector3(2.1, 3, 0))
	things.append(wall)
	await _frames(2)
	rig.left = Vector3(-0.2, -0.3, 0)
	rig.right = Vector3(0.2, 0.0, 0.0)
	var player := _player(Vector3(0.3, 1.5, 0))
	var start := rig.eyes()
	for i in 12:
		rig.right.x += 0.06
		await _frames(1)
		if player.velocity.length() > 5.0:
			break
	var kick := player.velocity
	rig.check("a slap throws you off at 9 m/s", absf(kick.length() - 9.0) < 0.3, "%s" % kick)
	rig.check("away from it and up", kick.x < -3.0 and kick.y > 4.0)
	rig.check("it is gone", puff.is_growing() and puff.stump == null)
	var high := 0.0
	for i in 100:
		await _frames(1)
		high = maxf(high, rig.eyes().y - start.y)
	rig.check("up by about the 2.1 m between two of them", high > 1.7 and high < 4.2, "%.2f m" % high)
	await _frames(int(6.8 * 72))
	rig.check("and back within 8 s", not puff.is_growing())
	await _clear()


# --- Vine ---

func _vine() -> void:
	print("- crop_vine")
	var vine := _plant(&"crop_vine", Vector3(0, 9, 0), 2.45)
	await _frames(2)
	rig.left = Vector3(0, 0.3, -0.25)
	rig.right = Vector3(0.3, -0.3, 0)
	var player := _player(Vector3(0, 9 - 5.4 - 0.95, 0.35))
	player.velocity = Vector3(4.0, 0, 0)
	await _frames(1)
	rig.player.left_hand.grip = 1.0
	await _frames(3)
	rig.check("holds on to it", player.left_hand.state == PlayerHand.GRIPPING)
	var swing := vine.ability as Swing
	rig.check("the speed you come with becomes the swing", swing.speed.x > 0.5, "%.2f rad/s" % swing.speed.x)
	var off := vine.global_transform.affine_inverse() * player.left_hand.spot
	var crossings: Array[float] = []
	var widest := 0.0
	var slip := 0.0
	var was := swing.lean.x
	for i in 72 * 13:
		await _frames(1)
		if was < 0.0 and swing.lean.x >= 0.0:
			crossings.append(i * STEP)
		was = swing.lean.x
		widest = maxf(widest, swing.lean.length())
		slip = maxf(slip, player.left_hand.spot.distance_to(vine.global_transform * off))
	rig.check("one swing takes about 4.9 s", crossings.size() >= 2 and absf(crossings[1] - crossings[0] - 4.92) < 0.25, "%.2f s, %.0f degrees wide" % [crossings[1] - crossings[0] if crossings.size() > 1 else 0.0, rad_to_deg(widest)])
	rig.check("the hand stays where it holds", slip < 0.002, "%.4f m" % slip)
	# Let go at the fastest place.
	for i in 400:
		await _frames(1)
		if absf(swing.lean.x) < 0.03 and swing.speed.x > 0.0:
			break
	var fast := swing.speed.x * vine.global_position.distance_to(player.left_hand.spot)
	player.left_hand.grip = 0.0
	await _frames(1)
	rig.check("letting go flings at the vine's speed", absf(player.velocity.x - fast) < 0.4, "%.2f m/s, vine %.2f" % [player.velocity.x, fast])
	rig.finish()
	await _frames(72 * 12)
	rig.check("it comes to rest by itself", swing.lean.length() < 0.06, "%.3f rad" % swing.lean.length())
	# Pumping: throw the body forward and back in time with the swing.
	swing.lean = Vector2(0.15, 0)
	rig.left = Vector3(0, 0.3, -0.25)
	player = _player(Vector3(0, 9 - 5.4 - 0.95, 0.35))
	player.left_hand.grip = 1.0
	await _frames(3)
	var first := 0.0
	var later := 0.0
	for i in 72 * 20:
		rig.left.x = clampf(rig.left.x - signf(swing.speed.x) * 0.012, -0.25, 0.25)
		await _frames(1)
		if i < 72 * 5:
			first = maxf(first, swing.lean.length())
		elif i > 72 * 15:
			later = maxf(later, swing.lean.length())
	rig.check("pumping swings you wider", later > first * 1.2, "%.0f to %.0f degrees in 20 s" % [rad_to_deg(first), rad_to_deg(later)])
	rig.finish()
	await _frames(72 * 10)
	# Cut 2 m from the top: 4 of 6 m have to come back.
	await _cut(vine, Vector3.UP, Vector3(0, 7, 0))
	var seconds := 0.0
	while vine.is_growing() and seconds < 20.0:
		await _frames(1)
		seconds += STEP
	rig.check("what is missing grows back at 0.5 m/s", absf(seconds - 7.7) < 0.6, "3.8 m in %.1f s" % seconds)
	await _clear()


# --- Spiral ---

func _spiral() -> void:
	print("- crop_spiral")
	var coil := _plant(&"crop_spiral", Vector3(0, 2.6, 0), 2.0, Basis(Vector3.BACK, PI))
	await _frames(2)
	var snap := coil.ability as Snap
	rig.check("hangs 4.6 m under its anchor", absf(snap.anchor().y - 7.2) < 0.001)
	rig.left = Vector3(0, 0.55, -0.42)
	rig.right = Vector3(0.3, -0.3, 0)
	var player := _player(Vector3(0, 1.9, 0.5))
	player.left_hand.grip = 1.0
	await _frames(4)
	rig.check("the stem can be held", player.left_hand.state == PlayerHand.GRIPPING and player.left_hand.surface.node is Snap.Stem)
	var from := coil.global_position.y
	var eyes := rig.eyes().y
	coil.cut(Plane(Vector3.UP, coil.global_position + Vector3.DOWN * 0.4), Vector3(3, 0, 0), 0)
	Cuts.wait_for_threads(self)
	var time := 0.0
	var fastest := 0.0
	var rode := 0.0
	var began := -1.0
	for i in 90:
		await _frames(1)
		time += STEP
		if began < 0.0 and coil.global_position.y > from + 0.001:
			began = time
		if player.left_hand.state == PlayerHand.GRIPPING:
			fastest = maxf(fastest, player.velocity.y)
			rode = rig.eyes().y - eyes
		if snap.height >= Snap.RISE - 0.0001:
			break
	rig.check("the stem snaps up 4.6 m in 0.8 s", absf(coil.global_position.y - from - 4.6) < 0.001 and absf(time - began - 0.8) < 0.05, "%.2f m in %.2f s" % [coil.global_position.y - from, time - began])
	rig.check("and takes you along", rode > 3.5 and fastest > 10.0, "%.2f m up, %.1f m/s at the fastest" % [rode, fastest])
	rig.finish()
	await _frames(72 * 26)
	rig.check("the coil has grown back up there", not coil.is_growing())
	await _frames(int(72 * 3.5))
	rig.check("and hangs low again after 4 s", snap.height < 0.02, "%.2f m to go" % snap.height)
	await _clear()


# --- Melon ---

func _melon() -> void:
	print("- crop_melon")
	var melon := _plant(&"crop_melon", Vector3(4.7, 0, 0), 2.0)
	await _frames(2)
	rig.left = Vector3(0, -0.1, -0.48)
	rig.right = Vector3(0.4, -0.3, 0.3)
	var player := _player(Vector3(4.7, 0.35, 1.1))
	player.left_hand.grip = 1.0
	await _frames(6)
	var holds := player.left_hand.surface.node == melon and player.left_hand.state == PlayerHand.GRIPPING
	rig.check("holds the melon", holds)
	await _cut(melon, Vector3.UP, Vector3(0, 0.1, 0))
	var off := melon.ability as FloatOff
	rig.check("cut from its stalk it leaves whole", off.ride != null and off.ride.piece != null)
	if off.ride == null or off.ride.piece == null:
		await _clear()
		return
	var ride := off.ride
	rig.check("the hand still holds it", player.left_hand.state == PlayerHand.GRIPPING and player.left_hand.surface.node == ride.piece)
	var from := rig.eyes().y
	var start := ride.piece.global_position.y
	var fastest := 0.0
	for i in 72 * 9:
		await _frames(1)
		fastest = maxf(fastest, ride.speed)
	rig.check("rises at 2.2 m/s", absf(fastest - 2.2) < 0.05, "%.2f m/s" % fastest)
	rig.check("12 m up, with you", absf(ride.piece.global_position.y - start - 12.0) < 0.15 and absf(rig.eyes().y - from - 12.0) < 0.3, "melon %.2f m, you %.2f m" % [ride.piece.global_position.y - start, rig.eyes().y - from])
	var middle := ride.piece.global_position
	rig.check("drifted in to 3 m from the middle", absf(Vector2(middle.x, middle.z).length() - 3.0) < 0.05)
	# Slice the bottom off while hanging there.
	var body := ride.piece
	await _cut(body, Vector3.UP, middle + Vector3.DOWN * 0.35)
	rig.check("sliced on the way it is still the same ride", ride.piece == body and player.left_hand.state == PlayerHand.GRIPPING and PieceManager.of(root).pieces.size() >= 2)
	await _cut(body, Vector3.BACK, middle + Vector3.BACK * 0.2)
	await _frames(72)
	rig.check("with little left it sinks", ride.speed < -0.9, "%.2f m/s" % ride.speed)
	player.left_hand.grip = 0.0
	await _frames(30)
	rig.check("let go and it bursts", not is_instance_valid(ride) or ride.piece == null)
	await _clear()


# --- Tower ---

func _tower() -> void:
	print("- mushroom_tower")
	# On a shelf, with another one 1.6 m lower where it falls.
	things.append(rig.box(Vector3(1.4, 0.4, 2), Vector3(-0.35, 4.8, 0)))
	things.append(rig.box(Vector3(1.6, 0.4, 2), Vector3(3.0, 3.2, 0)))
	var tower := _plant(&"mushroom_tower", Vector3(0, 5, 0), 3.0)
	await _frames(2)
	await _cut(tower, Vector3.UP, Vector3(0, 5.3, 0))
	var beam := (tower.ability as Fell)._beam
	rig.check("a low cut fells it in one piece", is_instance_valid(beam) and beam.piece != null and beam.piece.length > 2.0)
	if not is_instance_valid(beam):
		await _clear()
		return
	var time := 4 * STEP
	var early := 0.0
	while not beam.has_landed and time < 4.0:
		await _frames(1)
		time += STEP
		if time < 0.7:
			early = beam._angle
	rig.check("falls in 1.4 s, slowly first", absf(time - 1.4) < 0.08 and early < beam.rest_angle * 0.2, "%.2f s, %.0f of %.0f degrees at half time" % [time, early, beam.rest_angle])
	await _frames(60)
	rig.check("lies on the next ledge", beam.rest_angle > 95.0 and beam.rest_angle < 145.0)
	# Walk on it: something solid between the ledges.
	var ask := PhysicsRayQueryParameters3D.create(Vector3(1.3, 6.5, 0), Vector3(1.3, 2.0, 0), 1)
	var hit := root.world_3d.direct_space_state.intersect_ray(ask)
	rig.check("a solid bridge over the gap", not hit.is_empty() and hit.collider == beam.piece, "%s" % hit.get("position", "nothing"))
	rig.left = Vector3(-0.2, 0.2, 0)
	rig.right = Vector3(0.2, 0.2, 0)
	var player := _player((hit.get("position", Vector3(1.3, 4, 0)) as Vector3) + Vector3.UP * 0.1)
	await _frames(40)
	rig.check("that you can stand on", player.ground() == beam.piece)
	var tip := beam.piece.global_transform * (beam._upright.basis.inverse() * Vector3.UP * 1.0)
	var along := (tip - beam.piece.global_position).normalized()
	var body := beam.piece
	await _cut(body, along, tip)
	rig.check("chop its end off and the rest stays", beam.piece == body and player.ground() == body and body.length > 1.2, "%.2f m left" % body.length)
	rig.finish()
	await _frames(72 * 61)
	rig.check("gone when the stump has grown back", not tower.is_growing() and not is_instance_valid(beam))
	await _clear()

	print("- towers in the cave")
	var world: World = load("res://scenes/world/world.tscn").instantiate()
	world.position = Vector3(0, 0, 0)
	root.add_child(world)
	things.append(world)
	if not world.is_built:
		await world.built
	await _frames(4)
	var fells := 0
	for id: StringName in [&"T1", &"T2", &"T3"]:
		var tree := world.item(id) as Plant
		var at := tree.global_position
		await _cut(tree, Vector3.UP, at + Vector3.UP * 0.3)
		var fallen := (tree.ability as Fell)._beam
		if not is_instance_valid(fallen):
			rig.check("%s falls" % id, false)
			continue
		await _frames(130)
		# What is under its upper half.
		var low := fallen._at(fallen.rest_angle + 2.0)
		var feel := fallen._upper_part()
		feel.transform = low
		feel.exclude = [tree.get_rid(), fallen.piece.get_rid()]
		var on: Array[String] = []
		for hit_now in root.world_3d.direct_space_state.intersect_shape(feel, 8):
			on.append(String((hit_now.collider as Node).name))
		fells += int(fallen.rest_angle != Beam.HANGING)
		rig.check("%s lies down like a bridge" % id, fallen.rest_angle > 80.0 and fallen.rest_angle < 145.0, "%.0f degrees, on %s" % [fallen.rest_angle, on])
	rig.check("at least two of them reach something", fells >= 2, "%d of 3" % fells)
	await _clear()


# --- Lit blade, light steps, crystalroot ---

func _blade_light() -> void:
	print("- the lit blade")
	var bulb := _plant(&"crop_glowbulb", Vector3(20, 0, 0), 1.0)
	var steps: Array[Slider3D] = []
	for i in 3:
		var slider := Slider3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		slider.add_child(shape)
		slider.out_place = Transform3D(Basis.IDENTITY, Vector3(-10, 1.0, -5.0 * i))
		slider.transform = slider.out_place
		slider.hide_by = Vector3(-1.2, 0, 0)
		rig.add_child(slider)
		things.append(slider)
		steps.append(slider)
	var lights := LightSteps.new(steps)
	lights.stay = 5.0
	root.add_child(lights)
	things.append(lights)
	lights.reset(false)
	knife.global_position = Vector3(20, 1, 0)
	await _frames(3)
	rig.check("dark at first, steps hidden", not knife.is_lit() and not steps[0].is_out)
	await _cut(bulb, Vector3.UP, Vector3(20, 0.5, 0), Vector3(3, 0, 0), knife)
	rig.check("a glowbulb lights the blade", knife.is_lit() and Knife.lit() == knife)
	await _frames(30)
	rig.check("too far from the steps", not steps[0].is_out)
	knife.global_position = Vector3(-7, 1, 0)
	await _frames(int(72 * 0.95))
	rig.check("3 m away: the step is out, the next one not", steps[0].is_out and not steps[0].is_moving() and not steps[1].is_out)
	knife.global_position = Vector3(20, 1, 0)
	await _frames(int(72 * 2.5))
	rig.check("it dims before it goes", steps[0].is_out and steps[0].tint != Color.WHITE)
	var player := _player(Vector3(-10, 1.55, 0))
	await _frames(72 * 4)
	rig.check("it waits while you stand on it", steps[0].is_out and player.ground() == steps[0])
	rig.finish()
	await _frames(72 * 4)
	rig.check("then it slides back", not steps[0].is_out and not steps[0].is_moving())
	var root_plant := _plant(&"crop_crystalroot", Vector3(-6, 0, 0), 1.6)
	await _frames(2)
	await _cut(root_plant, Vector3.UP, Vector3(-6, 0.5, 0), Vector3(3.5, 0, 0), knife)
	rig.check("a crystalroot lights all steps within 8 m", steps[0].is_out and steps[1].is_out and not steps[2].is_out)
	await _frames(int(72 * 49))
	rig.check("the blade goes dark after a minute", not knife.is_lit())
	await _clear()


func _in_beds() -> void:
	print("- on the farm")
	var spiral := _plant(&"crop_spiral", Vector3.ZERO, 1.05, Basis.IDENTITY, true)
	var vine := _plant(&"crop_vine", Vector3(3, 2.5, 0), 1.05, Basis.IDENTITY, true)
	rig.check("a spiral in a bed bounces, a vine only stands", spiral.ability is Bounce and vine.ability == null)
	await _clear()


func _in_the_breath() -> void:
	print("- pieces in the warm air")
	var breath := Breath.new()
	root.add_child(breath)
	things.append(breath)
	breath.set_reach(-60.0)
	breath.set_awake(true)
	await _frames(120)
	var drops: Array[float] = []
	for x: float in [0.0, 8.0]:
		var cap := _plant(&"mushroom_cap", Vector3(x, 0.9, 0), 1.0)
		await _frames(2)
		await _cut(cap, Vector3.UP, Vector3(x, 1.2, 0), Vector3(1.5, 0, 0))
		var piece := PieceManager.of(root).pieces[-1]
		# Or it would only come to lie on its stump.
		cap.free()
		var from := piece.global_position.y
		await _frames(90)
		drops.append(from - piece.global_position.y)
	rig.check("in it they hang, outside they fall", drops[0] < 0.15 and drops[1] > 0.6, "%.2f and %.2f m down in 1.25 s" % drops)
	await _clear()


## Over the limit the oldest big piece comes to the hand, but none the player holds, stands on or looks at.
func _too_many_big_ones() -> void:
	print("- too many big pieces")
	var pieces := PieceManager.of(root)
	pieces.max_big_pieces = 2
	var kind := PlantKinds.named(&"mushroom_tower")
	var crops: Array[LoosePiece.Crop] = []
	# Under the feet, in the hand, in view, two behind the back, and one more far ahead.
	var big: Array[LoosePiece] = []
	for at: Vector3 in [Vector3(0, 0.2, 0), Vector3(0.8, 1.5, 0), Vector3(0, 1.0, -3), Vector3(0, 1.0, 4), Vector3(3, 1.0, 4), Vector3(0, 1.0, -14)]:
		var part := PieceManager.Part.new()
		PieceManager.make_loose(part, kind.data, 1.6 / kind.bounds.size.y)
		part.mesh = part.data.to_mesh(kind.material)
		var piece := pieces.add_piece(part, kind, Transform3D(Basis(Vector3.RIGHT, PI / 2), at))
		piece.crop = LoosePiece.Crop.new(1)
		# Still, but free as far as the game knows.
		piece.freeze = true
		crops.append(piece.crop)
		big.append(piece)
	var ask := PhysicsRayQueryParameters3D.create(Vector3(0, 3, 0), Vector3.ZERO, 1)
	await _frames(2)
	var top := (root.world_3d.direct_space_state.intersect_ray(ask).position as Vector3).y
	rig.left = Vector3(-0.2, -0.3, -0.3)
	rig.right = Vector3(0.2, -0.3, -0.3)
	var player := _player(Vector3(0, top, 0))
	await _frames(20)
	var stands := player.ground() == big[0]
	rig.right = big[1].global_position - rig.eyes()
	player.right_hand.grip = 1.0
	await _frames(20)
	rig.check("the player stands on one and holds one", stands and player.right_hand.surface.node == big[1], "%s, %s" % [stands, player.right_hand.surface.node])
	var harvest := Harvest.new()
	player.add_child(harvest)
	await _frames(72 * 5)
	var left := range(6).filter(func(i: int) -> bool: return is_instance_valid(big[i]) and pieces.pieces.has(big[i]))
	rig.check("the three behind and far away fly to the hand, these three stay", left == [0, 1, 2], "%s" % [left])
	rig.check("with their seeds", harvest.total() == 3 and crops.map(func(c: LoosePiece.Crop) -> int: return c.seeds_left) == [1, 1, 1, 0, 0, 0], "%d seeds" % harvest.total())
	pieces.max_big_pieces = 24
	await _clear()
