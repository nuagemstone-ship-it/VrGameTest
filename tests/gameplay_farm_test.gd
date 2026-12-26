extends SceneTree
## godot --headless --xr-mode off --fixed-fps 72 -s tests/gameplay_farm_test.gd
## Knife, plants, loose pieces, collecting, planting beds, the limit and the save file.

const Cuts := preload("res://tests/gameplay_cuts.gd")
const TICK := 1.0 / 72.0

class StandInHand extends PlayerHand:
	var pulses := 0
	func pulse(_strength: float, _seconds: float) -> void:
		pulses += 1

class StandInPlayer extends Node3D:
	var head := Node3D.new()
	var left_hand := StandInHand.new()
	var right_hand := StandInHand.new()

var _failed := false
var _world: Node3D
var _player: StandInPlayer
var _knife: Knife
var _pieces: PieceManager
var _harvest: Harvest


func _init() -> void:
	Engine.physics_ticks_per_second = 72
	await process_frame
	_setup()
	await physics_frame
	await _knife_rules()
	await _never_misses()
	await _cut_and_regrow()
	await _all_regrow()
	_fit_in_bed()
	await _drawn_together()
	await _seeds_per_plant()
	await _collecting()
	await _big_pieces()
	await _pouring()
	await _limit()
	_saving()
	_sounds()
	quit(1 if _failed else 0)


func _setup() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	_world.add_child(floor_body)
	_player = StandInPlayer.new()
	for part: Node3D in [_player.head, _player.left_hand, _player.right_hand]:
		_player.add_child(part)
	_world.add_child(_player)
	_player.position = Vector3(0, 0, 5)
	_player.head.position.y = 1.6
	_player.left_hand.position = Vector3(-0.2, 1.1, 0)
	_player.right_hand.position = Vector3(0.6, 1.2, 0)
	_knife = Knife.new()
	_world.add_child(_knife)
	_player.right_hand.held = _knife
	_pieces = PieceManager.of(_world)
	_harvest = Harvest.new()
	_world.add_child(_harvest)


## Without a player in the group nothing is collected.
func _collect_on(on: bool) -> void:
	if on:
		_player.add_to_group(&"player")
	else:
		_player.remove_from_group(&"player")


func _knife_rules() -> void:
	var plant := _plant(Vector3.ZERO)
	await _swing(Vector3(-0.5, 0.2, 0.25), Vector3(0.5, 0.2, 0.25), 0.6, false)
	_check("a slow push does not cut", plant.stump == plant.kind.data)
	await _swing(Vector3(-0.5, 0.2, 0.25), Vector3(0.5, 0.2, 0.25), 3.0, true)
	_check("a slap with the flat does not cut", plant.stump == plant.kind.data)
	var other := _plant(Vector3(0.7, 0, 0))
	await _swing(Vector3(-0.6, 0.15, 0.25), Vector3(1.4, 0.25, 0.25), 5.0, false)
	await _wait(0.1)
	_check("one swing cuts two plants", plant.stump != plant.kind.data and other.stump != other.kind.data and _pieces.pieces.size() == 2)
	# The path rises 0.1 over 2 metres, so the cut must too.
	var low := INF
	var high := -INF
	for v in plant.stump.positions.size():
		if plant.stump.colors[v].a < 0.25:
			var y := plant.stump.positions[v].y - plant.stump.positions[v].x * 0.05
			low = minf(low, y)
			high = maxf(high, y)
	_check("the cut follows the path of the edge within %.2f mm" % ((high - low) * 1000.0), high - low < 0.002)
	_check("the hand feels it", _player.right_hand.pulses >= 4)
	plant.kind.min_speed = 2.5
	await _wait(0.1)
	var before := plant.stump
	await _swing(Vector3(-0.6, 0.1, 0.25), Vector3(0.6, 0.1, 0.25), 1.8, false)
	_check("a hard plant rings under a slow stroke", plant.stump == before and _knife._bounced > 0)
	plant.free()
	other.free()
	_clear()


