class_name Story
extends Node3D
## The course of the game. A full bed sends light down a root and opens the next gate, or wakes a new
## plant. Behind each gate waits a heart, and a hand on it starts the wave that wakes its layer.
## How far the game is follows from two things only: the seeds in the beds and the number of waves done.

signal bed_filled(bed: int)
signal gate_opened(gate: int)
signal wave_started(wave: int)
signal wave_done(wave: int)

## In the order they are filled. `gate` opens when it is full, or `wakes` is the plant that comes up.
const BEDS: Array[Dictionary] = [
	{"wants": [&"mushroom_cap"], "gate": 0, "sky": FarmSky.SEED_BED},
	{"wants": [&"mushroom_cap", &"mushroom_cap", &"crop_glowbulb"], "wakes": &"mushroom_tower", "sky": FarmSky.BED_1},
	{"wants": [&"mushroom_tower", &"mushroom_tower", &"crop_glowbulb"], "gate": 1, "sky": FarmSky.BED_2},
	{"wants": [&"crop_vine", &"crop_vine", &"mushroom_puff"], "wakes": &"crop_spiral", "sky": FarmSky.WAVE_2_BED_3},
	{"wants": [&"crop_spiral", &"crop_spiral", &"mushroom_puff"], "gate": 2, "sky": FarmSky.BED_4},
	{"wants": [&"crop_crystalroot", &"crop_crystalroot", &"crop_crystalroot"], "wakes": &"crop_melon", "sky": FarmSky.WAVE_3_BED_5},
	{"wants": [&"crop_melon", &"crop_melon", &"crop_crystalroot"], "gate": 3, "sky": FarmSky.BED_6},
]
const FIRST_SEEDS := 4
const LAYERS: Array[StringName] = [&"farm", &"layer1", &"layer2", &"layer3", &"root"]
## The farm after each wave.
const WAVE_SKY: Array[int] = [FarmSky.START, FarmSky.WAVE_1, FarmSky.WAVE_2_BED_3, FarmSky.WAVE_3_BED_5, FarmSky.FINALE]
## When the sky follows a drop, and how long it takes.
const SKY_AT: Array[float] = [0.0, 0.0, 0.0, 0.0, 21.6]
const SKY_SECONDS: Array[float] = [0.0, 9.0, 9.0, 9.0, 4.8]
## Gathering before each drop, seconds. The music keeps the same times.
const BUILD: Array[float] = [0.0, 4.8, 9.6, 6.0, 4.8]
## What both hands feel, for each wave: [seconds after the drop, strength, seconds].
const HITS: Array[Array] = [[], [[0.0, 0.8, 0.12]], [[0.0, 1.0, 0.15], [9.6, 0.5, 0.6]], [[0.0, 1.0, 0.2], [1.2, 0.6, 0.4]],
	[[0.0, 1.0, 0.25], [9.8, 0.5, 0.6], [14.6, 0.5, 0.6], [19.2, 1.0, 0.3]]]
## Beds that add something to the music.
const MUSIC_PARTS: Dictionary[int, StringName] = {1: &"echo", 3: &"hat"}
const BEAT := 0.6
## The bright edge of waves 2 to 4. Deeper than the lamps of the layers: pale light looks grey on dark stone.
const AROUND_COLORS: Array[Color] = [Color("#00f5cc"), Color("#5cff1f"), Color("#00f5cc")]
const FALL_COLORS: Array[Color] = [Color("#8a3cff"), Color("#4f7dff")]
const GOLD_COLORS: Array[Color] = [Color("#ffb52e"), Color("#ff7a2f"), Color("#ff3d8a")]
const RISE_COLORS: Array[Color] = [Color("#a46bff"), Color("#7a2fff"), Color("#00b8ff"), Color("#00f5cc"), Color("#8dff3a"), Color("#ffc02e"), Color("#ff8a1f")]
## This one always glows: the torch in the dark.
const NEVER_SLEEPS: Array[StringName] = [&"G6"]

## The ring climbs from the ceiling of the root chamber to the grass, from beat 8 to beat 32 of wave 4.
const RING_LEAVES := 4.8
const RING_OUT := 19.2
## The crown sets off a little early, so that it follows the ring by about 7 m once it is up to speed.
const CROWN_LEAVES := 4.4
const CROWN_OPENS := -1.2
## The last breath in runs down the whole cave at this speed.
const GATHER_SPEED := 9.6

