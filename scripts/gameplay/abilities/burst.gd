class_name Burst
extends PlantAbility
## A crystal cut with a lit blade throws its light around: the light steps nearby all come out.


func was_cut(_job: PieceManager.Job, _velocity: Vector3, _swing: int, knife: Knife) -> void:
	if knife == null or not knife.is_lit():
		return
	var middle := plant.global_transform * plant.kind.bounds.get_center()
	PieceManager.of(self).cloud(middle, plant.kind.inside_color, 0.8)
	Sounds.play(plant, &"bell", middle, 1.5, 2.0)
	get_tree().call_group(LightSteps.GROUP, &"burst", middle)
