class_name Surface
extends RefCounted
## A spot on something solid. If the thing moves or turns, the spot goes with it.

var node: Node3D
var rid: RID
var _start: Transform3D
var _physics_local := Transform3D.IDENTITY
var _shown_local := Transform3D.IDENTITY
var _at := Transform3D.IDENTITY


## Remembers a place and facing on a body.
func hold(body: Node3D, body_rid: RID, at: Transform3D) -> void:
	node = body
	rid = body_rid
	_at = at
	_start = _physics_now()
	_physics_local = _start.affine_inverse() * at
	_shown_local = _shown_now().affine_inverse() * at


## Physics hears about a body that a script moved only after the step. This tells it now, so the first touch
## of something moving is not one step behind. Returns true if the body was somewhere else.
static func catch_up(body: Node3D, body_rid: RID) -> bool:
	if body == null:
		return false
	var before: Transform3D = PhysicsServer3D.body_get_state(body_rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
	body.force_update_transform()
	return before != PhysicsServer3D.body_get_state(body_rid, PhysicsServer3D.BODY_STATE_TRANSFORM)


func is_gone() -> bool:
	return not is_instance_valid(node) or not node.is_inside_tree()


## Where the spot is for physics. Exactly the same number every time if the body has not moved.
func now() -> Transform3D:
	if is_gone():
		return _at
	catch_up(node, rid)
	var body := _physics_now()
	return _at if body == _start else body * _physics_local


## Where the spot is drawn this frame.
func shown() -> Transform3D:
	if is_gone():
		return _at
	return _at if _physics_now() == _start else _shown_now() * _shown_local


func _physics_now() -> Transform3D:
	return (PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D).orthonormalized()


func _shown_now() -> Transform3D:
	return node.global_transform.orthonormalized()