## Every plant, twelve heights, two speeds: a swing that touches the skin must cut.
func _never_misses() -> void:
	for id: StringName in PlantKinds.TABLE:
		var data := PlantKinds.named(id).data
		var box := data.aabb()
		var touched := 0
		var missed := 0
		for i in 12:
			var y := box.position.y + box.size.y * (i + 0.5) / 12.0
			var away := box.size.x * 0.5 + 0.3
			# The reach of the edge across the plant, with the hand beside it.
			var reach := Vector2(0.25 + _knife.edge_end.z, 0.25 + _knife.edge_start.z)
			if not _touches(data, y, reach):
				continue
			touched += 1
			var plant := Plant.new()
			plant.kind = PlantKinds.named(id)
			plant.in_bed = true
			_world.add_child(plant)
			await physics_frame
			await _swing(Vector3(-away, y, 0.25), Vector3(away, y, 0.25), 3.0 if i % 2 == 0 else 7.0, false)
			await _wait(0.05)
			if plant.stump == data:
				missed += 1
			plant.free()
			_clear()
		_check("%s: %d swings through it, %d missed" % [id, touched, missed], touched > 3 and missed == 0)


## Does the mesh cross this height within the reach of the edge?
func _touches(data: SliceMesh, y: float, reach: Vector2) -> bool:
	for t in range(0, data.triangles.size(), 3):
		for k in 3:
			var a := data.positions[data.triangles[t + k]]
			var b := data.positions[data.triangles[t + (k + 1) % 3]]
			if (a.y - y) * (b.y - y) < 0.0:
				var z := lerpf(a.z, b.z, (y - a.y) / (b.y - a.y))
				if z > reach.x + 0.01 and z < reach.y - 0.01:
					return true
	return false


func _cut_and_regrow() -> void:
	var plant := _plant(Vector3.ZERO, 1.4)
	var whole := plant.kind.data.volume
	plant.cut(Plane(Vector3.UP, 0.25), Vector3(3, 0, 0), 0)
	await _wait(0.1)
	_check("stump and piece add up to the plant", _pieces.pieces.size() == 1
			and absf(plant.stump.volume * pow(1.4, 3) + _pieces.pieces[0].data.volume - whole * pow(1.4, 3)) < whole * 0.001)
	plant.cut(Plane(Vector3.UP, 0.01), Vector3(3, 0, 0), 0)
	await _wait(0.1)
	_check("a cut at the ground still leaves a stump", plant.stump.aabb().end.y > plant.kind.stump_height * 0.9)
	_check("the missing part sits on two stacked cuts", plant._shoots.size() == 2 and plant._shoots[0].parent == plant._shoots[1])

	_collect_on(true)
	_player.position = Vector3.ZERO
	_player.left_hand.position = Vector3(0, 0.45, 0)
	await _wait(plant.kind.regrow_seconds + 1.0)
	_check("it does not grow into a hand", plant.is_growing() and plant.stump != plant.kind.data)
	_player.left_hand.position = Vector3(-1.0, 1.1, 0)
	await _wait(0.8)
	_check("it grows once there is room", plant._shoots[1].size > 0.5)
	await _wait(1.2)
	_check("and ends up as exactly the full plant", not plant.is_growing() and plant.stump == plant.kind.data and plant._shoots.is_empty())
	_collect_on(false)
	_player.position = Vector3(0, 0, 5)
	plant.free()

	var vine := Plant.new()
	vine.kind = PlantKinds.named(&"mushroom_cap").duplicate()
	vine.kind.model = null
	vine.kind.mesh = _hanging()
	_world.add_child(vine)
	vine.position.y = 3.0
	vine.cut(Plane(Vector3.UP, 2.6), Vector3(3, 0, 0), 0)
	await _wait(0.1)
	_check("a hanging plant keeps its top and drops its end", vine.kind.up < 0.0 and vine.stump.aabb().end.y > -0.05
			and vine.stump.aabb().position.y > -0.42 and _pieces.pieces.size() == 1)
	vine.free()
	_clear()


