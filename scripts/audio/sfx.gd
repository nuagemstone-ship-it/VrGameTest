class_name Sfx
extends Node
## The sounds of the place itself, next to the plants' and tools' own in Sounds: wind in the ears, quiet
## taps when a hand lands on stone, wood or something soft, and the deep string of a vine.
## Music adds one to the game. Sfx.play(&"string", position, 3) from anywhere.

const GROUP := &"sfx"
const VOICES := 6
## Metres per second at which the wind starts, and at which it is loudest.
const CALM := 2.0
const FAST := 12.0
const WIND_DB := -11.0
## A hand that lands slower than this makes no sound.
const SOFTEST := 0.25

var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _wind := AudioStreamPlayer.new()
var _gust := 0.0
var _player: Player
## By name, once they are loaded. Until then nothing sounds.
var _sounds: Dictionary[StringName, AudioStream] = {}


## `pitch_step` goes up the game's five-note scale.
static func play(sound: StringName, at: Vector3, pitch_step := 0, volume_db := 0.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var sfx := tree.get_first_node_in_group(GROUP) as Sfx
	if sfx != null:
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
	_load()


func _load() -> void:
	var names := SfxParts.NAMES.duplicate()
	names.append(&"wind")
	var files := AudioFiles.new(names)
	while not files.is_done():
		await get_tree().process_frame
	_sounds = files.sounds
	_wind.stream = _sounds[&"wind"]


func _process(delta: float) -> void:
	if _sounds.is_empty():
		return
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
	if _sounds.is_empty():
		return
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _sounds[sound]
	voice.pitch_scale = pitch
	voice.volume_db = volume_db
	voice.global_position = at
	voice.play()
