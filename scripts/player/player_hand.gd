class_name PlayerHand
extends Node3D
## One of the player's hands. See docs/BLUEPRINT.md.
##
## The hand is a small ball in the palm. It is FREE, PLANTED (pressed on something) or GRIPPING.
## Planted and gripping hands are a fixed spot on a surface. They never slide.
## Player moves the body so the real hand and that spot line up.
## This node is the hand you see, so items can be placed with its transform.

signal planted(point: Vector3, normal: Vector3, speed: float)
signal unplanted
signal gripped(body: Node3D)
signal ungripped

enum { FREE, PLANTED, GRIPPING }

## How far the fingers close round an item. More would push them through a thick handle.
const HELD_CURL := 0.55
const RADIUS := 0.05
const SQUEEZE_ON := 0.5
const SQUEEZE_OFF := 0.35
## A squeeze may come this early and still take hold when the hand arrives. Seconds.
const SQUEEZE_EARLY := 0.15
## After letting go of a grip the hand cannot catch on things for this long, so a fling stays clean.
const AFTER_GRIP := 0.12
const SETTLE := 0.05
const FOLLOW_SPEED := 22.0
## How the hand sits on the controller: palms face each other, thumbs up.
const ROLL := deg_to_rad(70.0)

@export var controller: XRController3D
@export var model: HandModel

var held: Holdable
## World speed of the hand, smoothed.
var velocity := Vector3.ZERO

## Buttons, 0 to 1. Read from the controller, or set by tests.
var grip := 0.0
var trigger := 0.0
var stick := Vector2.ZERO
var stick_click := false
var squeezing := false

var state := FREE
## Middle of the palm ball in the world. Always outside geometry.
var spot := Vector3.ZERO
## Where the real hand is, relative to the rig.
var local := Vector3.ZERO
## Which way the surface faces.
var normal := Vector3.UP
var surface := Surface.new()
## Gap between the real hand and the planted hand that is accepted instead of pulling the body.
var slack := Vector3.ZERO
## What is still off after the body moved, when two hands disagree.
var strain := Vector3.ZERO
var pressing := false
## How many times this hand has planted or gripped.
var contacts := 0
## Set while the feel panel has this hand.
var busy := false

var _player: Player
var _feel: Feel
var _ball: Sweep
var _near := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _raw_basis := Basis.IDENTITY
var _calm := Vector3.ZERO
var _seen_controller := false
var _squeeze_age := 10.0
var _squeeze_used := false
var _no_touch := 0.0
## How far a free hand is held back from the real one, by a wall it may not touch yet.
var _behind := Vector3.ZERO
var _step := 0.0
var _impact := 0.0

# What you see
var _touch := Surface.new()
var _laid := Basis.IDENTITY
var _heading := 0.0
var _flat := 0.0
var _slope := 0.0
var _hold := 0.0
var _back := 0.0
var _fingers := 0.0
var _thumb := 0.0
var _settle := 0.0
var _settle_move := Vector3.ZERO
var _settle_turn := Quaternion.IDENTITY


func setup(player: Player) -> void:
	_player = player
	_feel = player.feel
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	_ball = Sweep.new(get_world_3d(), ball, RADIUS)
	_near.shape = SphereShape3D.new()
	_near.collision_mask = Sweep.WORLD
	_ray.collision_mask = Sweep.WORLD


## Short buzz in the controller.
func pulse(strength: float, seconds: float) -> void:
	var amount := clampf(strength * _feel.buzz, 0.0, 1.0)
	if amount > 0.0 and controller.get_is_active():
		controller.trigger_haptic_pulse("haptic", 0.0, amount, seconds, 0.0)


func is_touching() -> bool:
	return state != FREE


## Where a pinch happens: just in front of the knuckles.
func pinch_point() -> Vector3:
	return global_transform * (model.knuckles + Vector3(0, -0.01, -model.finger_length * 0.5))


# --- Reading the controller ---

