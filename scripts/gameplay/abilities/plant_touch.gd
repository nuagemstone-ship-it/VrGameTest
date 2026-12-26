class_name PlantTouch
extends Node3D
## Listens to the player once for all plants, and tells the plant that was touched.
## Made on demand by PlantTouch.watch().

const GROUP := &"plant_touch"

var _player: Player
var _foot := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	# A little rounder than the player's own foot, so it finds the same edge.
	_foot.shape = SphereShape3D.new()
	(_foot.shape as SphereShape3D).radius = Player.LEG_RADIUS + 0.02
	_foot.collision_mask = 1


static func watch(node: Node) -> void:
	if node.get_tree().get_first_node_in_group(GROUP) == null:
		var made := PlantTouch.new()
		made.name = "PlantTouch"
		made.add_to_group(GROUP)
		node.get_tree().root.add_child.call_deferred(made)


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_player):
		return
	_player = PlantAbility.find_player(self)
	if _player == null:
		return
	for hand in _player.hands:
		hand.planted.connect(_on_planted.bind(hand))
		hand.gripped.connect(_on_gripped.bind(hand))
	_player.landed.connect(_on_landed)


func _ability_of(body: Object) -> PlantAbility:
	var plant := body as Plant
	return plant.ability if plant != null and not plant.is_asleep else null


func _on_planted(_at: Vector3, normal: Vector3, _speed: float, hand: PlayerHand) -> void:
	var ability := _ability_of(hand.surface.node)
	if ability != null:
		ability.touched(_player, normal, -hand.velocity.dot(normal))


func _on_gripped(body: Node3D, hand: PlayerHand) -> void:
	var ability := _ability_of(body)
	if ability != null:
		ability.gripped(_player, hand)


## The player does not know yet what it landed on, so this looks for itself.
func _on_landed(speed: float) -> void:
	var space := get_world_3d().direct_space_state
	_foot.transform.origin = _player.head.global_position
	_foot.motion = _player.global_position + Vector3.DOWN * 0.3 - _foot.transform.origin
	_foot.transform.origin += _foot.motion * space.cast_motion(_foot)[1]
	_foot.motion = Vector3.ZERO
	var hit := space.get_rest_info(_foot)
	if hit.is_empty():
		return
	var ability := _ability_of(instance_from_id(hit.collider_id))
	if ability != null:
		ability.touched(_player, hit.normal, speed)
