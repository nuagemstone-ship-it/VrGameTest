class_name LoosePiece
extends RigidBody3D
## One bit of a cut plant. Made and reused by PieceManager; never free it yourself.

enum State { FREE, HELD, TAKEN }

## Smaller than this in every direction and it can not be cut again.
const MIN_CUT_SIZE := 0.05

var kind: PlantKind
var data: SliceMesh
var state := State.FREE
## Seeds the player gets for it. Shared out over the parts when it is cut again.
var worth := 0
## PieceManager.clock when it was made. Every cut makes new pieces, so the wait starts over.
var cut_at := 0.0
## The knife swing that made this piece. The same swing does not cut it again.
var swing := 0
var hold := 0.0
var last_velocity := Vector3.ZERO
## Speed and spin it gets when the short hold after the cut ends.
var start_velocity := Vector3.ZERO
var start_spin := Vector3.ZERO

var mesh: ArrayMesh:
	get: return _visual.mesh
	set(value): _visual.mesh = value

var _visual := MeshInstance3D.new()
var _collision := CollisionShape3D.new()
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
	var crumb := ConvexPolygonShape3D.new()
	crumb.points = [Vector3.ZERO, Vector3.RIGHT * 0.01, Vector3.UP * 0.01, Vector3.BACK * 0.01]
	_collision.shape = crumb
	add_child(_visual)
	add_child(_collision)


func fill(part: PieceManager.Part, of_kind: PlantKind) -> void:
	kind = of_kind
	data = part.data
	mesh = part.mesh
	(_collision.shape as ConvexPolygonShape3D).points = part.hull
	mass = clampf(data.volume * kind.density, 0.05, 20.0)
	_visual.transform = Transform3D.IDENTITY
	_busy = false
	set_state(State.FREE)


## Free to be collected: nothing is cutting or moving it.
func is_idle() -> bool:
	return state == State.FREE and not _busy


func show_size(size: float) -> void:
	_visual.scale = Vector3.ONE * size


## HELD: hanging still for a moment. TAKEN: something else is moving it, no physics.
func set_state(to: State) -> void:
	state = to
	freeze = to != State.FREE
	_collision.disabled = to == State.TAKEN


func let_go() -> void:
	set_state(State.FREE)
	linear_velocity = start_velocity
	angular_velocity = start_spin
	last_velocity = start_velocity


## Cuts along a plane in world space. False if it can not be cut right now.
func cut(plane: Plane, velocity: Vector3, by_swing: int, knife: Knife = null) -> bool:
	if _busy or state == State.TAKEN or (by_swing != 0 and by_swing == swing):
		return false
	var size := data.aabb().size
	if maxf(size.x, maxf(size.y, size.z)) < MIN_CUT_SIZE:
		return false
	_busy = true
	swing = by_swing
	var job := PieceManager.Job.new()
	job.data = data
	job.plane = global_transform.affine_inverse() * plane
	job.material = kind.material
	job.done = _on_sliced.bind(velocity, knife)
	PieceManager.of(self).slice(job)
	return true


func _on_sliced(job: PieceManager.Job, velocity: Vector3, knife: Knife) -> void:
	_busy = false
	if job.parts.is_empty() or state == State.TAKEN or not is_inside_tree():
		return
	var pieces := PieceManager.of(self)
	pieces.throw(job, global_transform, kind, worth, linear_velocity, velocity, swing)
	pieces.cut_effects(job, global_transform, kind, velocity, knife)
	pieces.recycle(self)