func _seeds_per_plant() -> void:
	_collect_on(true)
	for want: Array in [[4, 4], [9, 6]]:
		_harvest.set_counts({})
		var plant := _plant(Vector3.ZERO, 1.3)
		plant.kind.regrow_seconds = 20.0
		plant.cut(Plane(Vector3.UP, 0.2), Vector3(3, 0, 0), 0)
		await _wait(0.1)
		while _pieces.pieces.size() < want[0]:
			var biggest: LoosePiece = _pieces.pieces[0]
			for piece in _pieces.pieces:
				if piece.length > biggest.length:
					biggest = piece
			var axis := biggest.data.aabb().get_longest_axis()
			biggest.cut(Plane(biggest.global_basis * axis, biggest.global_position), Vector3(2, 0, 0), 0)
			await _wait(0.07)
		var made := _pieces.pieces.size()
		_check("cut into %d pieces" % made, made >= want[0] and made <= want[0] + 1 and _harvest.total() == 0)
		await _wait(1.0 + 0.4 + want[0] * 0.07 + 0.2)
		_check("%d pieces give %d seeds" % [made, want[1]], _pieces.pieces.is_empty() and _harvest.total() == want[1])
		if want[0] == 9:
			plant.cut(Plane(Vector3.UP, 0.1), Vector3(3, 0, 0), 0)
			await _wait(1.8)
			_check("the stump gives nothing more until it has grown back", _pieces.pieces.is_empty() and _harvest.total() == 6)
		plant.free()
	_harvest.set_counts({})


func _collecting() -> void:
	var plant := _plant(Vector3.ZERO)
	plant.cut(Plane(Vector3.UP, 0.1), Vector3(1, 0, 0), 0)
	await _wait(0.8)
	var piece := _pieces.pieces[0]
	piece.cut(Plane(piece.global_basis.x, piece.global_position), Vector3(2, 0, 0), 0)
	await _wait(0.8)
	_check("cutting again starts the wait over", _pieces.pieces.size() == 2 and _pieces.pieces.all(func(p: LoosePiece) -> bool: return p.is_idle()))
	var pulses := _player.left_hand.pulses
	var knife_pulses := _player.right_hand.pulses
	await _wait(1.0)
	_check("then both fly into the free hand", _pieces.pieces.is_empty() and _harvest.counts == {&"mushroom_cap": 2})
	_check("with a tick in that hand for each", _player.left_hand.pulses == pulses + 2 and _player.right_hand.pulses == knife_pulses)
	_check("2 seeds circle the wrist", _harvest._show.multimesh.visible_instance_count == 2)
	plant.free()

	# Dropped from a ledge 15 m up. In the first second it falls at 35% gravity.
	_player.position.y = 15.0
	_harvest.wait = 3.0
	plant = _plant(Vector3(0, 15, 0))
	plant.cut(Plane(Vector3.UP, 15.1), Vector3(1, 0, 0), 0)
	await _wait(0.1)
	plant.free()
	var top := _pieces.pieces[0].global_position.y
	await _wait(0.9)
	var fell := top - _pieces.pieces[0].global_position.y if not _pieces.pieces.is_empty() else INF
	_check("a piece hangs in the air, only %.1f m down after a second" % fell, fell < 2.0)
	await _wait(1.5)
	_check("it is %.1f m below now" % (15.0 - _pieces.pieces[0].global_position.y), _pieces.pieces[0].global_position.y < 2.0)
	_harvest.wait = 1.0
	await _wait(0.6)
	_check("and still arrives", _pieces.pieces.is_empty() and _harvest.total() == 3)
	_player.position.y = 0.0
	_harvest.set_counts({})


func _big_pieces() -> void:
	var plant := _plant(Vector3.ZERO, 5.0)
	plant.cut(Plane(Vector3.UP, 0.5), Vector3(1, 0, 0), 0)
	await _wait(2.0)
	var big := _pieces.pieces[0]
	_check("a piece of %.1f m stays, solid to hands" % big.length, big.is_idle() and big.collision_layer & 1 == 1 and _harvest.total() == 0)
	for piece: LoosePiece in _pieces.pieces.duplicate():
		piece.cut(Plane(Vector3.RIGHT, piece.global_position), Vector3(1, 0, 0), 0)
	await _wait(0.1)
	var small := _pieces.pieces.filter(func(p: LoosePiece) -> bool: return p.collision_layer & 1 == 0).size()
	var left := _pieces.pieces.size() - small
	await _wait(1.8)
	_check("cut smaller, %d of %d fly and the rest stay" % [small, small + left], _pieces.pieces.size() == left)
	plant.free()
	_clear()
	_harvest.set_counts({})


