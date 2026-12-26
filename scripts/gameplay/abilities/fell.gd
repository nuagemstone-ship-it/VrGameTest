class_name Fell
extends PlantAbility
## Cut a tower and it falls like a tree, and lies there as a bridge until the stump has grown back.

const INWARDS := 0.4

## Which way it falls in the cave, from the layout: 1 towards larger angles round the shaft, -1 smaller.
## 0 falls the way the blade went.
var side := 0.0

var _beam: Beam


func _ready() -> void:
	var note := String(plant.get_meta(&"layout_note", ""))
	if note.contains("larger angle"):
		side = 1.0
	elif note.contains("smaller angle"):
		side = -1.0


func was_cut(job: PieceManager.Job, velocity: Vector3, swing: int, _knife: Knife) -> void:
	var part := _big_part(job)
	if part == null:
		return
	if is_instance_valid(_beam):
		_beam.drop()
	part.taken = true
	var pieces := PieceManager.of(self)
	var at := plant.global_transform
	var trunk := pieces.add_piece(part, plant.kind, Transform3D(at.basis.orthonormalized(), at * part.offset))
	trunk.crop = plant.crop()
	trunk.swing = swing
	_beam = Beam.new()
	_beam.fall(trunk, at * job.center, _way(velocity), sqrt(job.area) * 0.5, plant, side != 0.0)


func _way(velocity: Vector3) -> Vector3:
	var at := plant.global_position
	var out := Vector3(at.x, 0.0, at.z)
	# Along the wall and a little inwards, to the ledge next to it.
	var way := Vector3(-out.z, 0.0, out.x) * side - out * INWARDS if side != 0.0 else Vector3(velocity.x, 0.0, velocity.z)
	return way.normalized() if way.length() > 0.01 else Vector3.RIGHT


func grew_back() -> void:
	if is_instance_valid(_beam):
		_beam.shrink()