## Reads buttons and where the real hand is. `head` is the head inside the rig.
func read(head: Vector3, delta: float) -> void:
	if controller.get_is_active():
		_seen_controller = true
	if _seen_controller:
		grip = controller.get_float("grip")
		trigger = controller.get_float("trigger")
		stick = controller.get_vector2("primary")
		stick_click = controller.is_button_pressed("primary_click")
	_squeeze_age += delta
	if not squeezing and grip > SQUEEZE_ON:
		squeezing = true
		_squeeze_age = 0.0
		_squeeze_used = false
	elif squeezing and grip < SQUEEZE_OFF:
		squeezing = false
	_no_touch = maxf(_no_touch - delta, 0.0)

	var place := _hand_place()
	_raw_basis = place.basis
	var chest := head + Vector3(0, -0.2, 0)
	var real := chest + (place.origin - chest) * _feel.reach
	_step = real.distance_to(local)
	local = _calmed(real, delta) if is_touching() else real
	if not is_touching():
		_calm = real
	# Accepted gaps close again while the hand moves, slowly enough not to notice.
	slack = slack.move_toward(Vector3.ZERO, _step * 0.15)


## The room's zero point moved. Keeps what was remembered about the real hand in the same world place.
func room_moved(change: Transform3D) -> void:
	local = change * local
	_calm = change * _calm


func _hand_place() -> Transform3D:
	var roll := -ROLL if model.side < 0.0 else ROLL
	var turn := Basis(Vector3.RIGHT, deg_to_rad(_feel.hand_tilt))
	var c := controller.transform
	return Transform3D(c.basis * turn * Basis(Vector3.BACK, roll), c.origin + c.basis * turn * Vector3(0, -0.01, -_feel.hand_forward))


## Small shakes are smoothed away, real movement passes straight through.
func _calmed(real: Vector3, delta: float) -> Vector3:
	if _feel.steady <= 0.0:
		_calm = real
		return real
	var off := _calm.distance_to(real)
	var slow := 1.0 - exp(-delta / (0.12 * _feel.steady))
	_calm = _calm.lerp(real, lerpf(slow, 1.0, smoothstep(0.0015, 0.007, off)))
	return _calm


## True once per squeeze, also a moment after it, until the squeeze is used.
func wants_to_take() -> bool:
	return squeezing and not _squeeze_used and _squeeze_age <= SQUEEZE_EARLY


func use_squeeze() -> void:
	_squeeze_used = true


# --- Touching things ---

## Moves a free hand to where the real hand is. Returns true if it just planted on something.
func follow(to: Vector3) -> bool:
	var way := to - spot
	var hit := _ball.cast(spot, way)
	spot = _ball.position
	if hit and (_no_touch > 0.0 or busy):
		_ball.cast(spot, _ball.left_over.slide(_ball.normal))
		spot = _ball.position
		_behind = spot - to
		return false
	if not hit and _no_touch <= 0.0 and not busy and _ball.shoved.length() > 0.003:
		# Something moved into the hand.
		var push := _ball.shoved.normalized()
		hit = _ball.cast(spot, -push * 0.02)
		spot = _ball.position
	if not hit:
		_behind = spot - to
		return false
	# Only what is new this step pushes. A real hand that was already past the wall, after a turn or a
	# teleport, does not throw the player.
	var over := spot - to
	var old := _behind.limit_length(over.length())
	slack = over - (over - old).limit_length(_step + 0.02 + velocity.length() * 0.03)
	_plant(_ball.normal, _ball.collider, _ball.rid, _ball.point)
	return true


func _plant(n: Vector3, body: Node3D, rid: RID, at: Vector3) -> void:
	state = PLANTED
	contacts += 1
	normal = n
	pressing = true
	surface.hold(body, rid, Transform3D(Basis.IDENTITY, spot))
	_lay_on(body, rid, at)
	var speed := velocity.length()
	pulse(clampf(0.12 + speed * 0.14, 0.0, 0.8), 0.03)
	planted.emit(at, n, speed)


