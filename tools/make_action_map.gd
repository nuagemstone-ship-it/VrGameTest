extends SceneTree
## Writes Godot's default OpenXR action map. Run once: godot --headless -s tools/make_action_map.gd

func _init() -> void:
	var map := OpenXRActionMap.new()
	map.create_default_action_sets()
	print(error_string(ResourceSaver.save(map, "res://openxr_action_map.tres")))
	quit()
