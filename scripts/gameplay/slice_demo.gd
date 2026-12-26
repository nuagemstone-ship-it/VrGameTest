extends Node3D
## A small patch to try cutting, collecting and planting. swing() moves the knife along a path as
## a hand would, so it can be watched and photographed without a headset. It stands in for the
## player: `head`, `left_hand` and `right_hand` are what the farming systems look for.

@onready var knife: Knife = $Knife
@onready var harvest: Harvest = $Harvest
@onready var bed: Bed = $Bed

@onready var head: Node3D = $Camera
var left_hand := PlayerHand.new()
var right_hand := PlayerHand.new()
var kinds: Dictionary[StringName, PlantKind] = {}
var plants: Array[Plant] = []


func _ready() -> void:
	add_to_group(&"player")
	add_child(left_hand)
	add_child(right_hand)
	left_hand.position = Vector3(-0.35, 0.75, 1.0)
	right_hand.held = knife
	_kind(&"mushroom", Placeholder.mushroom(), Color(1.0, 0.72, 0.5), Color(1.0, 0.95, 0.85))
	_kind(&"melon", Placeholder.bulb(), Color(1.0, 0.36, 0.45), Color(0.85, 1.0, 0.7))
	_kind(&"moon", Placeholder.mushroom(Color(0.35, 0.3, 0.95), Color(0.75, 0.85, 1.0)), Color(0.4, 1.0, 0.9), Color(0.85, 0.95, 1.0))
	var row: Array[StringName] = [&"mushroom", &"melon", &"moon"]
	for i in 3:
		var plant := Plant.new()
		plant.kind = kinds[row[i]]
		plant.position = Vector3((i - 1) * 0.5, 0.0, 0.0)
		plant.scale = Vector3.ONE * [1.15, 1.0, 0.9][i]
		add_child(plant)
		plants.append(plant)


func _kind(id: StringName, mesh: Mesh, inside: Color, rind: Color) -> void:
	var kind := PlantKind.new()
	kind.id = id
	kind.mesh = mesh
	kind.inside_color = inside
	kind.rind_color = rind
	kind.regrow_seconds = 6.0
	kind.grow_seconds = 8.0
	kinds[id] = kind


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
