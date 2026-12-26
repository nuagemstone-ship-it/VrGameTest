class_name Sfx
extends Node
## The sounds of the place itself, next to the plants' and tools' own in Sounds: wind in the ears, quiet
## taps when a hand lands on stone, wood or something soft, and the deep string of a vine.
## Music adds one to the game. Sfx.play(&"string", position, 3) from anywhere.

const GROUP := &"sfx"
const VOICES := 6
const NAMES: Array[StringName] = [&"stone", &"wood", &"plant", &"string"]
## Metres per second at which the wind starts, and at which it is loudest.
const CALM := 2.0
const FAST := 12.0
const WIND_DB := -11.0
## A hand that lands slower than this makes no sound.
const SOFTEST := 0.25

static var _made: Dictionary[StringName, AudioStreamWAV] = {}

var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _wind := AudioStreamPlayer.new()
var _gust := 0.0
var _player: Player
var _task := -1


## `pitch_step` goes up the game's five-note scale.
static func play(sound: StringName, at: Vector3, pitch_step := 0, volume_db := 0.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var sfx := tree.get_first_node_in_group(GROUP) as Sfx
	if sfx != null and sfx._task < 0:
		sfx._sound(sound, at, Sounds.note(pitch_step), volume_db)


func _ready() -> void:
	add_to_group(GROUP)
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 3.0
		voice.max_distance = 40.0
		add_child(voice)
		_voices.append(voice)
	add_child(_wind)
	_task = WorkerThreadPool.add_task(_make_all, false, "sfx")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(delta: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_wind.stream = _made[&"wind"]
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player != null:
			for hand: PlayerHand in [_player.left_hand, _player.right_hand]:
				hand.planted.connect(_on_planted.bind(hand))
		return
	_blow(delta)


## Louder and higher with speed, in both ears. A hand that holds on ends it softly.
func _blow(delta: float) -> void:
	var speed := 0.0 if _player.is_supported() else _player.velocity.length()
	var goal := clampf((speed - CALM) / (FAST - CALM), 0.0, 1.0)
	_gust = lerpf(_gust, goal, 1.0 - exp(-delta * (5.0 if goal > _gust else 3.0)))
	if _gust < 0.01:
		if _wind.playing:
			_wind.stop()
		return
	if not _wind.playing:
		_wind.play(randf() * 4.0)
	_wind.volume_db = WIND_DB + linear_to_db(_gust)
	_wind.pitch_scale = 0.75 + 0.6 * _gust


func _on_planted(_point: Vector3, _normal: Vector3, speed: float, hand: PlayerHand) -> void:
	if speed < SOFTEST:
		return
	var body := hand.surface.node
	var sort: StringName = &"plant" if body is Plant else (body.get_meta(&"surface", &"stone") if body != null else &"stone")
	_sound(sort, hand.spot, randf_range(0.9, 1.1), linear_to_db(clampf(speed / 3.0, 0.15, 1.0)) - 8.0)


func _sound(sound: StringName, at: Vector3, pitch: float, volume_db: float) -> void:
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _made[sound]
	voice.pitch_scale = pitch
	voice.volume_db = volume_db
	voice.global_position = at
	voice.play()


# --- Making them ---

static func _make_all() -> void:
	if _made.has(&"wind"):
		return
	for sound in NAMES:
		_made[sound] = Synth.to_wav(make(sound))
	_made[&"wind"] = Synth.to_wav(make_wind(), true)


static func make(sound: StringName) -> PackedFloat32Array:
	var out: PackedFloat32Array
	match sound:
		&"stone":
			# A dry pat: skin on rock.
			out = Synth.noise(int(0.09 * Synth.RATE), 71)
			out = Synth.band(out, 1150.0, 1.4)
			_die_away(out, 0.012)
			Synth.add(out, Synth.struck(55, [Vector3(1, 0.5, 0.02), Vector3(2.3, 0.25, 0.012)], 0.09), 0)
		&"wood":
			out = Synth.struck(62, [Vector3(1, 1.0, 0.035), Vector3(2.71, 0.5, 0.018), Vector3(5.1, 0.2, 0.008)], 0.16, 0.001)
		&"plant":
			out = Synth.noise(int(0.12 * Synth.RATE), 72)
			Synth.low_pass(out, 700.0)
			_die_away(out, 0.022)
			Synth.add(out, Synth.struck(45, [Vector3(1, 0.4, 0.03)], 0.12, 0.004), 0)
		&"string":
			# Long and deep, with a soft start and tones that fade one after the other.
			out = Synth.struck(50, [Vector3(1, 1.0, 0.7), Vector3(2.003, 0.55, 0.45), Vector3(3.01, 0.4, 0.28), Vector3(4.02, 0.22, 0.16), Vector3(6.05, 0.1, 0.07)], 2.2, 0.006)
			Synth.room(out, 0.4, 0.8, false)
	Synth.soften(out, 0.0005, 0.02)
	Synth.level(out, 0.8)
	return out


static func _die_away(out: PackedFloat32Array, ring: float) -> void:
	for i in out.size():
		out[i] *= exp(-i / (ring * Synth.RATE))


## Soft air with slow gusts, four seconds round.
static func make_wind() -> PackedFloat32Array:
	var size := 4 * Synth.RATE
	var out := Synth.noise(size, 73)
	Synth.low_pass(out, 650.0, true)
	Synth.high_pass(out, 130.0)
	for i in size:
		var u := TAU * i / size
		out[i] *= 0.75 + 0.18 * sin(u * 3.0) + 0.1 * sin(u * 7.0 + 1.0)
	Synth.level(out, 0.8)
	return out