## Takes hold of a surface in reach. Returns true if there was one.
func try_grip() -> bool:
	if held != null or not squeezing or _squeeze_used:
		return false
	# A fresh squeeze reaches out. A squeeze held from before only holds what it touches.
	var far := _feel.grip_reach if _squeeze_age <= SQUEEZE_EARLY else 0.01
	(_near.shape as SphereShape3D).radius = RADIUS + far
	_near.transform.origin = spot
	var found := get_world_3d().direct_space_state.get_rest_info(_near)
	if found.is_empty():
		return false
	var body := instance_from_id(found.collider_id) as Node3D
	if body == null:
		return false
	if Surface.catch_up(body, found.rid):
		found = get_world_3d().direct_space_state.get_rest_info(_near)
		if found.is_empty() or found.collider_id != body.get_instance_id():
			return false
	var was_planted := state == PLANTED
	_squeeze_used = true
	state = GRIPPING
	contacts += 1
	normal = found.normal
	if not was_planted:
		slack = Vector3.ZERO
	surface.hold(body, found.rid, Transform3D(Basis.IDENTITY, spot))
	_lay_on(body, found.rid, found.point)
	pulse(clampf(0.3 + velocity.length() * 0.1, 0.0, 0.8), 0.04)
	gripped.emit(body)
	return true


## Lets go of a surface or grip at once. It stays off for a moment, and a grip needs a new squeeze.
## Anyone may call this: a bouncy mushroom, a plant that pops.
func release() -> void:
	if state != FREE:
		var was_gripping := state == GRIPPING
		come_off()
		_no_touch = AFTER_GRIP
		_squeeze_used = true
		_player.hand_came_off(was_gripping)


## Passes a hold on to another body, with the hand exactly where it is. Call it before the old body is freed.
func pass_grip(to: PhysicsBody3D) -> bool:
	if state == FREE or surface.is_gone():
		return false
	var at := surface.now()
	var seen := _touch.shown()
	Surface.catch_up(to, to.get_rid())
	surface.hold(to, to.get_rid(), at)
	_touch.hold(to, to.get_rid(), seen)
	return true


## The player's own way of letting go.
func come_off() -> void:
	var was := state
	state = FREE
	pressing = false
	_behind = slack
	slack = Vector3.ZERO
	strain = Vector3.ZERO
	if was == GRIPPING:
		_no_touch = AFTER_GRIP
		_start_settling()
		ungripped.emit()
	elif was == PLANTED:
		_start_settling()
		unplanted.emit()


## Puts a free hand somewhere new, coming out from the head so it cannot end up behind a wall.
func jump_to(from_head: Vector3, to: Vector3) -> void:
	spot = from_head
	_no_touch = maxf(_no_touch, 0.05)
	_ball.cast(from_head, to - from_head)
	spot = _ball.position


## True if nothing is between the head and a point.
func can_reach(from_head: Vector3, to: Vector3) -> bool:
	return not _ball.cast(from_head, to - from_head)


## Moves the hand along with what it holds.
func ride() -> void:
	if not surface.is_gone():
		spot = surface.now().origin


## Checks the surface is still there: plants get cut, shrink, grow and disappear.
func surface_gone() -> bool:
	if surface.is_gone():
		return true
	var room := 0.02 if state == PLANTED else maxf(_feel.grip_reach, 0.02) + 0.02
	if not _overlaps(RADIUS + room):
		return true
	# If the surface has grown over the hand, the hand is lifted out the way it came.
	if _overlaps(RADIUS - 0.012):
		var out := normal * 0.2
		if _ball.cast(spot + out, -out) and _ball.collider == surface.node:
			spot = _ball.position
			surface.hold(surface.node, surface.rid, Transform3D(Basis.IDENTITY, spot))
	return false


func _overlaps(radius: float) -> bool:
	(_near.shape as SphereShape3D).radius = radius
	_near.transform.origin = spot
	return not get_world_3d().direct_space_state.intersect_shape(_near, 1).is_empty()


func track_speed(before: Vector3, delta: float) -> void:
	velocity = velocity.lerp((spot - before) / delta, 1.0 - exp(-delta / 0.03))


# --- What you see ---

## Remembers where the visible hand rests and which way the fingers lie.
func _lay_on(body: Node3D, rid: RID, at: Vector3) -> void:
	var free := global_basis
	var into := absf(free.z.dot(normal))
	var ahead := (-free.z).slide(normal) + free.y.slide(normal) * smoothstep(0.6, 0.95, into)
	if ahead.length() < 0.01:
		ahead = free.x.cross(normal)
	ahead = ahead.normalized()
	var place := Transform3D(Basis(normal.cross(-ahead), normal, -ahead).orthonormalized(), at)
	_start_settling()
	_touch.hold(body, rid, place)
	_heading = 0.0


