class_name Bounce
extends PlantAbility
## A springy top. Come down on it and it throws you straight up, and keeps your sideways speed.
## A gentle touch is just ground.

const HARD := 1.0
const SPRING := 1.2
const LEAST := 5.0
const MOST := 8.0


func touched(player: Player, normal: Vector3, impact: float) -> void:
	if impact < HARD or normal.y < 0.4 or plant.stump != plant.kind.data:
		return
	var up := clampf(SPRING * impact, LEAST, MOST)
	for hand in player.hands:
		hand.release()
		hand.pulse(0.9, 0.06)
	player.velocity = Vector3(player.velocity.x, up, player.velocity.z)
	plant.squash(remap(up, LEAST, MOST, 0.2, 0.4))
	Sounds.play(plant, &"boing", plant.global_position, remap(up, LEAST, MOST, 0.85, 1.25))