const GROW := 2.4
const FOLD := 4.8
const HEARTBEAT := 1.2
## The light waits this far above a gate, until the player is this near.
const WAIT_ABOVE := 3.0
const NEAR_GATE := 12.0
const SAVE_EVERY := 20.0
## If nothing happens for this long, the next thing to do stirs once.
const QUIET_SECONDS := 60.0
## Going this far counts as doing something.
const MOVED := 1.5
## The mushroom with the knife, the beds of your own, and the note runs' areas.
const FIRST_PLANT := &"C1"
const HOLLOWS: Array[StringName] = [&"HO1", &"HO2"]
const CHIME_BED := 5
const TUG_BED := 6
## How long the light steps stay out before and after wave 3. This bed brings them out for good.
const STEPS_STAY: Array[float] = [25.0, 40.0]
const STEPS_BED := 5

@export var save_path := Save.PATH
## Off for tests and pictures that must not touch the player's save.
@export var saves := true

var beds: Array[Bed] = []
var hearts: Array[Heart] = []
var waves_done := 0
var wave := WakeWave.new()
## The wave that runs now, or 0.
var wave_now := 0
var is_ready := false

var _world: World
var _sky: FarmSky
var _harvest: Harvest
var _lines: Dictionary[int, RootLine] = {}
## Waits at a gate for the player: the number of the bed that sent it.
var _waiting_line := -1
## Plants of each area that open with the wave, and those that wait for a bed.
var _plants: Dictionary[StringName, Array] = {}
var _late: Dictionary[StringName, Array] = {}
var _time := 0.0
var _drop_at := 0.0
var _next_beat := 0.0
var _held_back := false
var _save_in := SAVE_EVERY
var _saved := ""
var _palm: Node3D
var _next_rumble := 0.0
var _hits: Array = []
var _dropped := true
var _trembled := 0
var _notes := 0
var _specks: CPUParticles3D
var _steps: LightSteps
var _finale: Finale
var _moths: Moths
var _runs: NoteRuns
var _hollows: Array[Hollow] = []
var _knife: Knife
var _quiet := 0.0
var _last_place := Vector3.ZERO
## What still happens in this wave: [seconds after the drop, Callable].
var _events: Array[Array] = []


func _ready() -> void:
	add_to_group(&"story")
	add_child(wave)
	wave.passed.connect(_on_front_passed)
	wave.finished.connect(_on_wave_finished)
	set_process(false)
	_find_world.call_deferred()


func _find_world() -> void:
	# Now, so that the first cut is not silent and nothing is loaded while somebody plays.
	Sounds.of(self)
	_world = get_tree().get_first_node_in_group(&"world")
	if _world == null:
		return
	if not _world.is_built:
		await _world.built
	_sky = _find(&"FarmSky") as FarmSky
	_harvest = get_tree().get_first_node_in_group(Harvest.GROUP)
	_make_beds()
	_make_hearts()
	_sort_plants()
	_steps = LightSteps.new(_world.light_steps)
	add_child(_steps)
	_finale = Finale.new(_world)
	add_child(_finale)
	_finale.knot_filled.connect(_on_knot_filled)
	_finale.crown.arrived.connect(save)
	hearts.append(_finale.crown.heart)
	hearts[3].color = _colors(LAYERS[4])[0]
	hearts[3].filled.connect(_on_heart_filled.bind(4))
	_world.entered.connect(func(area: StringName) -> void:
		if _music() != null:
			_music().call(&"set_area", area))
	_make_secrets()
	if _music() != null:
		_music().connect(&"beat", func(n: int) -> void:
			if _held_back:
				_heartbeat()
			else:
				_farm_beat(n))
	restore(Save.read(save_path) if saves else {})
	is_ready = true
	set_process(true)


## The sky has no group of its own, so it is looked for once.
func _find(type: StringName) -> Node:
	var found := get_tree().root.find_children("*", type, true, false)
	return found[0] if not found.is_empty() else null


# --- Setting up ---

func _make_beds() -> void:
	for i in BEDS.size():
		var place := _world.item("BED%d" % i)
		var bed := Bed.new()
		bed.name = "Soil"
		bed.wants.assign(BEDS[i].wants)
		bed.is_open = false
		bed.draws_itself = false
		if i == 0:
			bed.seeds_needed = FIRST_SEEDS
			bed.spots = [bed.spots[1]]
		else:
			bed.scale = Vector3.ONE * Bed.FARM_SCALE
		bed.rim_color = _rim_color(i)
		place.add_child(bed)
		bed.paint.set_shader_parameter(&"sleeps", 0)
		var visual := place.get_node_or_null(^"Visual") as MeshInstance3D
		if visual != null:
			visual.material_override = bed.paint
		bed.spot_filled.connect(func(_spot: int) -> void: save())
		bed.filled.connect(_on_bed_filled.bind(i))
		beds.append(bed)


## The colour of the layer its plants come from.
func _rim_color(bed: int) -> Color:
	return _colors(LAYERS[1 + maxi(bed - 1, 0) / 2])[0]


func _colors(area: StringName) -> Array[Color]:
	var out: Array[Color] = []
	for hex: String in (Layout.area(area).colors as Array) + (Layout.area(area).accents as Array):
		out.append(Color(hex))
	return out


