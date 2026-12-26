class_name Save
extends RefCounted
## Keeps one plain dictionary on disk. Numbers, strings, bools, arrays and dictionaries only.
## JSON turns whole numbers into floats, so use int() when reading counts back.

const VERSION := 1
const PATH := "user://save.json"


## Writes to a second file first, so a crash half way never damages the save.
static func write(state: Dictionary, path := PATH) -> Error:
	var temp := path + ".new"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version": VERSION, "state": state}))
	file.flush()
	var error := file.get_error()
	file.close()
	return error if error != OK else DirAccess.rename_absolute(temp, path)


## The saved dictionary, or an empty one if there is no usable save.
static func read(path := PATH) -> Dictionary:
	# The second file is only there alone if the game stopped between the two steps.
	for from: String in [path, path + ".new"]:
		if not FileAccess.file_exists(from):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(from)) != OK:
			continue
		var parsed: Variant = json.data
		if parsed is Dictionary and int(parsed.get("version", 0)) == VERSION and parsed.get("state") is Dictionary:
			return parsed["state"]
	return {}
