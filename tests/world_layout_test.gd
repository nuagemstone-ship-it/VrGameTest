extends SceneTree
## godot --headless --xr-mode off -s tests/world_layout_test.gd
## Reads the plan's tables again, in a different way than the script that made the data, and compares.

const HEADINGS := {"### 4.3": "farm", "### 4.4": "layer1", "### 4.5": "layer2", "### 4.6": "layer3", "### 4.7": "root"}

var _failed := false


func _init() -> void:
	var area := ""
	var found := {}
	for line in FileAccess.get_file_as_string("res://docs/GAME_PLAN.md").split("\n"):
		if line.begins_with("#"):
			area = HEADINGS.get(line.left(7), "")
		if area == "" or not line.begins_with("| ") or line.begins_with("| id"):
			continue
		var cells := line.split("|")
		(found.get_or_add(area, []) as Array).append(cells)
	_check("five areas", found.size() == 5 and Layout.AREAS.size() == 5)
	var ids := {}
	for name: String in found:
		var items := Layout.items(name)
		var lines: Array = found[name]
		_check("%s has %d rows" % [name, lines.size()], items.size() == lines.size())
		var wrong := 0
		for i in mini(items.size(), lines.size()):
			var item := items[i]
			var cells: PackedStringArray = lines[i]
			ids[item.id] = true
			var same := cells[1].strip_edges() == String(item.id) and cells[2].strip_edges().trim_prefix("(").trim_suffix(")") == item.model
			same = same and item.at.is_equal_approx(Vector3(cells[3].to_float(), cells[4].to_float(), cells[5].to_float()))
			same = same and is_equal_approx(item.turn, cells[6].to_float()) and _scale_text(item, cells[7].strip_edges())
			if not same:
				wrong += 1
				print("  differs: ", "|".join(cells))
		_check("%s values match the plan" % name, wrong == 0)
	_check("no id twice", ids.size() == Layout.AREAS.reduce(func(sum: int, a: StringName) -> int: return sum + Layout.items(a).size(), 0))
	_check("two lights in each cave area", Layout.AREAS.slice(1).all(func(a: StringName) -> bool: return Layout.area(a).lights.size() == 2))
	_check("light values", Layout.area(&"root").lights[1] == {"at": [5.0, -79.0, 5.0], "range": 16.0, "energy": 1.4})
	quit(1 if _failed else 0)


## The scale column, written again from the data.
func _scale_text(item: Layout.Item, text: String) -> bool:
	if text.begins_with("to "):
		return item.wide == text.get_slice(" ", 1).to_float() if text.ends_with("wide") else item.tall == text.get_slice(" ", 1).to_float()
	if " x " in text:
		return item.copies == text.get_slice(" x ", 0).to_int() and is_equal_approx(item.scale.x, text.get_slice(" x ", 1).to_float())
	var n := text.split_floats(",")
	return item.scale.is_equal_approx(Vector3(n[0], n[1], n[2]) if n.size() == 3 else Vector3.ONE * n[0])


func _check(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed = _failed or not ok