func _pouring() -> void:
	var cap := PlantKinds.named(&"mushroom_cap")
	var bulb := PlantKinds.named(&"crop_glowbulb")
	var melon := PlantKinds.named(&"crop_melon")
	_collect_on(false)
	var closed := [0]
	_harvest.ring_closed.connect(func(_kind: PlantKind) -> void: closed[0] += 1)
	var bed := Bed.new()
	bed.wants = [&"mushroom_cap", &"mushroom_cap", &"crop_glowbulb"]
	_world.add_child(bed)
	bed.position = Vector3(3, 0, 0)
	bed.scale = Vector3.ONE * 1.5
	_harvest._home = _player.left_hand
	_harvest.set_counts({"mushroom_cap": 23, "crop_glowbulb": 9, "crop_melon": 5})
	_check("the ring closes for caps, not for bulbs or melons", closed[0] == 1 and _harvest._ringed[&"mushroom_cap"] and not _harvest._ringed[&"crop_glowbulb"])
	_check("at most 12 seeds of a kind are shown", _shown() == 12 + 9 + 5)
	var filled: Array[int] = []
	var full := [0]
	bed.spot_filled.connect(func(spot: int) -> void: filled.append(spot))
	bed.filled.connect(func() -> void: full[0] += 1)
	_collect_on(true)
	_player.position = Vector3(3, 0, 3)
	await _wait(0.5)
	_check("nothing pours away from the bed", _harvest.total() == 37)
	_player.position = Vector3(3.2, 0, 0)
	_player.left_hand.position = Vector3(-0.2, 0.9, 0.1)
	await _wait(1.0)
	var poured := 37 - _harvest.total()
	_player.left_hand.position.y = 1.9
	await _wait(0.6)
	_check("seeds pour at 10 a second (%d) and stop when the hand lifts" % poured, absi(poured - 10) <= 1 and _harvest.total() == 37 - poured)
	_player.left_hand.position.y = 0.9
	await _wait(3.0)
	_check("caps fill spot 1, then 2. The rest and the melons stay on the wrist", filled == ([0, 1] as Array[int])
			and _harvest.counts == {&"mushroom_cap": 3, &"crop_melon": 5} and bed.get_seeds() == ([10, 10, 9] as Array[int]) and full[0] == 0)
	_harvest.set_counts({"crop_glowbulb": 4})
	await _wait(0.8)
	_check("the 10th seed completes the last spot and the bed", filled.size() == 3 and full[0] == 1 and bed.is_full() and _harvest.total() == 3)
	_player.position = Vector3(3, 0, 5)
	await _wait(3.0)
	_check("three full plants stand at their bed size", bed.plants().size() == 3 and bed.plants().all(func(p: Plant) -> bool:
			return not p.is_growing() and absf(p._scale - p.kind.bed_scale) < 0.001))
	var saved: Variant = JSON.parse_string(JSON.stringify([10, 4, 0]))
	bed.set_seeds(saved)
	_check("a bed loads from a save", bed.get_seeds() == ([10, 4, 0] as Array[int]) and bed.plants().size() == 1 and not bed.plants()[0].is_growing()
			and bed.accepts(cap) == 6 and bed.accepts(bulb) == 10 and bed.accepts(melon) == 0)
	bed.free()
	_harvest.set_counts({})
	_player.position = Vector3(0, 0, 5)


func _shown() -> int:
	_harvest._draw_seeds(0.01)
	return _harvest._show.multimesh.visible_instance_count


func _limit() -> void:
	_collect_on(false)
	_pieces.max_pieces = 20
	var plants: Array[Plant] = []
	for i in 12:
		plants.append(_plant(Vector3(i * 0.8, 0, 0)))
		plants[-1].cut(Plane(Vector3.UP, 0.1), Vector3(1, 0, 0), 0)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		await _wait(0.2)
		for piece: LoosePiece in _pieces.pieces.duplicate():
			piece.cut(Plane(axis, piece.global_position), Vector3(2, 0, 0), 0)
	await _wait(2.0)
	var made := _pieces.pieces.size()
	_check("with no player near, %d pieces over a limit of 20 are kept" % made, made >= 44)
	# Too far to be collected by itself, so only the limit brings them in.
	_harvest.reach = 0.1
	_collect_on(true)
	await _wait(3.0)
	_check("the limit sends the oldest to the hand: %d lie, %d carried" % [_pieces.pieces.size(), _harvest.total()],
			_pieces.pieces.size() == 20 and _harvest.total() == made - 20)
	_harvest.reach = 60.0
	for plant in plants:
		plant.free()
	_clear()