func _make_hearts() -> void:
	for i in range(1, 4):
		var heart := Heart.new()
		heart.color = _colors(LAYERS[i])[0]
		_world.item("HEART%d" % i).add_child(heart)
		heart.filled.connect(_on_heart_filled.bind(i))
		hearts.append(heart)


func _sort_plants() -> void:
	var late: Array[StringName] = []
	for row in BEDS:
		if row.has("wakes"):
			late.append(row.wakes)
	for area in LAYERS:
		_plants[area] = []
		if area == &"farm":
			continue
		for row in Layout.items(area):
			var plant := _world.item(row.id) as Plant
			if plant == null or NEVER_SLEEPS.has(row.id):
				continue
			if area != &"root" and late.has(StringName(row.model)):
				_late.get_or_add(StringName(row.model), []).append(plant)
			else:
				_plants[area].append(plant)


func _make_secrets() -> void:
	_moths = Moths.new(_world)
	_moths.found.connect(func(_count: int) -> void: save())
	_moths.night_changed.connect(func(on: bool) -> void:
		if _sky != null:
			_sky.set_night(on)
		save())
	_runs = NoteRuns.new(_world)
	_runs.finished.connect(func(_run: int) -> void: save())
	add_child(_moths)
	add_child(_runs)
	for id in HOLLOWS:
		var hollow := Hollow.new()
		_world.item(id).add_child(hollow)
		hollow.changed.connect(save)
		_hollows.append(hollow)
	_knife = _find(&"Knife") as Knife
	if _knife != null:
		_knife.pulled_out.connect(save)
	if _harvest != null:
		_harvest.collected.connect(func(_kind: PlantKind, _total: int) -> void: _quiet = 0.0)
		_harvest.poured.connect(func(_kind: PlantKind, _target: Node3D) -> void: _quiet = 0.0)


## Which note runs are there: each with its layer, and the farm's after bed 1.
func _open_runs() -> Array[bool]:
	return [waves_done >= 1, waves_done >= 2, waves_done >= 3, beds[1].is_full()]


# --- Saving ---

func state() -> Dictionary:
	var seeds := []
	for bed in beds:
		seeds.append(bed.get_seeds())
	return {"beds": seeds, "waves": waves_done, "knots": _finale.seeds(), "crown": waves_done >= 4 and _finale.crown.state >= Crown.State.RIDING,
			"moths": _moths.state(), "night": _moths.is_night, "runs": _runs.state(), "hollows": _hollows.map(func(h: Hollow) -> Array: return h.state()),
			"knife": _knife == null or not _knife.is_standing(), "carried": _harvest.counts if _harvest != null else {}}


## Puts everything where a save says, at once. An empty one starts a new game. A gate whose bed is full
## stands open and its heart is ready, so no wave is ever lost. The crown only counts as up once wave 4 is
## over: before that it has to be held again, and nobody could reach it up there.
func restore(from: Dictionary) -> void:
	waves_done = clampi(int(from.get("waves", 0)), 0, 4)
	wave.set_awake(0)
	wave_now = 0
	_events.clear()
	_waiting_line = -1
	for line: RootLine in _lines.values():
		line.queue_free()
	_lines.clear()
	var seeds: Array = from.get("beds", [])
	for i in beds.size():
		beds[i].set_seeds(seeds[i] if i < seeds.size() else [0, 0, 0])
	if _harvest != null:
		_harvest.set_counts(from.get("carried", {}))
	for gate in _world.gates:
		if gate != null:
			gate.close()
	for i in beds.size():
		var full := beds[i].is_full()
		if full and BEDS[i].has("gate"):
			_world.gates[BEDS[i].gate].open(0.0)
		var out := i == 0 or beds[i - 1].is_full()
		beds[i].is_open = out
		if i > 0:
			var slider: Slider3D = _world.item("BED%d" % i)
			if out:
				slider.slide_out(0.0)
			else:
				slider.slide_in(0.0)
	_finale.restore(from.get("knots", []), _world.gates[3].is_open, waves_done >= 4, waves_done >= 4 and bool(from.get("crown", false)))
	var awake := 0
	for i in range(1, LAYERS.size()):
		# With all knots full the cave has breathed in and waits in the dark.
		var on := i <= waves_done and not _is_gathered()
		_world.set_awake(LAYERS[i], 1.0 if on else 0.0)
		awake |= int(on) << i
		if i < 4:
			for plant: Plant in _plants[LAYERS[i]]:
				_set_plant(plant, i <= waves_done)
	wave.set_awake(awake)
	for i in BEDS.size():
		if BEDS[i].has("wakes"):
			for plant: Plant in _late.get(BEDS[i].wakes, []):
				_set_plant(plant, beds[i].is_full())
	for i in hearts.size():
		hearts[i].strength = 1.0
		hearts[i].set_state(_heart_state(i + 1))
	_held_back = _is_held_back()
	if _sky != null:
		_sky.set_stage(_sky_stage(), 0.0)
	var music := _music()
	if music != null:
		music.call(&"set_parts_for", waves_done)
		for i: int in MUSIC_PARTS:
			if beds[i].is_full():
				music.call(&"set_part", MUSIC_PARTS[i], 1.0, 0.0)
		if _held_back:
			music.call(&"set_held_back")
			music.call(&"set_knots", 0 if _is_gathered() else _finale.count())
	_moths.restore(from.get("moths", []), bool(from.get("night", false)))
	if _sky != null and _sky.is_night != _moths.is_night:
		_sky.set_night(_moths.is_night, 0.0)
	_runs.restore(from.get("runs", []), _open_runs())
	_show_hollows(from.get("hollows", []), 0.0)
	if _knife != null:
		if bool(from.get("knife", false)):
			_knife.set_free()
		else:
			_knife.stand_in(_world.item(FIRST_PLANT) as Plant, _world.item(&"START").global_position)
	_quiet = 0.0
	_steps.stay = STEPS_STAY[1 if waves_done >= 3 else 0]
	_steps.reset(beds[STEPS_BED].is_full())
	_breathe(waves_done)
	_saved = JSON.stringify(state())
	_draw_lines_later()


