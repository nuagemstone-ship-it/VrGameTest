extends Node
## The music, as the autoload `Music`. GAME_PLAN section 9.
## All parts are loops of the same length in one stream, so they can never drift apart; only their
## loudness changes. The heartbeat is one of them. All light and rhythm of the game reads beat_time().

## Held back: one per heartbeat (every 1.2 s). Else one per beat (0.6 s), with n = 0 at the drop.
## None during a build-up.
signal beat(n: int)
## The first sample of a drop is heard.
signal dropped(which: int)

enum { PLAYING, HELD, BUILDING }

const BEAT := 0.6
const LOOP := 9.6
const FOLD := 4.8
const CACHE := "user://music"
const MUFFLED := 700.0
const OPEN := 18000.0

## Loudness of each part in the full mix, in dB. The parts themselves are all made equally loud.
const MIX: Dictionary[StringName, float] = {
	&"air": -18.6, &"heart": -8.1, &"drips": -23.1, &"pluck": -10.8, &"echo": -17.6, &"bass": -12.4,
	&"deep": -10.2, &"kit1": -5.8, &"kit2": -9.2, &"hat": -20.2, &"kit3": -16.2, &"pan": -10.0,
	&"glass": -15.8, &"voice": -13.7, &"lead": -20.0, &"boom": -1.3,
}
const BUILD_UP_DB := -2.0
## What plays after each wave, and the beat of the drop at which it joins.
const JOINS: Array[Dictionary] = [
	{&"air": 0},
	{&"air": 0, &"pluck": 0, &"bass": 0, &"kit1": 0},
	{&"air": 0, &"pluck": 0, &"echo": 0, &"bass": 0, &"kit1": 0, &"pan": 0, &"kit2": 16, &"hat": 16},
	{&"deep": 0, &"kit1": 0, &"kit2": 0, &"hat": 0, &"kit3": 0, &"glass": 0, &"pan": 4, &"pluck": 7, &"echo": 7, &"air": 10},
	{&"air": 0, &"pluck": 0, &"echo": 0, &"bass": 0, &"kit1": 0, &"kit2": 0, &"hat": 0, &"kit3": 0, &"pan": 0,
		&"glass": 0, &"voice": 0, &"lead": 8},
]
## Beats at which the big hit is heard. It sits at the start of the loop.
const HITS: Array[Array] = [[], [0], [0, 16], [0], [0, 32]]
## After this beat of the finale the tune steps back into the calm mix.
const TUNE_SETTLES := 48.0
## Where each part is at home. Elsewhere it is softer.
const HOMES: Dictionary[StringName, StringName] = {
	&"air": &"farm", &"pluck": &"layer1", &"echo": &"layer1", &"pan": &"layer2", &"glass": &"layer3", &"voice": &"root",
}
const AREAS: Array[StringName] = [&"farm", &"layer1", &"layer2", &"layer3", &"root"]
const PLACE: Array[float] = [1.0, 0.6, 0.3, 0.3, 0.3]
## The order in which parts fold away: tune, bells, drums, bass.
const FOLDS: Array[Array] = [[&"lead", &"voice", &"pluck", &"echo"], [&"glass", &"pan"], [&"kit1", &"kit2", &"hat", &"kit3"], [&"bass", &"deep"]]

var state := PLAYING
var waves_done := 0
var area: StringName = &"farm"
var is_ready := false
## Goes off when game time runs ahead of real time, as with --fixed-fps in tests. Sound can not keep up
## with that, so the clock then counts frames.
var follows_audio := true

## Seconds since the drop, as heard right now. See beat_time().
var _clock := 0.0
## Position in the loop + this = the clock, give or take whole loops.
var _offset := 0.0
var _which := 0
## The build-up is running, not just waiting for the heartbeat.
var _building := false
var _held_since := 0.0
var _heartbeats := 0
var _last_beat := -1
## How loud each part should be, before place and holding back, 0 to 1.
var _wanted: Dictionary[StringName, float] = {}
## Parts that play even while held back (the three knots of the root).
var _quiet: Array[StringName] = []
var _now: Dictionary[StringName, float] = {}
var _speed: Dictionary[StringName, float] = {}
var _latency := 0.0
var _latency_age := 9.0
## Seconds of one block of audio: the longest time seen between two of them.
var _block := 0.02
var _real_time := 0
## Seconds that game time has run ahead of real time.
var _ahead := 0.0
var _world: Node

