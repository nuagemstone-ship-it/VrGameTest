class_name PlantAbility
extends Node3D
## What a plant does to the player besides being harvested, GAME_PLAN 2.2. A plant adds its own as a child.
## Things that carry the player move in the physics step, before the player's own.

var plant: Plant


## The ability of a kind of plant, or null.
static func make(of_plant: Plant) -> PlantAbility:
	var out: PlantAbility
	match of_plant.kind.id:
		&"mushroom_cap":
			out = Bounce.new()
		&"mushroom_puff":
			out = Kick.new()
		&"mushroom_tower":
			out = Fell.new()
		&"crop_crystalroot":
			out = Burst.new()
		&"crop_melon":
			out = FloatOff.new()
		&"crop_vine":
			out = null if of_plant.in_bed else Swing.new()
		&"crop_spiral":
			out = Bounce.new() if of_plant.in_bed else Snap.new()
	if out != null:
		out.plant = of_plant
	return out


func _init() -> void:
	process_physics_priority = -20


## A hand or the body came down on it. `impact` is the speed into the surface.
func touched(_player: Player, _normal: Vector3, _impact: float) -> void:
	pass


## A hand took hold of it.
func gripped(_player: Player, _hand: PlayerHand) -> void:
	pass


## Right after a cut, before the loose parts drop. Set `taken` on a part to do something else with it.
func was_cut(_job: PieceManager.Job, _velocity: Vector3, _swing: int, _knife: Knife) -> void:
	pass


## The plant furled up, or opened. With 0 seconds at once.
func fell_asleep() -> void:
	pass


func woke(_seconds: float) -> void:
	pass


func grew_back() -> void:
	pass


## The longest loose part, if it is long enough to carry somebody.
func _big_part(job: PieceManager.Job) -> PieceManager.Part:
	var best: PieceManager.Part = null
	for part in job.parts:
		if part.data.root < 0 and part.length > LoosePiece.BIG_SIZE and (best == null or part.length > best.length):
			best = part
	return best


## Hands on this body, as far as they are within `room` of a point set in its space.
static func hands_on(player: Player, body: Node3D) -> Array[PlayerHand]:
	var out: Array[PlayerHand] = []
	if player != null:
		for hand in player.hands:
			if hand.is_touching() and hand.surface.node == body:
				out.append(hand)
	return out


static func find_player(node: Node) -> Player:
	return node.get_tree().get_first_node_in_group(&"player") as Player
