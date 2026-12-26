class_name PlantKinds
extends RefCounted
## The eight plants, GAME_PLAN 2.2. PlantKinds.named(&"mushroom_cap") from anywhere.

const MODELS := "res://assets/models/%s.glb"

# id: most seeds, regrow seconds, flesh, rind, seed colour, then anything that differs from the defaults.
# Bed scales are the largest that fit side by side in a farm bed, where the mounds are 0.675 m apart.
const TABLE := {
	&"mushroom_cap": [6, 40.0, "#fff0cf", "#ff8f7a", "#ff7a5c", {"bed_scale": 1.1}],
	&"crop_glowbulb": [6, 35.0, "#fff7a8", "#9be86a", "#ffee58", {"glow": 0.25, "lights_blade": true, "bed_scale": 1.45}],
	&"mushroom_tower": [12, 60.0, "#e9fff2", "#7fe3c8", "#5fe0c0", {"bed_scale": 1.1, "stump_height": 0.09}],
	&"crop_vine": [6, 12.0, "#d6f58a", "#ff9a3c", "#a6f25a", {"bed_scale": 1.05, "always_flies": true, "steady": true, "asleep_size": 0.2, "stump_height": 0.2}],
	&"mushroom_puff": [6, 40.0, "#ffe066", "#b98cff", "#b98cff", {"bed_scale": 1.25}],
	&"crop_spiral": [6, 25.0, "#ffb3d1", "#ff5fa2", "#ff5fa2", {"bed_scale": 1.05}],
	&"crop_crystalroot": [6, 45.0, "#ffb8f6", "#c43ad6", "#d05bff", {"min_speed": 2.5}],
	&"crop_melon": [12, 50.0, "#ff4f86", "#d8ffb0", "#6fe06a", {"bed_scale": 1.1}],
}

static var _made: Dictionary[StringName, PlantKind] = {}


static func named(id: StringName) -> PlantKind:
	if not _made.has(id):
		var row: Array = TABLE[id]
		var kind := PlantKind.new()
		kind.id = id
		kind.most_seeds = row[0]
		kind.regrow_seconds = row[1]
		kind.inside_color = Color(row[2])
		kind.rind_color = Color(row[3])
		kind.seed_color = Color(row[4])
		var extra: Dictionary = row[5]
		for key: String in extra:
			kind.set(key, extra[key])
		if ResourceLoader.exists(MODELS % id):
			kind.model = load(MODELS % id)
		else:
			kind.mesh = Placeholder.mushroom(kind.seed_color) if String(id).begins_with("mushroom") else Placeholder.bulb(kind.seed_color)
		_made[id] = kind
	_made[id].prepare()
	return _made[id]
