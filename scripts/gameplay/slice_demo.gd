extends Node3D
## A small patch to try cutting, collecting and planting. swing() moves the knife along a path as
## a hand would, so it can be watched and photographed without a headset. It stands in for the
## player: `head`, `left_hand` and `right_hand` are what the farming systems look for.

## A hand with no controller behind it.
class StillHand extends PlayerHand:
	func pulse(_strength: float, _seconds: float) -> void:
		pass


@export var row: Array[StringName] = [&"mushroom_cap", &"crop_melon", &"crop_glowbulb"]
@export var regrow_seconds := 8.0

@onready var knife: Knife = $Knife
@onready var harvest: Harvest = $Harvest
@onready var bed: Bed = $Bed

@onready var head: Node3D = $Camera
var left_hand := StillHand.new()
var right_hand := StillHand.new()
var plants: Array[Plant] = []


func _ready() -> void:
	add_to_group(&"player")
	add_child(left_hand)
	add_child(right_hand)
	left_hand.position = Vector3(-0.35, 0.75, 1.0)
	right_hand.position = Vector3(1.1, 0.9, 1.2)
	right_hand.held = knife
	for i in row.size():
		var plant := Plant.new()
		# A copy that grows back sooner than in the game.
		plant.kind = PlantKinds.named(row[i]).duplicate()
		plant.kind.regrow_seconds = regrow_seconds
		plant.position = Vector3((i - (row.size() - 1) * 0.5) * 0.75, 0.0, 0.0)
		plant.scale = Vector3.ONE * 0.9
		add_child(plant)
		plants.append(plant)


## Moves the knife's edge from one place to another. `roll` leans the blade, in degrees.
## With `up_right` the blade stands across the path like a chop, otherwise it lies flat like a scythe.
func swing(from: Vector3, to: Vector3, seconds: float, blade: Vector3) -> void:
	knife._on_taken(right_hand)
	var steps := maxi(2, roundi(seconds * Engine.physics_ticks_per_second))
	var lead := (to - from).normalized()
	var z := -blade.normalized()
	var y := -(lead - z * lead.dot(z)).normalized()
	for i in steps + 1:
		knife.global_transform = Transform3D(Basis(y.cross(z), y, z), from.lerp(to, float(i) / steps))
		await get_tree().physics_frame
		knife._on_held(right_hand, 1.0 / Engine.physics_ticks_per_second)