func _set_plant(plant: Plant, awake: bool) -> void:
	if awake:
		plant.show_awake()
	else:
		plant.sleep()


## Roots of full beds, once physics knows where the gates hang.
func _draw_lines_later() -> void:
	# Beds that fill from now on send their own light.
	var full := range(beds.size()).filter(func(i: int) -> bool: return beds[i].is_full())
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i: int in full:
		if beds[i].is_full() and not _lines.has(i):
			_lay(i).show_lit()
	_finale.show_veins()


func save() -> void:
	if not saves or not is_ready:
		return
	_save_in = SAVE_EVERY
	var text := JSON.stringify(state())
	if text != _saved and Save.write(state(), save_path) == OK:
		_saved = text


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		save()


func _show_hollows(saved: Array, seconds: float) -> void:
	for i in _hollows.size():
		var slider: Slider3D = _world.item(HOLLOWS[i])
		if waves_done >= 4 and not slider.is_out:
			slider.slide_out(seconds)
		elif waves_done < 4:
			slider.slide_in(0.0)
		_hollows[i].restore(saved[i] if i < saved.size() else [], waves_done >= 4)


# --- Where the game is ---

func _gate_of_layer(layer: int) -> int:
	return layer - 1


func _bed_of_gate(gate: int) -> int:
	return gate * 2


func _heart_state(layer: int) -> Heart.State:
	if layer <= waves_done:
		return Heart.State.AWAKE
	if layer == 4:
		return Heart.State.READY if _is_gathered() else Heart.State.DARK
	var open := beds[_bed_of_gate(_gate_of_layer(layer))].is_full()
	return Heart.State.READY if open and layer == waves_done + 1 else Heart.State.DARK


## The music waits from a full gate bed until the heart behind the gate is held.
func _is_held_back() -> bool:
	if waves_done == 3:
		return _finale.count() > 0
	return waves_done < 3 and beds[_bed_of_gate(waves_done)].is_full()


## All light of the cave is in the crown.
func _is_gathered() -> bool:
	return waves_done == 3 and _finale.count() == _finale.knots.size()


func _sky_stage() -> int:
	var stage := WAVE_SKY[waves_done]
	for i in beds.size():
		if beds[i].is_full():
			stage = maxi(stage, BEDS[i].sky)
	return stage


# --- Beds, pulse and gates ---

func _on_bed_filled(bed: int) -> void:
	bed_filled.emit(bed)
	save()
	if _sky != null:
		_sky.set_stage(_sky_stage(), 6.0)
	if MUSIC_PARTS.has(bed) and _music() != null:
		_music().call(&"set_part", MUSIC_PARTS[bed], 1.0, 2.0)
	var opens: bool = BEDS[bed].has("gate")
	_runs.set_open(_open_runs())
	_after(GROW, func() -> void:
		if bed > 0:
			_raise_bed(bed + 1)
		if not opens:
			_send_light(bed)
		elif BEDS[bed].gate < 3:
			_hold_back()
			_after(FOLD, _send_light.bind(bed))
		else:
			_after(FOLD, _send_light.bind(bed)))


func _raise_bed(bed: int) -> void:
	if bed >= beds.size():
		return
	(_world.item("BED%d" % bed) as Slider3D).slide_out(2.4)
	Sounds.play(self, &"stone", beds[bed].global_position, 1.4, -6.0)
	beds[bed].is_open = true
	if _harvest != null:
		_harvest.check_rings()


