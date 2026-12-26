class_name LoosePiece
extends RigidBody3D
## One bit of a cut plant. Made and reused by PieceManager; never free it yourself.

enum State { FREE, HELD, TAKEN, PLACED }

## Pieces shorter than this can not be cut again.
const MIN_CUT_SIZE := 0.12
## Longer pieces do not fly to the player. They are solid ground until cut smaller.
const BIG_SIZE := 1.2
## Pieces fall gently for a moment after a cut, so they can be cut again in the air.
const HANG_TIME := 1.0
const HANG_GRAVITY := 0.35


## The seeds of one plant, shared by all its pieces. The first pieces to arrive get them.
class Crop:
	var seeds_left := 0

	func _init(seeds: int) -> void:
		seeds_left = seeds

var kind: PlantKind
var data: SliceMesh
var state := State.FREE
var crop: Crop
## PieceManager.clock when it was made. Every cut makes new pieces, so the wait starts over.
var cut_at := 0.0
## The knife swing that made this piece. The same swing does not cut it again.
var swing := 0
## Longest side in metres.
var length := 0.0
var hold := 0.0
var last_velocity := Vector3.ZERO
## Speed and spin it gets when the short hold after the cut ends.
var start_velocity := Vector3.ZERO
var start_spin := Vector3.ZERO

## Moves this piece by code, or null. Then the state is PLACED.
var mover: PieceMover
## Where the middle of the shape is in this body. Only a piece that lost a part while it was PLACED has one.
var shift := Vector3.ZERO

## Draws this piece together with others, or null while it draws itself.
var batch: PieceBatch

var mesh: ArrayMesh:
	get: return _visual.mesh
	set(value): _visual.mesh = value

var _visual := MeshInstance3D.new()
var _collision := CollisionShape3D.new()
var _hull := ConvexPolygonShape3D.new()
## Every hollow of the shape. Bodies that fall can not have it.
var _exact := ConcavePolygonShape3D.new()
var _has_exact := false
var _faces: PackedVector3Array
var _busy := false


func _init() -> void:
	collision_layer = 2
	collision_mask = 1 | 2
	angular_damp = 0.6
	linear_damp = 0.05
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.9
	physics_material_override.bounce = 0.08
	# Godot Physics complains about a convex shape without a volume, so it starts as a crumb.
	_hull.points = [Vector3.ZERO, Vector3.RIGHT * 0.01, Vector3.UP * 0.01, Vector3.BACK * 0.01]
	_collision.shape = _hull
	add_child(_visual)
	add_child(_collision)


func fill(part: PieceManager.Part, of_kind: PlantKind, shifted := Vector3.ZERO) -> void:
	shift = shifted
	kind = of_kind
	data = part.data
	mesh = part.mesh
	_hull.points = part.hull
	_faces = part.faces
	_has_exact = false
	_collision.position = shift
	var box := part.hull
	var low := box[0]
	var high := box[0]
	for p in box:
		low = low.min(p)
		high = high.max(p)
	var size := high - low
	length = maxf(size.x, maxf(size.y, size.z))
	mass = clampf(data.volume * kind.density, 0.05, 20.0)
	_visual.transform = Transform3D(Basis.IDENTITY, shift)
	show_itself(true)
	_busy = false
	set_state(state if mover != null else State.FREE)
	if state == State.PLACED:
		feel_exact()


## Nothing is cutting or moving it.
func is_idle() -> bool:
	return state == State.FREE and not _busy


func is_big() -> bool:
	return length > BIG_SIZE and not kind.always_flies


func has_seed() -> bool:
	return crop != null and crop.seeds_left > 0


func show_size(size: float) -> void:
	_visual.scale = Vector3.ONE * size


func show_itself(on: bool) -> void:
	_visual.visible = on


func drawn_at() -> Transform3D:
	return global_transform * _visual.transform


## HELD: hanging still for a moment. TAKEN: something else is moving it, no physics.
## PLACED: moved by code but solid, to stand on and hold.
func set_state(to: State) -> void:
	state = to
	collision_layer = 3 if to == State.PLACED or is_big() else 2
	if to == State.PLACED:
		freeze = true
	_collision.shape = _exact if to == State.PLACED and _has_exact else _hull
	freeze = to != State.FREE
	_collision.disabled = to == State.TAKEN


## Solid down to every hollow, while it is PLACED. Costs about as much as a cut.
func feel_exact() -> void:
	if state != State.PLACED or _has_exact or _faces.is_empty():
		return
	_exact.set_faces(_faces)
	_has_exact = true
	_collision.shape = _exact


func let_go() -> void:
	set_state(State.FREE)
	linear_velocity = start_velocity
	angular_velocity = start_spin
	last_velocity = start_velocity
	gravity_scale = HANG_GRAVITY


## Cuts along a plane in world space. False if it can not be cut right now.
func cut(plane: Plane, velocity: Vector3, by_swing: int, knife: Knife = null) -> bool:
	if _busy or state == State.TAKEN or (by_swing != 0 and by_swing == swing):
		return false
	if length < MIN_CUT_SIZE or kind.blunts(velocity, by_swing, knife):
		return false
	_busy = true
	swing = by_swing
	var job := PieceManager.Job.new()
	job.data = data
	job.plane = _shape_place().affine_inverse() * plane
	job.material = kind.material
	job.exact = mover != null
	job.done = _on_sliced.bind(velocity, knife)
	PieceManager.of(self).slice(job)
	return true


func _on_sliced(job: PieceManager.Job, velocity: Vector3, knife: Knife) -> void:
	_busy = false
	if job.parts.is_empty() or state == State.TAKEN or not is_inside_tree():
		return
	var pieces := PieceManager.of(self)
	var place := _shape_place()
	var kept := mover.keep(job.parts) if mover != null else null
	if kept != null:
		kept.taken = true
	pieces.throw(job, place, kind, crop, linear_velocity, velocity, swing)
	pieces.cut_effects(job, place, kind, velocity, knife)
	if kept == null:
		pieces.recycle(self)
		return
	# Still the same body, so whoever holds it does not notice.
	pieces.draw_alone(self)
	fill(kept, kind, shift + kept.offset)


func _shape_place() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, shift)
