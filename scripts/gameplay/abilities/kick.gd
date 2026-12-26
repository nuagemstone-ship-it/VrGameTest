class_name Kick
extends PlantAbility
## Slap it and it bursts: the cloud throws you away from it and up. It is back soon.

const SLAP := 1.5
const SPEED := 9.0
const CUT_SPEED := 3.0
const BACK_AFTER := 8.0


func touched(player: Player, _normal: Vector3, impact: float) -> void:
	if impact < SLAP or plant.is_growing():
		return
	for hand in player.hands:
		hand.release()
		hand.pulse(1.0, 0.08)
	player.velocity = _away(player) * SPEED
	_cloud(1.0)
	plant.pop(BACK_AFTER)


func was_cut(_job: PieceManager.Job, _velocity: Vector3, _swing: int, knife: Knife) -> void:
	_cloud(0.6)
	var player := find_player(self)
	# Only for the hand that did it, not for pieces cut from afar in tests or by falling things.
	if player != null and knife != null and not player.is_supported():
		player.velocity = _away(player) * CUT_SPEED


func _away(player: Player) -> Vector3:
	var middle := plant.global_transform * plant.kind.bounds.get_center()
	return ((player.head.global_position - middle).normalized() + Vector3.UP).normalized()


func _cloud(size: float) -> void:
	var middle := plant.global_transform * plant.kind.bounds.get_center()
	PieceManager.of(self).cloud(middle, plant.kind.seed_color, size)
	Sounds.play(plant, &"puff", middle, 1.2 - 0.3 * size, 0.0 if size > 0.9 else -5.0)