func _hold_back() -> void:
	_held_back = true
	_next_beat = _time + FOLD
	if _music() != null:
		_music().call(&"hold_back")


func _lay(bed: int) -> RootLine:
	var line := RootLine.new()
	line.color = _rim_color(bed)
	add_child(line)
	var bottom := 1000.0
	if BEDS[bed].has("gate"):
		if BEDS[bed].gate > 0:
			bottom = _gate_middle(BEDS[bed].gate).y + WAIT_ABOVE
	else:
		for plant: Plant in _late[BEDS[bed].wakes]:
			bottom = minf(bottom, plant.global_position.y)
	line.lay(beds[bed].global_position, _world.gates[0].reach(), bottom)
	_lines[bed] = line
	return line


func _gate_middle(gate: int) -> Vector3:
	var sum := Vector3.ZERO
	for petal in _world.gates[gate].petals:
		sum += petal.global_position
	return sum / _world.gates[gate].petals.size()


func _send_light(bed: int) -> void:
	var line := _lay(bed)
	if BEDS[bed].has("gate"):
		line.stays = true
		line.arrived.connect(func() -> void: _waiting_line = bed)
	else:
		var left: Array = _late[BEDS[bed].wakes].duplicate()
		var note := [0]
		line.passed_height.connect(func(y: float) -> void:
			for plant: Plant in left.duplicate():
				if plant.global_position.y >= y - 0.5:
					left.erase(plant)
					plant.wake(note[0])
					note[0] += 1)
		if bed == STEPS_BED:
			line.arrived.connect(_steps.come_out_for_good)
	line.run()


func _open_gate(bed: int) -> void:
	var gate: int = BEDS[bed].gate
	_waiting_line = -1
	_lines[bed].sink()
	_world.gates[gate].open(2.4)
	Sounds.play(self, &"stone", _gate_middle(gate), 1.0, 4.0, false)
	if gate == 0:
		_raise_bed(1)
	if gate < hearts.size():
		hearts[gate].set_state(_heart_state(gate + 1))
	if gate == 3:
		_breathe(waves_done)
		_finale.open_knots()
		if _harvest != null:
			_harvest.check_rings()
	gate_opened.emit(gate)
	save()


## The warm air reaches down to the deepest layer that is awake. Once gate 3 is open it goes on down to the
## bud, but not while the crown waits to be held: nobody is blown off it before it leaves with them.
func _breathe(layers: int) -> void:
	var breath := get_tree().get_first_node_in_group(&"breath")
	if breath == null:
		return
	if layers > 0:
		breath.call(&"set_reach", float(Layout.area(LAYERS[layers]).bottom) - (5.5 if layers == 3 and _world.gates[3].is_open and not _is_gathered() else 0.0))
	if layers == 4:
		breath.set(&"root_radius", 8.0)
		breath.set(&"top", 11.0)
	breath.call(&"set_awake", layers > 0)


# --- The knots ---

func _on_knot_filled(count: int) -> void:
	save()
	if not _held_back:
		_hold_back()
	if _music() != null:
		_music().call(&"set_knots", count)
	if _is_gathered():
		_breathe(3)
		_after(GROW, _gather)


## The last breath in: all light runs down to the crown, and behind it the cave goes back to sleep.
func _gather() -> void:
	var depth := -_finale.crown.global_position.y
	var leg := _leg(WakeWave.DOWN, Vector3.ZERO, 0.0, GATHER_SPEED, depth, WakeWave.bits([1, 2, 3]), 0, Vector2(WakeWave.AWAKE, WakeWave.ASLEEP), 1.0)
	leg.colors = RISE_COLORS.duplicate()
	leg.colors.reverse()
	var start := _time
	wave.play([leg], func() -> float: return _time - start)
	if _music() != null:
		_after(depth / GATHER_SPEED, func() -> void: _music().call(&"set_knots", 0))


# --- Hearts and waves ---

func _on_heart_filled(hand: Node3D, layer: int) -> void:
	start_wave(layer, hand)


## Seconds since the drop, negative before it.
func beat_time() -> float:
	var music := _music()
	return music.call(&"beat_time") if music != null else _time - _drop_at


func start_wave(number: int, hand: Node3D = null) -> void:
	if wave_now != 0:
		return
	wave_now = number
	_palm = hand
	_dropped = false
	_hits = HITS[number].duplicate()
	_trembled = 0
	_notes = 0
	if number == 3:
		_steps.come_out_dark(20.0)
	# The gathering starts on the next heartbeat.
	_drop_at = _time + fposmod(_next_beat - _time, HEARTBEAT) + BUILD[number]
	if _music() != null:
		_music().call(&"drop", number)
	_events.clear()
	if number == 4:
		_finale.light_veins(BUILD[4] + CROWN_OPENS + maxf(-beat_time() - BUILD[4], 0.0))
		_events.append([CROWN_OPENS, _finale.crown.open.bind(-CROWN_OPENS)])
		_events.append([0.0, _finale.wake])
		_events.append([CROWN_LEAVES, func() -> void:
			_finale.crown.leave()
			_breathe(4)])
	if _sky != null:
		_events.append([SKY_AT[number], func() -> void: _sky.set_stage(maxi(_sky_stage(), WAVE_SKY[number]), SKY_SECONDS[number])])
	hearts[number - 1].set_state(Heart.State.FULL)
	_gather_specks(hearts[number - 1])
	if number < 4:
		_breathe(number)
	wave.play(_legs(number), beat_time)
	wave_started.emit(number)


