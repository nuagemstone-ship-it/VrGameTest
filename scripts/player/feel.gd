class_name Feel
extends Resource
## Every number that decides how moving feels, in one place.
## The feel panel makes one slider per value, using the ranges written here.
## Defaults are reasoned from GorillaLocomotion and have not been tried on a headset yet.

const PATH := "user://feel.tres"

@export_group("Jump")
## How much faster than your hand you leave a surface.
@export_range(0.8, 2.0, 0.05) var jump := 1.1
## Fastest speed a push can give, m/s.
@export_range(3.0, 14.0, 0.25) var speed_cap := 6.5
## Pushes slower than this just move you and do not throw you, m/s.
@export_range(0.1, 1.5, 0.05) var min_push := 0.4
## Your speed is measured over this much time. Short is snappy, long is smooth. Seconds.
@export_range(0.03, 0.25, 0.01) var release_window := 0.1
## How much faster than your body you fly when you let go of a grip.
@export_range(0.8, 2.0, 0.05) var fling := 1.1

@export_group("Weight")
## Pull of gravity, m/s2. Lower floats, higher feels heavy.
@export_range(3.0, 16.0, 0.2) var weight := 9.8
## Fastest you can fall, m/s.
@export_range(6.0, 30.0, 1.0) var max_fall_speed := 12.0
## How hard the ground stops your body when no hand is down, m/s2.
@export_range(5.0, 60.0, 1.0) var ground_stop := 30.0

@export_group("Body")
## Eye height above the ground, metres. Low enough that your hands reach the floor.
@export_range(0.45, 1.2, 0.01) var body_height := 0.65
## Arm length. 1 is your real arm.
@export_range(0.8, 1.6, 0.02) var reach := 1.0
## A planted hand lets go when your real hand is this far off the surface, metres.
@export_range(0.002, 0.04, 0.002) var let_go := 0.01
## A planted hand comes free when your real hand is this far away, metres.
@export_range(0.2, 1.2, 0.05) var unstick := 0.6
## How close a surface must be for a squeeze to grab it, metres.
@export_range(0.0, 0.15, 0.01) var grip_reach := 0.06

@export_group("Hands")
## Tips the hands up or down on the controllers, degrees.
@export_range(-60.0, 60.0, 2.0) var hand_tilt := 0.0
## Moves the hands forward or back on the controllers, metres.
@export_range(-0.1, 0.1, 0.005) var hand_forward := -0.06
## Calms controller shake while a hand is planted. 0 is off.
@export_range(0.0, 1.0, 0.1) var steady := 0.6
## Strength of the buzz when you touch things. 0 is off.
@export_range(0.0, 1.5, 0.1) var buzz := 1.0

@export_group("Turning")
## Right stick turn, degrees. 0 is off.
@export_range(0.0, 90.0, 15.0) var snap_turn := 45.0


## Loads the saved values. Anything missing or out of range is made safe.
static func load_saved(path := PATH) -> Feel:
	var feel := Feel.new()
	if ResourceLoader.exists(path):
		var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Feel
		if saved != null:
			for v in feel.values():
				feel.set_value(v.name, saved.get(v.name))
	return feel


func save(path := PATH) -> Error:
	return ResourceSaver.save(self, path)


func reset() -> void:
	var fresh := Feel.new()
	for v in values():
		set(v.name, fresh.get(v.name))


## Name, lowest, highest and step of every value, read from the ranges above.
func values() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.hint == PROPERTY_HINT_RANGE:
			var r: PackedFloat64Array = (p.hint_string as String).split_floats(",")
			out.append({name = p.name, low = r[0], high = r[1], step = r[2]})
	return out


func set_value(value_name: StringName, to: float) -> void:
	for v in values():
		if v.name == value_name and is_finite(to):
			set(value_name, clampf(snappedf(to - v.low, v.step) + v.low, v.low, v.high))