var _groove := AudioStreamPlayer.new()
var _build := AudioStreamPlayer.new()
var _stream := AudioStreamSynchronized.new()
var _filter := AudioEffectLowPassFilter.new()
var _cutoff := OPEN
var _bus := 0
var _task := -1
var _leaving := false
var _made: Array[AudioStreamWAV] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.add_bus()
	_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_bus, "Music")
	AudioServer.add_bus_effect(_bus, _filter)
	AudioServer.set_bus_effect_enabled(_bus, 0, false)
	# Only there for the few loudest moments of a drop.
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(_bus, limit)
	for player: AudioStreamPlayer in [_groove, _build]:
		player.bus = &"Music"
		add_child(player)
	_build.volume_db = BUILD_UP_DB
	add_child(Sfx.new())
	for part in MusicParts.LOOPS:
		_now[part] = 0.0
		_speed[part] = 1.0
	set_parts_for(0)
	_made.resize(MusicParts.LOOPS.size() + 4)
	_task = WorkerThreadPool.add_group_task(_make, _made.size(), 2, false, "music")


func _exit_tree() -> void:
	_leaving = true
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


# --- For the story ---

## Folds the music away over 4.8 s, tune first and bass last. Then only the heartbeat is left. In places
## that are already awake the music comes back, soft and muffled.
func hold_back() -> void:
	if state == HELD:
		return
	state = HELD
	_held_since = _clock
	_heartbeats = 0
	_last_beat = _beat_now()


## The same at once, for loading a save.
func set_held_back() -> void:
	hold_back()
	_held_since = _clock - FOLD - 3.0
	_jump()


## The music as it is after this many waves, at once, for loading a save.
func set_parts_for(waves: int) -> void:
	waves_done = clampi(waves, 0, 4)
	state = PLAYING
	_quiet.clear()
	_wanted.clear()
	for part: StringName in JOINS[waves_done]:
		_wanted[part] = _full(part)
	_jump()


## Wave 1 to 4. The build-up starts with the next heartbeat; the music lands MusicParts.BUILD_UP later.
func drop(which: int) -> void:
	_which = clampi(which, 1, 4)
	var lead_in := MusicParts.BUILD_UP[_which]
	# Far enough ahead to start the build-up in time.
	var start := ceilf((_clock + _latency + _block + 0.04) / (BEAT * 2.0)) * BEAT * 2.0
	_clock -= start + lead_in
	_offset -= start + lead_in
	state = BUILDING
	_building = false


## Seconds since the drop as they are heard, from the audio clock. Below 0 during the build-up. It only
## goes back when drop() is called. Before the first drop: seconds since the music started.
func beat_time() -> float:
	return _clock


## How loud a part is, 0 to 1. `fade` in seconds.
## After bed 1: set_part(&"echo", 1.0, 2.0). After bed 3: set_part(&"hat", 1.0, 2.0).
func set_part(part: StringName, volume: float, fade := 1.5) -> void:
	_wanted[part] = volume
	_speed[part] = 1.0 / maxf(fade, 0.01)


## The quiet music in the root chamber: air and thumb piano with the first knot, then the pan, then glass.
func set_knots(filled: int) -> void:
	_quiet.assign([[], [&"air", &"pluck"], [&"air", &"pluck", &"pan"], [&"air", &"pluck", &"pan", &"glass"]][clampi(filled, 0, 3)])


## Which part is loudest. If there is a World, this follows the player by itself.
func set_area(name_: StringName) -> void:
	area = name_


# --- The clock ---

func _process(delta: float) -> void:
	_watch_time(delta)
	if not is_ready:
		_clock += delta
		_get_ready()
		return
	if _world == null:
		_world = get_tree().get_first_node_in_group(&"world")
	elif _world.get(&"here") != null:
		area = _world.get(&"here")
	_latency_age += delta
	if _latency_age > 2.0:
		_latency_age = 0.0
		_latency = AudioServer.get_output_latency()
	_block = maxf(_block, minf(AudioServer.get_time_since_last_mix(), 0.1))
	_tick(delta)
	if state == BUILDING:
		_build_up()
	_count_beats()
	_mix(delta)