## The ways of the light, GAME_PLAN 3.5 to 3.7 and 8.4.
func _legs(number: int) -> Array[WakeWave.Leg]:
	var area := Layout.area(LAYERS[number])
	var top := float(area.top)
	var bottom := float(area.bottom)
	var heart := hearts[number - 1].global_position
	var plants: Array[Node3D] = []
	plants.assign(_plants[LAYERS[number]])
	for kind in _late:
		for plant: Plant in _late[kind]:
			if World.area_of(plant.global_position.y) == LAYERS[number]:
				plants.append(plant)
	var mine := 1 << number
	var out: Array[WakeWave.Leg] = []
	match number:
		1:
			out.append(_leg(WakeWave.DOWN, Vector3(0, top, 0), -BUILD[1], (top - heart.y) / 2.4, top - heart.y, mine, 0, Vector2(WakeWave.ASLEEP, WakeWave.DIMMED), 0.0))
			# From under the heart, so the first cap opens on beat 1.
			var from := heart.y - 1.3
			out.append(_leg(WakeWave.UP, Vector3(0, from, 0), 0.0, 4.0, top - from, mine, 0, Vector2(WakeWave.DIMMED, WakeWave.AWAKE), 1.0, plants))
			out.append(_leg(WakeWave.BALL, Vector3.ZERO, (top - from) / 4.0 + 0.4, 7.5, 21.0, 0, 1, Vector2.ONE * 2.0, 0.7))
		2:
			out.append(_leg(WakeWave.DOWN, Vector3(0, top, 0), -2.4, (top - bottom) / 1.2, top - bottom, mine, 0, Vector2(WakeWave.ASLEEP, WakeWave.DIMMED), 0.0))
			out.append(_leg(WakeWave.AROUND, Vector3(0, 290.0, 0), 0.0, 22.5 / 0.6, 360.0, mine, 0, Vector2(WakeWave.DIMMED, WakeWave.AWAKE), 1.0, plants))
			out.append(_leg(WakeWave.UP, Vector3(0, top - 1.0, 0), 9.6, 8.75, -top + 1.0, 0, 2, Vector2.ONE * 2.0, 1.0, _caps(LAYERS[1])))
		3:
			out.append(_leg(WakeWave.DOWN, Vector3(0, heart.y, 0), -3.6, 5.0, heart.y - bottom, mine, 0, Vector2(WakeWave.DIMMED + 0.6, WakeWave.ASLEEP + 0.4), 1.0, _stars()))
			out.append(_leg(WakeWave.UP, Vector3(0, bottom, 0), 0.0, 10.0, -bottom, mine, 6, Vector2(WakeWave.ASLEEP + 0.4, WakeWave.AWAKE), 1.0, plants))
			out.append(_leg(WakeWave.BALL, Vector3.ZERO, -bottom / 10.0 + 0.2, 10.0, 21.0, 0, 1, Vector2.ONE * 2.0, 0.7))
		4:
			var ceiling := top - bottom - 1.0
			var wall := _chamber_radius()
			var end := wall * 2.0 + ceiling - _world.gates[3].reach()
			# Over early enough that the ring in the shaft takes over without a jump.
			out.append(_leg(WakeWave.FLOOR, Vector3(wall, bottom, ceiling), 0.0, end / (RING_LEAVES - 0.7), end, mine, 0, Vector2(WakeWave.ASLEEP, WakeWave.AWAKE), 1.0, plants))
			var above: Array[Node3D] = []
			for i in range(1, 4):
				above.append_array(_plants[LAYERS[i]])
			out.append(_leg(WakeWave.UP, Vector3(0, top - 1.0, 0), RING_LEAVES, (1.0 - top) / (RING_OUT - RING_LEAVES), 1.0 - top, WakeWave.bits([1, 2, 3]), 0, Vector2(WakeWave.ASLEEP, WakeWave.AWAKE), 1.0, above))
			out.append(_leg(WakeWave.BALL, Vector3.ZERO, RING_OUT, 7.5, 21.0, 0, 1, Vector2.ONE * 2.0, 1.0))
	for leg in out:
		leg.colors = _colors(LAYERS[number])
	if number == 2:
		out[1].colors = AROUND_COLORS
	elif number == 3:
		out[0].colors = FALL_COLORS
		# On its way up through everything it takes the colour of each layer.
		out[1].colors = RISE_COLORS
	elif number == 4:
		out[0].colors = GOLD_COLORS
		out[1].colors = RISE_COLORS
		out[2].colors = GOLD_COLORS.slice(0, 2)
	return out