func _saving() -> void:
	var path := "user://gameplay_test_save.json"
	var state := {"seeds": {"mushroom_cap": 12}, "awake": [0, 1], "beds": [{"spots": [10, 4, 0]}]}
	_check("save writes", Save.write(state, path) == OK)
	_check("save reads back the same", JSON.stringify(Save.read(path)) == JSON.stringify(JSON.parse_string(JSON.stringify(state))))
	_check("no half-written file is left", not FileAccess.file_exists(path + ".new"))
	Save.write({"seeds": {}}, path)
	_check("saving again replaces it", Save.read(path) == {"seeds": {}})
	var broken := FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("{\"version\": 1, \"sta")
	broken.close()
	_check("a damaged save reads as empty", Save.read(path) == {})
	DirAccess.remove_absolute(path)
	_check("no save reads as empty", Save.read(path) == {})


## The files are up to date with their recipe, and all there the moment Sounds is.
func _sounds() -> void:
	Sounds.of(_world).free()
	var sounds := Sounds.of(_world)
	for sound in SoundParts.NAMES:
		var recipe := SoundParts.make(sound)
		var file := sounds._sounds.get(sound) as AudioStreamWAV
		if file == null:
			_check("sound %s is there" % sound, false)
			continue
		var player := file.instantiate_playback()
		player.start(0.0)
		# Godot's resampler is two samples late.
		var heard := player.mix_audio(AudioServer.get_mix_rate() / Synth.RATE, recipe.size() + 2)
		var peak := 0.0
		var wrong := 0.0
		var all := 0.0
		for i in mini(recipe.size(), heard.size() - 2):
			peak = maxf(peak, absf(heard[i + 2].x))
			wrong += (heard[i + 2].x - recipe[i]) ** 2
			all += recipe[i] ** 2
		var clean := 10.0 * log(all / maxf(wrong, 1e-9)) / log(10.0)
		_check("sound %s: %.2f s, peak %.2f, noise %.0f dB below it" % [sound, file.get_length(), peak, clean],
				clean > 10.0 and peak > 0.18 and peak < 1.0 and absf(file.get_length() - float(recipe.size()) / Synth.RATE) < 0.01)
	Sounds.play(_world, &"slice", Vector3.ZERO)
	_check("the very first sound plays", sounds._voices[0].stream == sounds._sounds[&"slice"])


## All eight real plants, cut twice, end up whole again after their own time.
func _all_regrow() -> void:
	var plants: Array[Plant] = []
	var longest := 0.0
	for id: StringName in PlantKinds.TABLE:
		var plant := Plant.new()
		plant.kind = PlantKinds.named(id)
		plant.position = Vector3(plants.size() * 2.0, 0, -20)
		_world.add_child(plant)
		plants.append(plant)
		longest = maxf(longest, plant.kind.regrow_seconds)
		for part: float in [0.6, 0.35]:
			var y := lerpf(0.0, plant.kind.bounds.end.y if plant.kind.up > 0.0 else plant.kind.bounds.position.y, part)
			plant.cut(Plane(Vector3(0.2, 1, 0).normalized(), plant.global_transform * Vector3(0, y, 0)), Vector3(4, 0, 0), 0)
			await _wait(0.1)
		_check("%s is cut" % id, plant.is_growing() and plant.stump.volume < plant.kind.data.volume * 0.95)
	_clear()
	var clock := 0.0
	# How long each still has to go.
	var grown: Dictionary[StringName, float] = {}
	var before: Dictionary[StringName, float] = {}
	for plant in plants:
		before[plant.kind.id] = plant._age
	while clock < longest + 3.0:
		await physics_frame
		await process_frame
		clock += TICK
		for plant in plants:
			if not plant.is_growing() and not grown.has(plant.kind.id):
				grown[plant.kind.id] = clock + before[plant.kind.id]
	for plant in plants:
		var id := plant.kind.id
		# A vine only grows what is missing.
		var due := plant.kind.regrow_seconds * (0.65 if plant.kind.steady else 1.0)
		_check("%s is whole again after %.0f s (its time is %.0f)" % [id, grown.get(id, -1.0), due],
				grown.has(id) and absf(grown[id] - due) < 1.0
				and plant._visual.mesh == plant.kind.mesh and plant._shoots.is_empty() and plant._collision.shape == plant.kind.shape)
		plant.free()


