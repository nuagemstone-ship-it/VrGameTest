class_name Sweep
extends RefCounted
## Slides a shape through the level and stops it at the first surface.
## Used for hands, head and body, so nothing can skip through a thin wall.
##
## Godot's default physics engine misses shallow hits on large shapes and can stop up to 2 cm too deep.
## Jolt does not. So without Jolt every result is checked and put right, which costs one more query.

const WORLD := 1
const SKIN := 0.001

## Where the shape ended up.
var position := Vector3.ZERO
var normal := Vector3.UP
var point := Vector3.ZERO
var collider: Node3D
var rid: RID
## The part of the move that was stopped.
var left_over := Vector3.ZERO
## How far something else pushed the shape out of the way.
var shoved := Vector3.ZERO

var _space: RID
var _body: RID
var _shape: Shape3D
var _radius: float
var _offset: Vector3
var _params := PhysicsTestMotionParameters3D.new()
var _result := PhysicsTestMotionResult3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _overlap: PhysicsShapeQueryParameters3D


func _init(world: World3D, shape: Shape3D, radius: float, offset := Vector3.ZERO) -> void:
	_space = world.space
	_shape = shape
	_radius = radius
	_body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(_body, PhysicsServer3D.BODY_MODE_KINEMATIC)
	PhysicsServer3D.body_set_collision_layer(_body, 0)
	PhysicsServer3D.body_set_collision_mask(_body, WORLD)
	PhysicsServer3D.body_add_shape(_body, shape.get_rid(), Transform3D(Basis.IDENTITY, offset))
	PhysicsServer3D.body_set_state(_body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis.IDENTITY, Vector3(0, 10000, 0)))
	PhysicsServer3D.body_set_space(_body, _space)
	_params.margin = SKIN
	_params.max_collisions = 1
	_ray.collision_mask = WORLD
	_offset = offset
	if ProjectSettings.get_setting("physics/3d/physics_engine") != "Jolt Physics":
		_overlap = PhysicsShapeQueryParameters3D.new()
		_overlap.shape = shape
		_overlap.collision_mask = WORLD


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _body.is_valid():
		PhysicsServer3D.free_rid(_body)


## Moves the shape from a point. Returns true if a surface stopped it.
func cast(from: Vector3, motion: Vector3) -> bool:
	var hit := _sweep(from, motion)
	if hit and Surface.catch_up(collider, rid):
		hit = _sweep(from, motion)
	return hit


func _sweep(from: Vector3, motion: Vector3) -> bool:
	_params.from = Transform3D(Basis.IDENTITY, from)
	_params.motion = motion
	var hit := PhysicsServer3D.body_test_motion(_body, _params, _result)
	position = from + _result.get_travel()
	left_over = _result.get_remainder()
	shoved = _result.get_travel() + left_over - motion
	if hit:
		normal = _result.get_collision_normal()
		point = _result.get_collision_point()
		collider = _result.get_collider() as Node3D
		rid = _result.get_collider_rid()
	if _overlap != null:
		hit = _put_right(from, motion) or hit
	# Backstop: the middle of the shape may never cross a surface.
	if motion.length_squared() > 1e-8 or shoved.length_squared() > 1e-8:
		_ray.from = from
		_ray.to = position
		var cut := PhysicsServer3D.space_get_direct_state(_space).intersect_ray(_ray)
		if not cut.is_empty() and cut.normal != Vector3.ZERO:
			var way := (position - from).normalized()
			var room := maxf((cut.position - from).dot(way) - (_radius + SKIN) / maxf(-way.dot(cut.normal), 0.2), 0.0)
			position = from + way * room
			left_over = from + motion - position
			shoved = Vector3.ZERO
			normal = cut.normal
			point = cut.position
			collider = cut.collider as Node3D
			rid = cut.rid
			hit = true
	return hit


## Moves the shape back out if it ended inside something. Returns true if it was moving into it.
func _put_right(from: Vector3, motion: Vector3) -> bool:
	_overlap.transform.origin = position + _offset
	var found := PhysicsServer3D.space_get_direct_state(_space).get_rest_info(_overlap)
	if found.is_empty():
		return false
	var n: Vector3 = found.normal
	var to_middle: Vector3 = position - found.point
	if _shape is CapsuleShape3D:
		# Nearest point on the line through the capsule.
		var low := _offset.y - ((_shape as CapsuleShape3D).height * 0.5 - _radius)
		to_middle.y += clampf(-to_middle.y + n.y * _radius, low, 0.0)
	var deep := _radius - to_middle.dot(n)
	if deep < SKIN:
		return false
	var way := (position - from).normalized()
	var into := -way.dot(n)
	if into > 0.1:
		position -= way * minf(deep / into, position.distance_to(from))
	else:
		position += n * deep
	left_over = from + motion - position
	if into <= 0.1:
		shoved = n * deep
		left_over = Vector3.ZERO
		return false
	normal = n
	point = found.point
	rid = found.rid
	collider = instance_from_id(found.collider_id) as Node3D
	return true