func _start_settling() -> void:
	_settle = 1.0


## Moves the visible hand. `real` is the real hand's place in the world.
func show_hand(rig: Transform3D, delta: float) -> void:
	var raw := (rig.basis * _raw_basis).orthonormalized()
	var target := Transform3D(raw, surface.shown().origin if is_touching() else spot)
	var laying := is_touching() and held == null
	if laying:
		target = _laid_place(raw)
	elif not is_touching():
		_feel_ahead(raw)
	# Settle softly into and out of a touch.
	if _settle >= 1.0:
		_settle_move = global_position - target.origin
		_settle_turn = (target.basis.inverse() * global_basis.orthonormalized()).get_rotation_quaternion()
	_settle = maxf(_settle - delta / SETTLE, 0.0)
	if _settle > 0.0:
		var k := _settle * _settle
		target.origin += _settle_move * k
		target.basis = target.basis * Basis(Quaternion.IDENTITY.slerp(_settle_turn, k))
	global_transform = target

	var follow_speed := 1.0 - exp(-FOLLOW_SPEED * delta)
	_fingers = lerpf(_fingers, HELD_CURL if held != null else grip, follow_speed)
	_thumb = lerpf(_thumb, 0.8 if held != null else trigger, follow_speed)
	_flat = move_toward(_flat, 1.0 if laying else 0.0, delta / SETTLE)
	_hold = move_toward(_hold, 1.0 if state == GRIPPING else 0.0, delta / SETTLE)
	_pose()


## Same as show_hand but only follows moving things and the latest rig, between physics steps.
func refresh(rig: Transform3D) -> void:
	if _settle > 0.0:
		return
	if is_touching() and held == null and not surface.is_gone():
		global_transform = _laid_place((rig.basis * _raw_basis).orthonormalized())
		_pose()


func _pose() -> void:
	var flat_basis := Basis.IDENTITY
	if _flat > 0.0:
		flat_basis = (global_basis.inverse() * _laid).orthonormalized()
	model.bend(_fingers, _thumb, _back * (1.0 - _fingers), _flat, flat_basis, _slope, _hold)


## The planted pose: fingers fixed to the surface, palm and forearm free to turn around the knuckles.
func _laid_place(raw: Basis) -> Transform3D:
	var place := _touch.shown()
	_laid = place.basis
	var up := _laid.y
	var ahead := -_laid.z
	var aside := _laid.x
	var forward := -raw.z
	# How steeply the arm comes down on the surface, and how far it turns sideways.
	var steep := clampf(asin(clampf(-forward.dot(up), -1.0, 1.0)), deg_to_rad(8.0), deg_to_rad(80.0))
	var along := forward.dot(ahead)
	if along > 0.15:
		_heading = clampf(atan2(forward.dot(aside), along), -0.8, 0.8)
	elif along < 0.0:
		steep = deg_to_rad(80.0)
	var flat_way := ahead * cos(_heading) + aside * sin(_heading)
	var y := up * cos(steep) + flat_way * sin(steep)
	var z := up * sin(steep) - flat_way * cos(steep)
	var basis_now := Basis(y.cross(z), y, z)
	_slope = maxf(steep + _hold * HandModel.CLAW_UP - HandModel.MOST_BACK, 0.0)
	var lift := model.knuckle_height(_slope, _hold)
	return Transform3D(basis_now, place.origin + up * lift - basis_now * model.knuckles)


## Open fingers bend back before they would poke into a wall.
func _feel_ahead(raw: Basis) -> void:
	var length := model.finger_length + 0.012
	var from := spot + raw * model.knuckles
	_ray.from = spot
	_ray.to = from - raw.z * length
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	_back = 0.0
	if not hit.is_empty():
		_back = acos(clampf(((hit.position as Vector3) - from).dot(-raw.z) / length, 0.1, 1.0))
