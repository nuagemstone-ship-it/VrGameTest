class_name FloatOff
extends PlantAbility
## Cut a melon from its stalk and it floats off whole, and carries you.

## With less than this much of it left on the root, it counts as cut from the stalk.
const ROOTED := 0.15

var ride: FloatingMelon


func was_cut(job: PieceManager.Job, _velocity: Vector3, swing: int, _knife: Knife) -> void:
	if job.data != plant.kind.data or plant.stump.volume > ROOTED * plant.kind.data.volume:
		return
	var part := _big_part(job)
	if part == null:
		return
	part.taken = true
	var pieces := PieceManager.of(self)
	var at := plant.global_transform
	var melon := pieces.add_piece(part, plant.kind, Transform3D(at.basis.orthonormalized(), at * part.offset))
	melon.crop = plant.crop()
	melon.swing = swing
	ride = FloatingMelon.new()
	ride.float_off(melon, not plant.in_bed)
	melon.feel_exact()
	_pass_hands(plant, melon)


## Hands that hold the plant now hold the part that leaves, at the same place.
func _pass_hands(from: Node3D, to: LoosePiece) -> void:
	for hand in hands_on(find_player(self), from):
		var near := INF
		for p in to.data.hull_points():
			near = minf(near, (to.global_transform * p).distance_to(hand.spot))
		if near > 0.6:
			continue
		hand.surface.hold(to, to.get_rid(), hand.surface.now())
		hand._touch.hold(to, to.get_rid(), hand._touch.shown())