## Neighbours in the farm's beds do not run into each other.
func _fit_in_bed() -> void:
	var bed := Bed.new()
	var mound := bed.spots[1].x - bed.spots[0].x
	bed.free()
	for id: StringName in PlantKinds.TABLE:
		var kind := PlantKinds.named(id)
		var wide := kind.bounds.size.x * kind.bed_scale
		_check("%s is %.2f m wide in a bed, room for %.2f" % [id, wide, mound * Bed.FARM_SCALE], wide < mound * Bed.FARM_SCALE)


## Many pieces are drawn as one, in the right place, and go when they are taken away.
func _drawn_together() -> void:
	var kind := PlantKinds.named(&"crop_melon")
	for i in 40:
		var part := PieceManager.Part.new()
		PieceManager.make_loose(part, kind.data, 0.2)
		part.mesh = part.data.to_mesh(kind.material)
		_pieces.add_piece(part, kind, Transform3D(Basis.IDENTITY, Vector3(i % 8, 1.0, i / 8)))
	# The mesh of the batch is made on a thread too.
	var tries := 0
	while _pieces.pieces.any(func(p: LoosePiece) -> bool: return p.batch == null) and tries < 5000:
		tries += 1
		OS.delay_msec(1)
		await process_frame
	_check("40 pieces share one drawing", _pieces._batches.size() == 1 and _pieces._batches[0].live == 40)
	_check("and no longer draw themselves", _pieces.pieces.all(func(p: LoosePiece) -> bool: return not p._visual.visible))
	_pieces.recycle(_pieces.pieces[5])
	_check("one leaves", _pieces._batches[0].live == 39)
	_clear()
	await process_frame
	await process_frame
	_check("the drawing goes with the last piece", _pieces._batches.is_empty())


func _plant(at: Vector3, size := 1.0) -> Plant:
	var plant := Plant.new()
	# The stand-in, so the numbers do not depend on the artist's model.
	plant.kind = PlantKinds.named(&"mushroom_cap").duplicate()
	plant.kind.model = null
	plant.kind.mesh = Placeholder.mushroom()
	plant.kind.regrow_seconds = 2.5
	plant.scale = Vector3.ONE * size
	plant.position = at
	_world.add_child(plant)
	return plant


func _hanging() -> ArrayMesh:
	var c := Color.GREEN
	return Placeholder.lathe([[0.0, -1.5, c], [0.08, -1.4, c], [0.05, -0.8, c], [0.08, 0.0, c], [0.0, 0.0, c]], 12)


## Blade along -Z, moving along the path. `flat` turns the side of the blade forward.
func _swing(from: Vector3, to: Vector3, speed: float, flat: bool) -> void:
	_knife._on_taken(_player.right_hand)
	var lead := (to - from).normalized()
	var y := -lead if not flat else lead.cross(Vector3.BACK)
	var steps := ceili(from.distance_to(to) / speed / TICK)
	for i in steps + 1:
		_knife.global_transform = Transform3D(Basis(y.cross(Vector3.BACK), y, Vector3.BACK), from.lerp(to, float(i) / steps))
		await physics_frame
		_knife._on_held(_player.right_hand, TICK)
	await Cuts.finish(self)


func _wait(seconds: float) -> void:
	await Cuts.finish(self)
	for i in ceili(seconds / TICK):
		await physics_frame
		await process_frame


func _clear() -> void:
	for piece: LoosePiece in _pieces.pieces.duplicate():
		_pieces.recycle(piece)


func _check(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed = _failed or not ok
