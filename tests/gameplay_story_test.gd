extends SceneTree
## The whole course from a new game to gate 3 without a player: beds, light, gates, hearts and waves.
## At every step the save is written, read back and must give the same game.

const TICK := 1.0 / 72.0
const FILE := "user://story_test.json"

var _failed := false
var _world: World
var _story: Story
var _sky: FarmSky


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# The music goes by real time and this runs faster, so the story uses its own clock here.
	var music := root.get_node_or_null(^"Music")
	if music != null:
		music.free()
	DirAccess.remove_absolute(FILE)
	_world = load("res://scenes/world/world.tscn").instantiate()
	root.add_child(_world)
	_sky = FarmSky.new()
	root.add_child(_sky)
	var harvest := Harvest.new()
	root.add_child(harvest)
	_story = load("res://scenes/gameplay/story.tscn").instantiate()
	_story.save_path = FILE
	root.add_child(_story)
	while not _story.is_ready:
		await process_frame

	_check("a new game: one bed, all gates shut, all hearts dark  %s" % _shape(), _shape() == "beds 1, gates ----, hearts ...., awake 0, sky 0")
	var cap := _world.item(&"C3") as Plant
	_check("a sleeping plant is small", cap.is_asleep and absf(cap._visual.scale.x - 0.35) < 0.01)
	_check("and a cut only knocks", not cap.cut(Plane(Vector3.UP, cap.global_position + Vector3.UP * 0.2), Vector3(4, 0, 0), 5) and cap.stump == cap.kind.data)
	_check("the torch bulb in layer 3 is awake", not (_world.item(&"G6") as Plant).is_asleep)

	await _fill(0, false)
	_check("seed bed: the music waits before the light leaves  (held back %s, lines %d)" % [_story._held_back, _story._lines.size()], _story._held_back and _story._lines.is_empty())
	await _gate(0)
	_same("beds 2, gates o---, hearts r..., awake 0, sky 1")
	await _wave_one()
	_same("beds 2, gates o---, hearts a..., awake 10, sky 2")
	await _fill(1)
	await _seconds(12.0)
	_check("bed 1 brings the towers out", not (_world.item(&"T1") as Plant).is_asleep and not (_world.item(&"T3") as Plant).is_asleep)
	_same("beds 3, gates o---, hearts a..., awake 13, sky 3")
	await _fill(2)
	await _gate(1)
	_same("beds 4, gates oo--, hearts ar.., awake 13, sky 4")
	var before := _awake()
	await _wave_two()
	_check("wave 2 wakes its plants", _awake() > before + 6)
	_same("beds 4, gates oo--, hearts aa.., awake %d, sky 5" % _awake())
	await _fill(3)
	await _seconds(12.0)
	_check("bed 3 brings the spirals out", not (_world.item(&"S1") as Plant).is_asleep)
	await _fill(4)
	await _gate(2)
	_same("beds 6, gates ooo-, hearts aar., awake %d, sky 6" % _awake())
	await _wave_three()
	await _fill(5)
	await _seconds(15.0)
	_check("bed 5 brings the melons out", not (_world.item(&"I1") as Plant).is_asleep)
	await _fill(6)
	await _gate(3)
	_same("beds 7, gates oooo, hearts aaa., awake %d, sky 8" % _awake())
	await _finale()
	DirAccess.remove_absolute(FILE)
	quit(1 if _failed else 0)


func _pour(knot: int, ids: Array) -> void:
	var target := _story._finale.knots[knot]
	for i in Knot.SEEDS:
		var kind := PlantKinds.named(ids[i % ids.size()])
		_check_quiet("knot %d wants %s" % [knot + 1, kind.id], target.accepts(kind) == Knot.SEEDS - i)
		target.pour(kind)
	_check("knot %d is full, of mixed plants of its layer" % (knot + 1), target.is_full() and target.accepts(PlantKinds.named(ids[0])) == 0)