func _watch_time(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _real_time > 0:
		_ahead = maxf(_ahead + delta - (now - _real_time) / 1e6, 0.0)
		if _ahead > 0.5:
			follows_audio = false
	_real_time = now


## Goes along with the frames, and is pulled gently to where the audio really is. Never goes back.
func _tick(delta: float) -> void:
	var next := _clock + delta
	if not follows_audio:
		_clock = next
		return
	var player := _build if _building else _groove
	var at := player.get_playback_position() + AudioServer.get_time_since_last_mix() - _latency
	if _building:
		at -= MusicParts.BUILD_UP[_which] + MusicParts.BUILD_LEAD
	else:
		at += _offset
		at += roundf((next - at) / LOOP) * LOOP
	var off := at - next
	if player.playing and off > 0.1:
		next = at
	elif player.playing and off < -0.1:
		next = _clock
	elif player.playing:
		next += off * 0.12
	_clock = maxf(_clock, next)


## A sound can only start with the next block of audio. So it is started one block early, from the exact
## place that makes it fit the clock: its first beat is then right to the sample, and whole.
## Returns that place. It is below 0 while the start is still ahead.
func _place_now(clock: float) -> float:
	return clock + _latency - AudioServer.get_time_since_last_mix()


func _build_up() -> void:
	if not _building:
		var from := _place_now(_clock + MusicParts.BUILD_UP[_which])
		if from + _block >= 0.0:
			_building = true
			_build.stream = _made[MusicParts.LOOPS.size() + _which - 1]
			_build.play(maxf(from + MusicParts.BUILD_LEAD, 0.0))
		return
	if _groove.playing and _clock > -MusicParts.BUILD_UP[_which] + 0.4:
		_groove.stop()
	if _place_now(_clock) + _block >= 0.0:
		_land()


func _land() -> void:
	state = PLAYING
	_building = false
	waves_done = _which
	_offset = 0.0
	_last_beat = -1
	_quiet.clear()
	_wanted.clear()
	_filter_to(OPEN)
	for part: StringName in JOINS[_which]:
		if JOINS[_which][part] == 0:
			_wanted[part] = _full(part)
	_wanted[&"boom"] = 1.0
	_jump()
	for part in _speed:
		_speed[part] = 1.0
	_groove.play(fposmod(_place_now(_clock), LOOP))


## Parts and hits that come later in a wave. A little before their beat, so the first sound is whole.
func _join_in() -> void:
	if waves_done == 0 or waves_done != _which or _clock > 60.0:
		return
	var at := maxf((_clock + _latency) / BEAT + 0.15, 0.0)
	for part: StringName in JOINS[_which]:
		if at >= JOINS[_which][part] and not _wanted.has(part):
			_wanted[part] = _full(part)
			_now[part] = _gain(part) * 0.5
			_speed[part] = 20.0
	var hit := 0.0
	for start: int in HITS[_which]:
		if at >= start and at < start + 15.5:
			hit = 1.0
	_wanted[&"boom"] = hit
	_speed[&"boom"] = 8.0
	if _which == 4 and at > TUNE_SETTLES and _wanted.get(&"lead", 0.0) == 1.0:
		set_part(&"lead", 0.4, 4.0)


## The off-beat hat waits for bed 3 to be all there.
func _full(part: StringName) -> float:
	return 0.6 if part == &"hat" and waves_done < 3 else 1.0


func _beat_now() -> int:
	return floori(_clock / (BEAT * 2.0 if state == HELD else BEAT) + 0.001)


func _count_beats() -> void:
	if state == BUILDING:
		return
	var n := _beat_now()
	if n <= _last_beat:
		return
	_last_beat = n
	if state == PLAYING:
		if n == 0 and waves_done > 0:
			dropped.emit(waves_done)
		beat.emit(n)
	elif _clock - _held_since >= FOLD:
		beat.emit(_heartbeats)
		_heartbeats += 1


# --- The mix ---

func _mix(delta: float) -> void:
	if state == PLAYING:
		_join_in()
	for part in _now:
		var goal := _gain(part)
		if _now[part] != goal:
			_now[part] = move_toward(_now[part], goal, _fade_speed(part) * delta)
			_set_volume(part)
	var held := state == HELD and _quiet.is_empty() and _clock - _held_since > FOLD
	if state != BUILDING:
		_filter_to(move_toward(log(_cutoff), log(MUFFLED if held else OPEN), delta * 3.0), true)


func _gain(part: StringName) -> float:
	var full: float = _wanted.get(part, 0.0) * _place(part)
	match state:
		BUILDING:
			return 0.0 if _building else _held_gain(part, full, 99.0)
		HELD:
			return _held_gain(part, full, _clock - _held_since)
	return full


func _held_gain(part: StringName, full: float, time: float) -> float:
	match part:
		&"heart":
			# Comes in between two beats, so the first one is whole.
			return 1.0 if time > FOLD - BEAT else 0.0
		&"drips":
			return 0.0 if area == &"farm" or time < FOLD else 1.0
		&"boom":
			return 0.0
		&"air":
			return maxf(0.45, full * 0.6)
	if _quiet.has(part):
		return 0.7 * _place(part)
	if time < FOLD:
		for i in FOLDS.size():
			if FOLDS[i].has(part):
				return full if time < i * FOLD / 4.0 else 0.0
	return full * 0.4 if _is_awake() else 0.0


## The farm wakes with the first wave, the root with the fourth.
func _is_awake() -> bool:
	return waves_done >= maxi(AREAS.find(area), 1)


func _place(part: StringName) -> float:
	if not HOMES.has(part):
		return 1.0
	return PLACE[absi(AREAS.find(area) - AREAS.find(HOMES[part]))]


func _fade_speed(part: StringName) -> float:
	if state == BUILDING and _building:
		return 4.0
	if state == HELD:
		if part == &"heart":
			return 4.0
		return 4.0 / FOLD if _clock - _held_since < FOLD else 0.25
	return _speed[part] if _speed[part] > 0.0 else 0.67


## Every part to where it should be, without a fade.
func _jump() -> void:
	for part in _now:
		_now[part] = _gain(part)
		_set_volume(part)


func _set_volume(part: StringName) -> void:
	if _stream.stream_count == 0:
		return
	var loud: float = _now[part]
	_stream.set_sync_stream_volume(MusicParts.LOOPS.find(part), linear_to_db(loud) + MIX[part] if loud > 0.001 else -80.0)


func _filter_to(value: float, is_log := false) -> void:
	var hz := exp(value) if is_log else value
	if is_equal_approx(hz, _cutoff):
		return
	_cutoff = hz
	_filter.cutoff_hz = hz
	AudioServer.set_bus_effect_enabled(_bus, 0, hz < OPEN * 0.95)


# --- Making the sounds ---

## On worker threads. The result is kept on disk, so only the first start has to work it out.
func _make(i: int) -> void:
	if _leaving:
		return
	var loops := MusicParts.LOOPS.size()
	var called := String(MusicParts.LOOPS[i]) if i < loops else "build_up_%d" % (i - loops + 1)
	var path := "%s/%d_%s.pcm" % [CACHE, MusicParts.VERSION, called]
	var size := MusicParts.LOOP * 2 if i < loops else int((MusicParts.BUILD_UP[i - loops + 1] + MusicParts.BUILD_LEAD) * Synth.RATE) * 2
	var bytes := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	if bytes.size() == size:
		_made[i] = Synth.wav(bytes, i < loops)
		return
	var sound := MusicParts.make(MusicParts.LOOPS[i]) if i < loops else MusicParts.make_build_up(i - loops + 1)
	_made[i] = Synth.to_wav(sound, i < loops)
	DirAccess.make_dir_recursive_absolute(CACHE)
	# Written beside it first, so a half written file is never read.
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file != null:
		file.store_buffer(_made[i].data)
		file.close()
		DirAccess.rename_absolute(path + ".new", path)


func _get_ready() -> void:
	if not WorkerThreadPool.is_group_task_completed(_task):
		return
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	for file in DirAccess.get_files_at(CACHE):
		if not file.begins_with("%d_" % MusicParts.VERSION):
			DirAccess.remove_absolute(CACHE + "/" + file)
	_stream.stream_count = MusicParts.LOOPS.size()
	for i in MusicParts.LOOPS.size():
		_stream.set_sync_stream(i, _made[i])
		_set_volume(MusicParts.LOOPS[i])
	_groove.stream = _stream
	_groove.play()
	_offset = _clock
	is_ready = true