## From the middle to the wall of the root chamber: half the width of its floor.
func _chamber_radius() -> float:
	for row in Layout.items(LAYERS[4]):
		if row.wide > 0.0:
			return row.wide * 0.5
	return 12.0


func _caps(area: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	out.assign(_of_kind(area, &"mushroom_cap"))
	return out


## What catches the light that falls down layer 3.
func _stars() -> Array[Node3D]:
	var out: Array[Node3D] = []
	out.assign(_of_kind(LAYERS[3], &"crop_crystalroot"))
	out.append_array(_world.light_steps)
	return out


func _leg(shape: int, origin: Vector3, start: float, speed: float, length: float, moving: int, crossed: int, levels: Vector2, rim: float, things: Array[Node3D] = []) -> WakeWave.Leg:
	var leg := WakeWave.Leg.new()
	leg.shape = shape
	leg.origin = origin
	leg.start = start
	leg.speed = speed
	leg.length = length
	leg.moving = moving
	leg.crossed = crossed
	leg.levels = levels
	leg.rim = rim
	leg.things = things
	return leg


func _on_front_passed(node: Node3D, _leg_number: int) -> void:
	if node is Slider3D:
		_steps.catch_light(node, 12 - _notes)
		_notes += 1
		return
	var plant := node as Plant
	if plant == null:
		return
	if not plant.is_asleep:
		# A later leg crosses a layer that is awake: it only nods.
		plant.squash(0.25)
		return
	# New plants of this layer only stir. A bed brings them out.
	if _late.get(plant.kind.id, []).has(plant):
		plant.twitch()
	elif plant.kind.id == &"mushroom_cap":
		plant.wake(_notes)
		_notes += 1
	elif plant.kind.id == &"crop_vine":
		# Deep strings, a scale going up.
		plant.wake(_notes - 10)
		_notes += 1
	elif plant.kind.id == &"mushroom_puff":
		# They stand above each other, so the run goes up from the floor.
		var area := Layout.area(LAYERS[wave_now])
		var up := inverse_lerp(area.bottom, area.top, plant.global_position.y)
		_after(up * BEAT * 1.5, plant.wake.bind(5 + int(up * 8.0)))
	elif plant.kind.id == &"crop_crystalroot":
		plant.wake(12 - _notes)
		_notes += 1
	else:
		plant.wake(_notes + 5)


func _on_wave_finished() -> void:
	if wave_now == 0:
		# The cave has breathed in. Now the crown can be held.
		hearts[3].set_state(_heart_state(4))
		return
	waves_done = wave_now
	wave_now = 0
	_held_back = false
	hearts[waves_done - 1].set_state(Heart.State.AWAKE)
	_runs.set_open(_open_runs())
	if waves_done == 4:
		_show_hollows([], 2.4)
	_world.set_awake(LAYERS[waves_done], 1.0)
	_steps.stay = STEPS_STAY[1 if waves_done >= 3 else 0]
	if _specks != null:
		_specks.emitting = false
	save()
	wave_done.emit(waves_done)


## The heart draws the last light in: specks drift to it from all around.
func _gather_specks(heart: Heart) -> void:
	if _specks == null:
		_specks = CPUParticles3D.new()
		var speck := SphereMesh.new()
		speck.radius = 0.012
		speck.height = 0.024
		speck.radial_segments = 6
		speck.rings = 3
		var shine := StandardMaterial3D.new()
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shine.disable_fog = true
		speck.material = shine
		_specks.mesh = speck
		_specks.amount = 60
		_specks.lifetime = 1.6
		_specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
		_specks.emission_sphere_radius = 2.6
		_specks.gravity = Vector3.ZERO
		_specks.radial_accel_min = -2.2
		_specks.radial_accel_max = -1.8
		_specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_specks)
	((_specks.mesh as SphereMesh).material as StandardMaterial3D).albedo_color = heart.color.lightened(0.5)
	_specks.global_position = heart.global_position
	_specks.emitting = true


# --- Every frame ---

func _process(delta: float) -> void:
	_time += delta
	if _held_back and _music() == null and _time >= _next_beat and (wave_now == 0 or beat_time() < -BUILD[wave_now]):
		_next_beat = maxf(_next_beat + HEARTBEAT, _time)
		_heartbeat()
	if _waiting_line >= 0 and _is_near(_gate_middle(BEDS[_waiting_line].gate)):
		_open_gate(_waiting_line)
	if wave.is_playing():
		for i in range(1, LAYERS.size()):
			_world.set_awake(LAYERS[i], wave.brightness(1 << i))
	if wave_now != 0:
		_follow_wave(delta)
	_watch(delta)
	_save_in -= delta
	if _save_in <= 0.0:
		save()