func _finale() -> void:
	var finale := _story._finale
	var crown := finale.crown
	_check("a knot takes only plants of its own layer", finale.knots[0].accepts(PlantKinds.named(&"crop_vine")) == 0 and finale.knots[1].accepts(PlantKinds.named(&"crop_vine")) == 10)
	_pour(0, [&"mushroom_cap", &"crop_glowbulb"])
	await _seconds(4.0)
	_check("four giant caps come up", ["C8", "C9", "C10", "C11"].all(func(id: String) -> bool: return not (_world.item(id) as Plant).is_asleep))
	_check("the music waits and the crown is still shut", _story._held_back and crown.heart.state == Heart.State.DARK)
	_same("beds 7, gates oooo, hearts aaa., awake %d, sky 8" % _awake())
	_pour(1, [&"mushroom_puff", &"crop_spiral"])
	await _seconds(4.0)
	_check("four long vines and two puffs come up", ["V7", "V8", "V9", "V10", "U7", "U8"].all(func(id: String) -> bool: return not (_world.item(id) as Plant).is_asleep))
	_pour(2, [&"crop_melon", &"crop_crystalroot"])
	await _seconds(3.0)
	_check("the light runs in", _story.wave.is_playing() and crown.heart.state == Heart.State.DARK)
	await _seconds(9.0)
	_check("the cave is dark and the crown can be held", crown.heart.state == Heart.State.READY
			and range(5).map(_story.wave.is_awake) == [true, false, false, false, false] and _world.awake(&"layer1") == 0.0)
	_same("beds 7, gates oooo, hearts aaar, awake %d, sky 8" % _awake())
	_check("dark after loading too", not _story.wave.is_awake(1) and _world.awake(&"layer2") == 0.0)

	_story.hearts[3].warmth = 0.99
	_story.start_wave(4)
	var bottom := crown.global_position.y
	var near := INF
	var far := -INF
	var woke := {}
	var opened := INF
	var sky := INF
	while _story.wave_now != 0:
		await process_frame
		var now := _story.beat_time()
		if crown.state == Crown.State.OPEN:
			opened = minf(opened, now)
		if _sky.stage == FarmSky.FINALE:
			sky = minf(sky, now)
		for i in range(1, 5):
			if _story.wave.is_awake(i) and not woke.has(i):
				woke[i] = snappedf(now, 0.1)
		if now > 6.0 and now < 19.0:
			var behind := -63.0 + (now - 4.8) * 63.0 / 14.4 - crown.global_position.y
			near = minf(near, behind)
			far = maxf(far, behind)
	_check("the crown opens %.2f s before the drop" % -opened, absf(opened + 1.2) < 0.1)
	_check("the crown follows the ring %.1f to %.1f m behind" % [near, far], near > 6.0 and far < 8.0)
	_check("the whole cave is awake: %s" % [woke], range(1, 5).all(_story.wave.is_awake))
	_check("the sky follows at beat %.1f" % (sky / 0.6), absf(sky / 0.6 - 36.0) < 0.5)
	await _seconds(5.0)
	_check("the crown stays %.1f m up, from %.1f" % [crown.global_position.y, bottom], crown.state == Crown.State.UP and absf(crown.global_position.y - Crown.TOP) < 0.01)
	_same("beds 7, gates oooo, hearts aaaa, awake %d, sky 9" % _awake())
	_check("the crown is up there after loading", absf(crown.global_position.y - Crown.TOP) < 0.01)


func _check_quiet(what: String, ok: bool) -> void:
	if not ok:
		_check(what, false)


## One letter for each gate and heart, and the numbers of beds that are out and cave plants awake.
func _shape() -> String:
	var gates := ""
	for gate in _world.gates:
		gates += "o" if gate.is_open else "-"
	var hearts := ""
	for heart in _story.hearts:
		hearts += {Heart.State.DARK: ".", Heart.State.READY: "r", Heart.State.FULL: "f", Heart.State.AWAKE: "a"}[heart.state]
	var out := 0
	for i in 7:
		out += int((_world.item("BED%d" % i) as Slider3D).is_out and _story.beds[i].is_open)
	return "beds %d, gates %s, hearts %s, awake %d, sky %d" % [out, gates, hearts, _awake(), _sky.stage]


func _awake() -> int:
	var sum := 0
	for lists: Dictionary in [_story._plants, _story._late]:
		for key in lists:
			sum += lists[key].filter(func(p: Plant) -> bool: return not p.is_asleep).size()
	return sum


## The game looks like `want`, and still does after saving and loading.
func _same(want: String) -> void:
	_check("now: %s" % _shape(), _shape() == want)
	_story.save()
	_story.restore(Save.read(FILE))
	_check("the same after loading", _shape() == want)


func _fill(bed: int, wait := true) -> void:
	var soil := _story.beds[bed]
	for id in soil.wants:
		for i in soil.seeds_needed:
			if soil.accepts(PlantKinds.named(id)) > 0:
				soil.pour(PlantKinds.named(id))
	_check("bed %d is full" % bed, soil.is_full())
	await _seconds(3.0 if not wait else 0.1)


func _gate(number: int) -> void:
	var time := 0.0
	while not _world.gates[number].is_open and time < 60.0:
		await _seconds(0.1)
		time += 0.1
	_check("gate %d opens after %.1f s" % [number, time], time < 40.0)
	await _seconds(4.0)


func _wave(number: int) -> void:
	_story.hearts[number - 1].warmth = 0.99
	_story.start_wave(number)
	var time := 0.0
	while _story.wave_now != 0 and time < 60.0:
		await _seconds(0.1)
		time += 0.1
	_check("wave %d ends after %.1f s" % [number, time], _story.waves_done == number)
	await _seconds(2.0)


