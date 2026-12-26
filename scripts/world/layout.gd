class_name Layout
extends RefCounted
## The places of everything in the world. The numbers come from docs/GAME_PLAN.md section 4 through
## scripts/world/layout/make_layout.py and are kept nowhere else.

const AREAS: Array[StringName] = [&"farm", &"layer1", &"layer2", &"layer3", &"root"]

const FOLDER := "res://scripts/world/layout/"

static var _files: Dictionary[StringName, Dictionary] = {}
static var _dressing: Array[Dictionary] = []


## One row of a table.
class Item:
	var id: StringName
	var model: String
	var at: Vector3
	## Degrees. -Z points this way.
	var turn: float
	var scale := Vector3.ONE
	## Models hung end to end.
	var copies := 1
	## Metres to scale to, instead of a scale. 0 when not used.
	var wide := 0.0
	var tall := 0.0
	var note: String


## Reads all tables. World does this on the main thread before its threads start, so they only read.
static func read_all() -> void:
	for name in AREAS:
		area(name)
	dressing(&"farm")


## Everything about one area: top, bottom, lights, colors.
static func area(name: StringName) -> Dictionary:
	if not _files.has(name):
		_files[name] = (load(FOLDER + name + ".json") as JSON).data
	return _files[name]


static func items(name: StringName) -> Array[Item]:
	var out: Array[Item] = []
	for row: Dictionary in area(name).items:
		var item := Item.new()
		item.id = row.id
		item.model = row.model
		item.at = vector(row.at)
		item.turn = row.turn
		item.note = row.note
		item.scale = vector(row.get("scale", [1, 1, 1]))
		item.copies = int(row.get("copies", 1))
		var size: Dictionary = row.get("size", {})
		item.wide = size.get("wide", 0.0)
		item.tall = size.get("tall", 0.0)
		out.append(item)
	return out


static func vector(n: Array) -> Vector3:
	return Vector3(n[0], n[1], n[2])


## Small things without a solid shape: model and place. Laid out by hand by the artist.
static func dressing(name: StringName) -> Array[Dictionary]:
	if name != &"farm":
		return []
	if _dressing.is_empty():
		for row: Array in (load(FOLDER + "farm_dressing.json") as JSON).data:
			_dressing.append({"model": row[0], "place": _placed(Vector3(row[1], row[2], row[3]), row[4], row[5])})
	return _dressing


static func _placed(at: Vector3, turn: float, scale: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * scale), at)