## When the player does nothing for a minute, the next thing to do stirs once, softly.
func _watch(delta: float) -> void:
	var player := PlantAbility.find_player(self)
	if player == null:
		return
	_quiet += delta
	if player.global_position.distance_to(_last_place) > MOVED:
		_last_place = player.global_position
		_quiet = 0.0
	if _quiet > QUIET_SECONDS and wave_now == 0:
		_quiet = 0.0
		hint()


func hint() -> void:
	if _knife != null and _knife.is_standing():
		_knife.glint()
		return
	for heart in hearts:
		if heart.state == Heart.State.READY:
			heart.beat()
			return
	for bed in beds:
		if bed.is_open and not bed.is_full():
			bed.nudge()
			return
	for knot in _finale.knots:
		if knot.is_open and not knot.is_full():
			knot.beat()
			return


## The farm keeps the beat: the mill creaks, the crystalroots chime in the wind, the melons tug.
func _farm_beat(n: int) -> void:
	if wave_now != 0 or _world.here != &"farm":
		return
	if n % 4 == 0 and beds[1].is_full():
		Sounds.play(self, &"creak", _world.sails.global_position, 1.0, -8.0)
	if n % 8 in [2, 5] and beds[CHIME_BED].is_full():
		Sounds.play(self, &"bell", beds[CHIME_BED].global_position, 2.0 * Sounds.note(posmod(n, 5)), -14.0, false)
	if n % 8 == 4 and beds[TUG_BED].is_full():
		for plant in beds[TUG_BED].plants():
			if plant.kind.id == &"crop_melon" and not plant.is_growing():
				plant.squash(-0.12)


func _heartbeat() -> void:
	for heart in hearts:
		heart.beat()
	for line: RootLine in _lines.values():
		line.beat()
	_finale.beat()


## Without a player everybody is near, so the game can run by itself.
func _is_near(point: Vector3) -> bool:
	var player := get_tree().get_first_node_in_group(&"player")
	var head := player.get(&"head") as Node3D if player != null else null
	return head == null or head.global_position.distance_to(point) < NEAR_GATE


func _follow_wave(delta: float) -> void:
	var time := beat_time()
	while not _events.is_empty() and time >= _events[0][0]:
		(_events.pop_front()[1] as Callable).call()
	var heart := hearts[wave_now - 1]
	if time < 0.0:
		var gathered := clampf(1.0 + time / BUILD[wave_now], 0.0, 1.0)
		heart.strength = lerpf(1.0, 1.25, gathered)
		_specks.emitting = time < -0.9
		_next_rumble -= delta
		if _next_rumble <= 0.0 and time < -BUILD[wave_now] * 0.25 and time > -BUILD[wave_now]:
			_next_rumble = 0.1
			_pulse(_palm, lerpf(0.1, 0.4, gathered), 0.1)
		if wave_now == 2:
			_tremble(time)
	elif not _dropped:
		_dropped = true
		_held_back = false
		heart.strength = 1.0
		heart.beat()
	while not _hits.is_empty() and time >= _hits[0][0]:
		var hit: Array = _hits.pop_front()
		var player := get_tree().get_first_node_in_group(&"player")
		if player != null:
			_pulse(player.get(&"left_hand"), hit[1], hit[2])
			_pulse(player.get(&"right_hand"), hit[1], hit[2])


## Wave 2 gathers: the furled vines shiver on every beat, the nearest first, until all hold still.
func _tremble(time: float) -> void:
	var beat := int((time + BUILD[2]) / BEAT)
	if beat <= _trembled or time > -2.4:
		return
	_trembled = beat
	var from := hearts[1].global_position
	var vines := _of_kind(LAYERS[2], &"crop_vine")
	vines.sort_custom(func(a: Plant, b: Plant) -> bool: return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	for vine: Plant in vines.slice(0, beat):
		vine.twitch()
	Sounds.play(self, &"tap", vines[mini(beat, vines.size()) - 1].global_position, 0.7, -6.0, false)


func _of_kind(area: StringName, id: StringName) -> Array:
	return _plants[area].filter(func(plant: Plant) -> bool: return plant.kind.id == id)


func _pulse(hand: Node3D, strength: float, seconds: float) -> void:
	if is_instance_valid(hand) and hand.has_method(&"pulse"):
		hand.call(&"pulse", strength, seconds)


func _after(seconds: float, what: Callable) -> void:
	create_tween().tween_callback(what).set_delay(seconds)


func _music() -> Node:
	return get_node_or_null(^"/root/Music")
