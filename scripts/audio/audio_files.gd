class_name AudioFiles
extends RefCounted
## Loads finished sounds from assets/audio in the background. Ask is_done() once a frame.
## The files are made by tools/render_audio.gd.

const FOLDER := "res://assets/audio/"

var sounds: Dictionary[StringName, AudioStream] = {}

var _waiting: Array[StringName] = []


static func path_of(sound: StringName) -> String:
	return FOLDER + sound + ".res"


func _init(names: Array[StringName]) -> void:
	_waiting = names.duplicate()
	for sound in names:
		ResourceLoader.load_threaded_request(path_of(sound))


func is_done() -> bool:
	while not _waiting.is_empty():
		var sound: StringName = _waiting[-1]
		if ResourceLoader.load_threaded_get_status(path_of(sound)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		sounds[sound] = ResourceLoader.load_threaded_get(path_of(sound))
		_waiting.pop_back()
	return true
