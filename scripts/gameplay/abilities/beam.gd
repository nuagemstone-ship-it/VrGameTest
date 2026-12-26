class_name Beam
extends PieceMover
## A felled trunk. It tips over the edge of its stump, slow and then fast, until its upper half lies on something.

signal landed

const SECONDS := 1.4
## Angles it can come to rest at, degrees from upright. Steeper it is no bridge, so before that it brushes past things.
const EARLIEST := 75
const LATEST := 150
## It may turn this far to find something to land on, degrees.
const TURNS: Array[float] = [0.0, -12.0, 12.0, -24.0, 24.0]
## It rests on this upper part. The foot may sink a little into the ledge it stood on.
const RESTS_ON := 0.4
## With nothing to land on it stays hanging on its stump like this.
const HANGING := 97.0

## Where it comes to rest, degrees from upright.
var rest_angle := 0.0
var has_landed := false

var _hinge := Vector3.ZERO
var _axis := Vector3.RIGHT
var _upright := Transform3D.IDENTITY
var _time := 0.0
var _angle := 0.0


## `way` is where it should fall. If it `may_turn` it picks the landing place nearest to that.
func fall(trunk: LoosePiece, center: Vector3, way: Vector3, foot: float, stump: Plant, may_turn: bool) -> void:
	_upright = trunk.global_transform
	start(trunk)
	# It hardly moves in the first moments, so the heavy parts wait for frames of their own.
	var pieces := PieceManager.of(trunk)
	pieces.do_later(_plan.bind(center, way, foot, stump, may_turn))
	pieces.do_later(trunk.feel_exact)


func _plan(center: Vector3, way: Vector3, foot: float, stump: Plant, may_turn: bool) -> void:
	if piece == null or not is_instance_valid(stump):
		return
	var trunk := piece
	var ask := _upper_part()
	ask.exclude = [stump.get_rid(), trunk.get_rid()] + _around(ask, stump)
	for turn: float in TURNS if may_turn else [0.0]:
		var to := way.rotated(Vector3.UP, deg_to_rad(turn))
		_axis = Vector3.UP.cross(to).normalized()
		_hinge = center + to * foot
		rest_angle = _find_rest(ask)
		if rest_angle < LATEST:
			return
	_axis = Vector3.UP.cross(way).normalized()
	_hinge = center + way * foot
	rest_angle = HANGING


func _at(degrees: float) -> Transform3D:
	var turn := Basis(_axis, deg_to_rad(degrees))
	return Transform3D(turn * _upright.basis, _hinge + turn * (_upright.origin - _hinge))


## The part that comes to lie on something.
func _upper_part() -> PhysicsShapeQueryParameters3D:
	var points := piece.data.hull_points()
	var up := _upright.basis.inverse() * Vector3.UP
	var low := INF
	var high := -INF
	for p in points:
		low = minf(low, p.dot(up))
		high = maxf(high, p.dot(up))
	var upper := PackedVector3Array()
	for p in points:
		if p.dot(up) > lerpf(low, high, RESTS_ON):
			upper.append(p)
	var shape := ConvexPolygonShape3D.new()
	shape.points = upper if upper.size() > 3 else points
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.collision_mask = 1
	return ask


## What does not stop it: the ledge it stood on, and what it touched already, like the wall beside it.
func _around(ask: PhysicsShapeQueryParameters3D, stump: Plant) -> Array[RID]:
	var out: Array[RID] = []
	var space := piece.get_world_3d().direct_space_state
	ask.transform = _upright
	ask.exclude = [stump.get_rid(), piece.get_rid()]
	for hit in space.intersect_shape(ask, 8):
		out.append(hit.rid)
	var foot := stump.global_position
	var down := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.2, foot + Vector3.DOWN * 0.5, 1, [stump.get_rid(), piece.get_rid()])
	var under := space.intersect_ray(down)
	if not under.is_empty():
		out.append(under.rid)
	return out


func _find_rest(ask: PhysicsShapeQueryParameters3D) -> float:
	var space := piece.get_world_3d().direct_space_state
	for degrees in range(EARLIEST, LATEST, 5):
		ask.transform = _at(degrees)
		if space.intersect_shape(ask, 1).is_empty():
			continue
		var free := degrees - 5.0
		var hit := float(degrees)
		for i in 6:
			ask.transform = _at((free + hit) * 0.5)
			if space.intersect_shape(ask, 1).is_empty():
				free = (free + hit) * 0.5
			else:
				hit = (free + hit) * 0.5
		return hit
	return LATEST


func _physics_process(delta: float) -> void:
	if piece == null or rest_angle == 0.0 or has_landed and _time > SECONDS + 0.6:
		return
	_time += delta
	var t := _time / SECONDS
	if t < 1.0:
		_angle = rest_angle * pow(t, 2.6)
	else:
		if not has_landed:
			has_landed = true
			_land()
		# One small rebound.
		var after := (_time - SECONDS) / 0.5
		_angle = rest_angle - (1.6 * sin(after * PI) if after < 1.0 else 0.0)
	piece.global_transform = _at(_angle)


func _land() -> void:
	var tip := piece.global_transform * (_upright.basis.inverse() * Vector3.UP * piece.length * 0.4)
	Sounds.play(piece, &"thud", tip, 0.5, 6.0, false)
	PieceManager.of(piece).cloud(tip, piece.kind.rind_color, 0.5)
	var player := PlantAbility.find_player(self)
	if player != null and player.head.global_position.distance_to(tip) < 8.0:
		for hand in player.hands:
			hand.pulse(0.6, 0.08)
	landed.emit()


## Chop it up from the end: what still lies on the stump stays.
func keep(parts: Array[PieceManager.Part]) -> PieceManager.Part:
	var foot := piece.global_transform.affine_inverse() * _hinge - piece.shift
	var best: PieceManager.Part = null
	var near := 0.6
	for part in parts:
		for p in part.hull:
			if (p + part.offset).distance_to(foot) < near:
				near = (p + part.offset).distance_to(foot)
				best = part
	return best if best != null and best.length > LoosePiece.BIG_SIZE else null


## The stump is whole again.
func shrink() -> void:
	var old := piece
	stop()
	if old != null:
		PieceManager.of(old).shrink_away(old, 2.0)


## Something new comes down where this one lies.
func drop() -> void:
	var old := piece
	stop()
	if old != null:
		old.set_state(LoosePiece.State.FREE)
