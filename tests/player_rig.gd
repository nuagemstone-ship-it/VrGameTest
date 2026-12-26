extends Node3D
## Test helper: a player in an empty level, driven by scripted head and hands instead of a headset.
## Steps the movement by hand, so ten seconds take a moment and any refresh rate can be tried.

const PLAYER := preload("res://scenes/player/player.tscn")

var hz := 90.0
var player: Player
## Shake added to every tracked position, metres.
var noise := 0.0
## Head inside the room, before shake. Hands are relative to the head.
var head := Vector3(0, 1.6, 0)
var left := Vector3(-0.2, -0.3, -0.35)
var right := Vector3(0.2, -0.3, -0.35)
## Called after every step.
var ticked := Callable()
var failed := false

var _random := RandomNumberGenerator.new()


func start(at := Vector3.ZERO, rate := 90.0) -> void:
	hz = rate
	_random.seed = 7
	player = PLAYER.instantiate()
	player.position = at
	add_child(player)
	player.feel.reset()
	player.set_physics_process(false)
	apply()
	player.teleport(Transform3D(Basis.IDENTITY, at))


## Ends this player so another run can start in the same level.
func finish() -> void:
	player.free()
	noise = 0.0
	head = Vector3(0, 1.6, 0)
	ticked = Callable()


func eyes() -> Vector3:
	return player.head.global_position


func box(size: Vector3, at: Vector3, turn := Vector3.ZERO, body: PhysicsBody3D = null) -> PhysicsBody3D:
	if body == null:
		body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	return _put(body, shape, at, turn)


## Same box, but as a triangle mesh like the scenery from Blender.
func mesh_box(size: Vector3, at: Vector3, turn := Vector3.ZERO) -> PhysicsBody3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	return _put(StaticBody3D.new(), shape, at, turn)


func _put(body: PhysicsBody3D, shape: CollisionShape3D, at: Vector3, turn: Vector3) -> PhysicsBody3D:
	body.add_child(shape)
	body.position = at
	body.rotation_degrees = turn
	add_child(body)
	return body


## Puts the scripted pose on the tracked nodes.
func apply() -> void:
	player.head.position = head + _shake() * 0.3
	_place(player.left_hand, left)
	_place(player.right_hand, right)


func _place(hand: PlayerHand, from_head: Vector3) -> void:
	hand.controller.position = head + from_head + _shake() - Vector3(0, -0.01, -player.feel.hand_forward)


func _shake() -> Vector3:
	return Vector3(_random.randfn(), _random.randfn(), _random.randfn()) * noise


func tick() -> void:
	apply()
	player.step(1.0 / hz)
	if ticked.is_valid():
		ticked.call()


func run(seconds: float) -> void:
	for i in roundi(seconds * hz):
		tick()


## Moves hands (relative to the head) to new places at an even speed.
func glide(seconds: float, new_left: Vector3, new_right: Vector3, new_head := head) -> void:
	var from: Array[Vector3] = [left, right, head]
	var steps := maxi(roundi(seconds * hz), 1)
	for i in steps:
		var t := (i + 1.0) / steps
		left = from[0].lerp(new_left, t)
		right = from[1].lerp(new_right, t)
		head = from[2].lerp(new_head, t)
		tick()


func check(what: String, ok: bool, detail := "") -> void:
	print("PASS " if ok else "FAIL ", what, "" if detail.is_empty() else "  [%s]" % detail)
	failed = failed or not ok


## True if a ball at this place is touching geometry.
func inside(at: Vector3, radius: float) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = SphereShape3D.new()
	(ask.shape as SphereShape3D).radius = radius
	ask.transform.origin = at
	ask.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


## True if the straight line between two places crosses a surface.
func crosses(from: Vector3, to: Vector3) -> bool:
	if from.is_equal_approx(to):
		return false
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()