## One cap a beat, in order, at the height of the front. No point brightens faster than half a second.
func _wave_one() -> void:
	var opened: Dictionary[StringName, float] = {}
	var heights: Array[float] = []
	_story.start_wave(1)
	var start := _story.beat_time()
	var last := start
	var backwards := false
	var asleep_until_drop := true
	var worst := 0.0
	while _story.wave_now != 0:
		await process_frame
		var now := _story.beat_time()
		backwards = backwards or now < last
		last = now
		for id: StringName in [&"C3", &"C4", &"C5", &"C6", &"C7"]:
			var cap := _world.item(id) as Plant
			if not cap.is_asleep and not opened.has(id):
				opened[id] = now
				heights.append(cap.global_position.y)
				asleep_until_drop = asleep_until_drop and now > 0.0
				# Where the light should be at this moment, from the clock alone.
				worst = maxf(worst, absf(cap.global_position.y - (_story.hearts[0].global_position.y - 1.3 + 4.0 * now)))
	_check("the gathering takes %.1f s" % -start, start <= -4.8 and start > -6.1 and not backwards and asleep_until_drop)
	var beats: Array[float] = []
	for id in opened:
		beats.append(snappedf(opened[id] / 0.6, 0.01))
	_check("one cap opens on each beat: %s" % [beats], beats.size() == 5 and range(5).all(func(i: int) -> bool: return absf(beats[i] - (i + 1)) < 0.06))
	_check("from the bottom up", range(4).all(func(i: int) -> bool: return heights[i] < heights[i + 1]))
	_check("the front is where the clock says, within %.2f m" % worst, worst < 0.3)
	var fastest := INF
	for number in [1, 2, 3, 4]:
		for leg in _story._legs(number):
			if leg.levels.x != leg.levels.y or leg.rim > 0.0:
				fastest = minf(fastest, _seconds_to_brighten(leg))
	_check("the quickest point takes %.4f s to brighten" % fastest, fastest > 0.495)
	await _seconds(2.0)


## Notes the moment, in beats after the drop, at which each of these wakes.
func _wakes(number: int, ids: Array) -> Array[float]:
	var out: Array[float] = []
	out.resize(ids.size())
	out.fill(INF)
	_story.hearts[number - 1].warmth = 0.99
	_story.start_wave(number)
	while _story.wave_now != 0:
		await process_frame
		for i in ids.size():
			var thing := _world.item(ids[i])
			var awake: bool = not (thing as Plant).is_asleep if thing is Plant else (thing as Slider3D).tint == Color.WHITE and _story.beat_time() > -5.5
			if awake and out[i] == INF:
				out[i] = snappedf(_story.beat_time() / 0.6, 0.1)
	_check("wave %d is over" % number, _story.waves_done == number)
	return out


func _wave_two() -> void:
	var beats := await _wakes(2, ["V1", "V2", "V3", "V4", "V5", "V6", "U1", "U2", "U3", "U4", "U5", "U6"])
	_check("one vine unrolls on beats 4, 6, 8, 10, 12 and 14: %s" % [beats.slice(0, 6)],
			range(6).all(func(i: int) -> bool: return absf(beats[i] - (4 + 2 * i)) < 0.35))
	var puffs := beats.slice(6)
	_check("the puffs run up the pillar round beat 9: %s" % [puffs], puffs[0] > 8.5 and puffs[5] < 11.0
			and range(5).all(func(i: int) -> bool: return puffs[i] <= puffs[i + 1]))
	await _seconds(2.0)


func _wave_three() -> void:
	var beats := await _wakes(3, ["X5", "X4", "X3", "X2", "X1", "J4", "J7", "J2", "J3"])
	_check("light steps and crystals catch the light on its way down, before the drop: %s" % [beats],
			beats.all(func(b: float) -> bool: return b > -6.5 and b < -0.9)
			and range(4).all(func(i: int) -> bool: return beats[i] < beats[i + 1]))
	_check("the steps stay out after it", (_world.item(&"X1") as Slider3D).is_out)
	await _seconds(2.0)


## How long the edge of a front needs to go over one point, from the sums in toon.gdshaderinc.
func _seconds_to_brighten(leg: WakeWave.Leg) -> float:
	var from := INF
	var to := -INF
	for i in range(-2000, 2000):
		var time := leg.start + i * 0.002
		var x := (leg.front(time) - 0.0) / leg.width()
		var level := smoothstep(-0.5, 0.5, x)
		if level > 0.0 and level < 1.0:
			from = minf(from, time)
			to = maxf(to, time)
	return to - from + 0.004


func _seconds(seconds: float) -> void:
	for i in ceili(seconds / TICK):
		await physics_frame
		await process_frame


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	_failed = _failed or not ok
