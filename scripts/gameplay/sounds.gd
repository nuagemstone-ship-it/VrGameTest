class_name Sounds
extends Node3D
## The short sounds of plants, knife and seeds. Sounds.play(node, &"pop", position) from anywhere.
## They are files in assets/audio, made by tools/render_audio.gd from SoundParts.

const GROUP := &"sounds"
const VOICES := 12
const SCALE: Array[int] = [0, 2, 4, 7, 9]

var _sounds: Dictionary[StringName, AudioStream] = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0


static func play(node: Node, sound: StringName, at: Vector3, pitch := 1.0, volume_db := 0.0, vary := true) -> void:
	of(node)._play(sound, at, pitch * (randf_range(0.92, 1.08) if vary else 1.0), volume_db)


static func of(node: Node) -> Sounds:
	var found: Sounds = node.get_tree().get_first_node_in_group(GROUP)
	if found == null:
		found = Sounds.new()
		found.name = "Sounds"
		found.add_to_group(GROUP)
		node.get_tree().root.add_child(found)
	return found


## Pitch factor of a step on the game's five-note scale (D E F# A B), going up octave by octave.
static func note(step: int) -> float:
	return pow(2.0, (SCALE[posmod(step, 5)] + 12 * floori(step / 5.0)) / 12.0)


## Loads them all at once, so the very first one is heard. That takes a few milliseconds, so Story asks
## for this while the world is still being built.
func _ready() -> void:
	for sound in SoundParts.NAMES:
		_sounds[sound] = load(AudioFiles.path_of(SoundParts.file_name(sound)))
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 4.0
		voice.max_distance = 30.0
		add_child(voice)
		_voices.append(voice)


func _play(sound: StringName, at: Vector3, pitch: float, volume_db: float) -> void:
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _sounds[sound]
	voice.pitch_scale = pitch
	voice.volume_db = volume_db
	voice.global_position = at
	voice.play()
