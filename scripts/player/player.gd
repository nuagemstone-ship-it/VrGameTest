class_name Player
extends CharacterBody3D
## The whole player: arm movement, climbing, hands and holsters. See docs/BLUEPRINT.md.
## Put scenes/player/player.tscn in a scene where the player should start, feet at the floor.
##
## How it moves, every physics step:
##  1. A touching hand is a fixed spot on a surface. The body goes where the real hands line up with
##     their spots. That place is worked out fresh every step, so nothing can creep or slide.
##  2. Speed is measured from how the body really moved over the last moment. That becomes the jump.
##  3. The head and chest are swept through the level, so they always stop at walls.
## The idea of pushing the body with planted hands comes from GorillaLocomotion by Another Axiom (MIT).
##
## Anyone may set `velocity` at any time in a physics step, also inside this node's own signals: a bounce,
## a kick, rising air. It takes over from the next step on. If `velocity.y` is set every step no gravity
## is added, so rising air can hold an exact speed. Planted hands come off if the change is a real push.
## A gripping hand keeps holding: call release() on it first.
##
## This node stays at the player's feet. The rig, hands and items are placed on their own.

signal launched(speed: float)
signal landed(speed: float)

const HEAD_RADIUS := 0.15
## The hard part of the body reaches this far below the eyes. Below it the body is a soft leg.
const CHEST_DEPTH := 0.36
const LEG_RADIUS := 0.12
## A grip is lost only when something drags the hand this far from the head.
const GRIP_LOST := 1.6
const STAND_UP_SPEED := 1.6
const GROUNDED_GAP := 0.01
const WALKABLE := 0.5
## Real heads do not move this much in one step. If the head does, the headset changed its zero point.
const JUMP_MOVE := 0.3
const JUMP_TURN := deg_to_rad(60.0)
const RECENTRE_MOVE := 0.04
const RECENTRE_TURN := deg_to_rad(10.0)

## Where items live, from the eyes: right, up, forward. Turned with the body, not the head.
const HOLSTERS := {
	&"chest": Vector3(0.0, -0.30, 0.13),
}
const HOLSTER_REACH := 0.17

var feel: Feel

var _speed := Vector3.ZERO
## What `velocity` was when this node last wrote it.
var _shown_speed := Vector3.ZERO
var _trail := MotionTrail.new()
var _ride_trail := MotionTrail.new()
## Speed of whatever carries the player right now.
var _ride_speed := Vector3.ZERO
var _chest: Sweep
var _leg: Sweep
var _head_at := Vector3.ZERO
var _last_head := Transform3D.IDENTITY
var _bumps: Array[Vector3] = []
var _recentring := 0.0
var _asleep := false
var _no_gravity := false
var _steps_since_set := 100
var _can_turn := true

var _grounded := false
var _floor := Surface.new()
var _floor_spot := Vector3.ZERO
var _floor_speed := Vector3.ZERO
var _tall := 0.0
var _ground_time := 0.0
var _air_time := 0.0

var _body_yaw := 0.0
var _items := {}
var _panel_latch := false

@onready var head: XRCamera3D = $Rig/Head
@onready var left_hand: PlayerHand = $LeftHand
@onready var right_hand: PlayerHand = $RightHand
@onready var hands: Array[PlayerHand] = [left_hand, right_hand]
@onready var _rig: XROrigin3D = $Rig
@onready var _panel: FeelPanel = $FeelPanel


func _ready() -> void:
	feel = Feel.load_saved()
	for hand in hands:
		hand.setup(self)
	_panel.setup(feel)
	var chest := CapsuleShape3D.new()
	chest.radius = HEAD_RADIUS
	chest.height = CHEST_DEPTH + HEAD_RADIUS
	_chest = Sweep.new(get_world_3d(), chest, HEAD_RADIUS, Vector3(0, (HEAD_RADIUS - CHEST_DEPTH) * 0.5, 0))
	var leg := SphereShape3D.new()
	leg.radius = LEG_RADIUS
	_leg = Sweep.new(get_world_3d(), leg, LEG_RADIUS)
	var xr: XRInterface = $XRStart.xr
	if xr != null and xr.is_initialized():
		xr.connect(&"pose_recentered", func() -> void: _recentring = 1.0)
		xr.connect(&"session_visible", func() -> void: _asleep = true)
		xr.connect(&"session_focussed", _wake)
	teleport(global_transform)
	for item in get_tree().get_nodes_in_group(&"holdable"):
		add_holdable(item)


func _wake() -> void:
	_asleep = false
	_recentring = 1.0


## True if any hand is planted or gripping.
func is_supported() -> bool:
	return left_hand.is_touching() or right_hand.is_touching()


## What the body stands on, or null in the air.
func ground() -> Node3D:
	return _floor.node if _grounded and not _floor.is_gone() else null


## Puts the player somewhere: feet at the origin, looking along -Z. Clears speed and lets go of everything.
func teleport(to: Transform3D) -> void:
	for hand in hands:
		hand.come_off()
	_speed = Vector3.ZERO
	_shown_speed = Vector3.ZERO
	velocity = Vector3.ZERO
	_trail.clear()
	_ride_trail.clear()
	_grounded = false
	_air_time = 0.0
	_tall = head.position.y
	_last_head = head.transform
	_head_at = to.origin + Vector3.UP * feel.body_height
	_rig.global_basis = Basis(Vector3.UP, _facing(to.basis) - _facing(head.basis))
	_body_yaw = _facing(to.basis)
	_place_rig()
	for hand in hands:
		hand.read(head.position, 0.0)
		hand.jump_to(_head_at, _hand_goal(hand))
		hand.show_hand(_rig.global_transform, 1.0)
	_place_items(0.0)


func _physics_process(delta: float) -> void:
	if not _asleep:
		step(delta)


func _process(_delta: float) -> void:
	for hand in hands:
		hand.refresh(_rig.global_transform)


## One physics step.
func step(delta: float) -> void:
	_take_outside_speed()
	_steps_since_set += 1
	_recentring = maxf(_recentring - delta, 0.0)
	_keep_place()
	for hand in hands:
		hand.read(head.position, delta)
	_turn(right_hand.stick.x)
	_toggle_panel()

	var spots: Array[Vector3] = [left_hand.spot, right_hand.spot]
	var was_touching := is_supported()
	var ride := _ride()
	_ride_speed = ride / delta
	_use_buttons()

	# Move by falling and by the hands that already hold on.
	_bumps.clear()
	var start := _head_at
	var walk := _rig.global_transform * head.position - _head_at
	var drift := _drift(delta, ride)
	for hand in hands:
		if _lifts_off(hand, walk + drift):
			_release(hand)
	var pull := _pull(walk + drift)
	_move(walk + drift + pull)
	var carried := drift + pull

	# Free hands go to where they really are, and may hit something on the way.
	for i in 3:
		var fresh := false
		for hand in hands:
			if hand.state == PlayerHand.FREE and hand.follow(_hand_goal(hand)):
				_trail.drop_into(hand.normal)
				_bumps.append(hand.normal)
				fresh = true
		if not fresh:
			break
		pull = _pull(Vector3.ZERO)
		carried += pull
		_move(pull)

	_stand(delta, start, walk)
	_place_rig()

	# Speed is what the body really did, without the player's own head movement.
	for bump in _bumps:
		carried -= bump * minf(carried.dot(bump), 0.0)
		_speed -= bump * minf(_speed.dot(bump), 0.0)
	_trail.add(carried - ride, delta)
	_ride_trail.add(ride, delta)
	var moved := (_head_at - start - walk) / delta
	_hand_speed()
	_let_go()
	if was_touching and not is_supported() and _speed.length() > feel.min_push:
		launched.emit(_speed.length())
	if not _take_outside_speed():
		velocity = moved if is_supported() else _speed
		_shown_speed = velocity

	global_position = _head_at - Vector3.UP * feel.body_height
	for i in 2:
		hands[i].track_speed(spots[i], delta)
		hands[i].show_hand(_rig.global_transform, delta)
	_place_items(delta)
	for hand in hands:
		if hand.held != null:
			hand.held._on_held(hand, delta)
	_panel.use(hands, _head_at, delta)


## If something else set `velocity` since the last time this node wrote it, that speed counts from now on.
func _take_outside_speed() -> bool:
	var change := velocity - _shown_speed
	if change == Vector3.ZERO or _gripping():
		return false
	if change.y != 0.0:
		_no_gravity = _steps_since_set <= 1
		_steps_since_set = 0
	if change.length() > 1.0:
		for hand in hands:
			hand.release()
	_speed = velocity
	_shown_speed = velocity
	_trail.fill(velocity)
	_ride_trail.clear()
	_ground_time = 0.0
	_grounded = _grounded and velocity.y <= 0.05
	return true


# --- Hands move the body ---


func _gripping() -> bool:
	return left_hand.state == PlayerHand.GRIPPING or right_hand.state == PlayerHand.GRIPPING


## Where a real hand is in the world, kept within arm's length of the head.
func _hand_goal(hand: PlayerHand) -> Vector3:
	return _head_at + _rig.global_basis * (hand.local - head.position)


## Moves spots along with whatever they are on. Returns how far that carried the player.
func _ride() -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for hand in hands:
		if hand.is_touching():
			var before := hand.spot
			hand.ride()
			if hand.surface_gone():
				_release(hand)
				continue
			sum += hand.spot - before
			count += 1
	if count > 0:
		return sum / count
	if _grounded and not _floor.is_gone():
		var at := _floor.now().origin
		var went := at - _floor_spot
		_floor_spot = at
		return went
	return Vector3.ZERO


## Free movement for this step: speed and gravity.
func _drift(delta: float, ride: Vector3) -> Vector3:
	if _gripping():
		return Vector3.ZERO
	if _grounded and _speed.y <= 0.05 and not is_supported():
		# Standing. The ground stops the body quickly, but a short brush hardly slows it.
		if _ground_time == 0.0:
			_speed -= _ride_speed
		_floor_speed = _ride_speed
		_ground_time += delta
		var flat := Vector3(_speed.x, 0.0, _speed.z)
		_speed = flat.move_toward(Vector3.ZERO, feel.ground_stop * minf(_ground_time / 0.15, 1.0) * delta)
		return _speed * delta + ride
	if _ground_time > 0.0:
		_speed += _floor_speed
		_ground_time = 0.0
	var fall := Vector3.ZERO if _no_gravity else Vector3.DOWN * feel.weight
	_no_gravity = false
	var move := _speed * delta + fall * (0.5 * delta * delta)
	_speed += fall * delta
	_speed.y = maxf(_speed.y, -feel.max_fall_speed)
	return move


## How far the body has to go so that touching hands stay on their spots.
## A gripping hand holds in every direction. A planted hand holds along the surface and pushes away from
## it, but does not pull towards it. When two hands disagree the body goes in between.
## `coming` is movement that is about to happen anyway.
func _pull(coming: Vector3) -> Vector3:
	var need: Array[Vector3] = []
	var touching: Array[PlayerHand] = []
	for hand in hands:
		if hand.is_touching():
			touching.append(hand)
			need.append(hand.spot - (_hand_goal(hand) + coming + hand.slack))
			hand.pressing = hand.state == PlayerHand.GRIPPING or need[-1].dot(hand.normal) > 0.0
	if touching.is_empty():
		return Vector3.ZERO
	if touching.size() == 1:
		var hand := touching[0]
		return need[0] if hand.pressing else need[0].slide(hand.normal)
	var move := Vector3.ZERO
	for i in 4:
		move = _between(touching, need)
		var settled := true
		for k in 2:
			var hand := touching[k]
			if hand.state == PlayerHand.GRIPPING:
				continue
			var off := (need[k] - move).dot(hand.normal)
			if (hand.pressing and off < -1e-6) or (not hand.pressing and off > 1e-6):
				hand.pressing = not hand.pressing
				settled = false
		if settled:
			break
	return move


## The place that suits two touching hands best.
func _between(touching: Array[PlayerHand], need: Array[Vector3]) -> Vector3:
	var a := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	var b := Vector3.ZERO
	for i in 2:
		if touching[i].pressing:
			a = _add(a, Basis.IDENTITY)
			b += need[i]
		else:
			var n := touching[i].normal
			a = _add(a, Basis(Vector3.RIGHT - n * n.x, Vector3.UP - n * n.y, Vector3.BACK - n * n.z))
			b += need[i].slide(n)
	if touching[0].pressing and touching[1].pressing:
		return b * 0.5
	# A tiny lean towards "stay here" keeps this solvable when nothing holds one direction.
	var solve := _add(a, Basis.from_scale(Vector3.ONE * 0.01)).inverse()
	var move := solve * b
	return move + solve * (b - a * move)


func _add(a: Basis, b: Basis) -> Basis:
	return Basis(a.x + b.x, a.y + b.y, a.z + b.z)


func _release(hand: PlayerHand) -> void:
	var was_gripping := hand.state == PlayerHand.GRIPPING
	hand.come_off()
	hand_came_off(was_gripping)


## A hand let go. The other hand and the body's speed carry on from here.
func hand_came_off(was_gripping: bool) -> void:
	# The other hand keeps the body exactly where it is, instead of snapping to its own ideal place.
	for other in hands:
		if other.is_touching():
			other.slack += other.strain
			other.strain = Vector3.ZERO
	if _gripping():
		return
	var ride := _ride_trail.average(feel.release_window)
	if was_gripping:
		_speed = (_trail.average(feel.release_window) * feel.fling).limit_length(feel.speed_cap) + ride
	elif not is_supported():
		# The jump: once, at the moment the last hand comes off.
		_speed = ((_speed - ride) * feel.jump).limit_length(maxf(feel.speed_cap, _speed.length())) + ride


## While hands touch, body speed is what the hands gave it. As soon as a hand pushes slower than the body
## already moves, the body flies on by itself, so a jump leaves at the best part of the stroke.
func _hand_speed() -> void:
	if _gripping():
		_speed = Vector3.ZERO
	elif is_supported():
		var push := _trail.average(feel.release_window)
		var fast := push.length()
		push = push.limit_length(feel.speed_cap) if fast > feel.min_push else Vector3.ZERO
		push += _ride_trail.average(feel.release_window)
		if left_hand.pressing or right_hand.pressing:
			_speed = push
		else:
			var n := left_hand.normal if left_hand.is_touching() else right_hand.normal
			_speed = push.slide(n) + n * _speed.dot(n)


## True if a planted hand leaves its surface. Asked before the body moves, so a leaving hand never drags it.
## `coming` is movement that is about to happen anyway.
func _lifts_off(hand: PlayerHand, coming: Vector3) -> bool:
	if hand.state != PlayerHand.PLANTED:
		return false
	var gap := (_hand_goal(hand) + coming + hand.slack - hand.spot).dot(hand.normal)
	# Flying off counts at once. Otherwise a little room keeps a resting hand from flickering.
	return gap > (0.0002 if (_speed - _ride_speed).dot(hand.normal) > feel.min_push else feel.let_go)


## Lets go of planted hands whose real hand has left the surface or is much too far away.
func _let_go() -> void:
	for hand in hands:
		if not hand.is_touching():
			continue
		var goal := _hand_goal(hand)
		hand.strain = hand.spot - goal - hand.slack
		if hand.state == PlayerHand.GRIPPING:
			if hand.spot.distance_to(_head_at) > GRIP_LOST * maxf(feel.reach, 1.0):
				_release(hand)
				hand.use_squeeze()
			continue
		hand.strain -= hand.normal * minf(hand.strain.dot(hand.normal), 0.0)
		if _lifts_off(hand, Vector3.ZERO):
			_release(hand)
		elif goal.distance_to(hand.spot) > feel.unstick and hand.can_reach(_head_at, goal):
			_release(hand)
			hand.jump_to(_head_at, goal)


## Squeezing takes items, holds surfaces and lets go of them.
func _use_buttons() -> void:
	for hand in hands:
		if hand.held != null:
			if not hand.squeezing:
				hand.held.stow()
		elif hand.state == PlayerHand.GRIPPING:
			if not hand.squeezing:
				_release(hand)
		elif hand.squeezing and not hand.busy:
			if hand.state == PlayerHand.PLANTED or not _take_item(hand):
				hand.try_grip()


# --- Head, chest and leg ---

## Moves the body, sliding along walls. What walls stop is taken out of the hands' pull,
## so the body never jumps when it comes free.
func _move(motion: Vector3) -> void:
	var from := _head_at
	var left := motion
	var last := Vector3.ZERO
	for i in 4:
		var hit := _chest.cast(_head_at, left)
		_head_at = _chest.position
		if not hit:
			break
		var n := _chest.normal
		_bumps.append(n)
		left = _chest.left_over.slide(n)
		if last != Vector3.ZERO and left.dot(last) < 0.0:
			var crease := last.cross(n)
			left = left.project(crease.normalized()) if crease.length_squared() > 1e-6 else Vector3.ZERO
		last = n
	_accept(motion - (_head_at - from))


## Tells touching hands that part of the body's move did not happen.
func _accept(stopped: Vector3) -> void:
	if stopped.length_squared() < 1e-10:
		return
	for hand in hands:
		if hand.state == PlayerHand.GRIPPING:
			hand.slack += stopped
		elif hand.state == PlayerHand.PLANTED:
			var now := (hand.spot - _hand_goal(hand) - hand.slack).dot(hand.normal)
			var before := now - stopped.dot(hand.normal)
			hand.slack += stopped.slide(hand.normal) + hand.normal * (maxf(now, 0.0) - maxf(before, 0.0))


## Holds the body at standing height above the ground. Ducking for real still brings the head down,
## and climbing onto a ledge lifts the body up softly.
func _stand(delta: float, start: Vector3, walk: Vector3) -> void:
	var height := head.position.y
	_tall = maxf(_tall, height)
	_tall -= minf(_tall - height, 0.15 * walk.length())
	var leg := clampf(feel.body_height - (_tall - height), CHEST_DEPTH, feel.body_height)
	var was_grounded := _grounded
	_grounded = false
	if not _leg.cast(_head_at, Vector3.DOWN * (leg + GROUNDED_GAP - LEG_RADIUS)):
		_air_time = 0.0 if is_supported() else _air_time + delta
		return
	# Exact gap from the touched point, because the sweep itself is only good to a millimetre or two.
	var to_floor := _head_at - _leg.point
	var side := Vector2(to_floor.x, to_floor.z).length_squared()
	var gap := to_floor.y - sqrt(maxf(LEG_RADIUS * LEG_RADIUS - side, 0.0)) + LEG_RADIUS
	var sink := leg - gap
	var walkable := _leg.normal.y >= WALKABLE
	if sink > 0.0002:
		var fell := minf(maxf(start.y + walk.y - _head_at.y, 0.0), sink)
		var lift := fell if is_supported() else minf(sink, fell + STAND_UP_SPEED * delta)
		_move(Vector3.UP * lift)
		_accept(Vector3.DOWN * fell)
		if fell > 0.0:
			_bumps.append(Vector3.UP if walkable else _leg.normal)
	if walkable and _speed.y <= 0.05:
		if sink < -0.0002 and not is_supported():
			_move(Vector3.UP * maxf(sink, -0.3 * delta))
		if not was_grounded and _air_time > 0.1:
			landed.emit(-_speed.y)
		_speed.y = maxf(_speed.y, 0.0)
		_air_time = 0.0
		_grounded = true
		_floor_spot = _leg.point
		_floor.hold(_leg.collider, _leg.rid, Transform3D(Basis.IDENTITY, _floor_spot))


func _place_rig() -> void:
	_rig.global_position = _head_at - _rig.global_basis * head.position


# --- Turning and recentring ---

## Yaw of a head or body, also when looking straight up or down.
func _facing(b: Basis) -> float:
	var ahead := -b.z
	var flat := Vector3(ahead.x, 0.0, ahead.z) * (1.0 - absf(ahead.y)) + Vector3(b.y.x, 0.0, b.y.z) * -ahead.y * absf(ahead.y)
	return atan2(-flat.x, -flat.z)


## Recentring or a tracking jump must not move the player: the rig moves instead and the head stays put.
func _keep_place() -> void:
	var now := head.transform
	var move := now.origin.distance_to(_last_head.origin)
	var turn := absf(angle_difference(_facing(_last_head.basis), _facing(now.basis)))
	var asked := _recentring > 0.0
	if move > (RECENTRE_MOVE if asked else JUMP_MOVE) or turn > (RECENTRE_TURN if asked else JUMP_TURN):
		var before := _rig.global_transform
		_rig.global_basis = _rig.global_basis * Basis(Vector3.UP, _facing(_last_head.basis) - _facing(now.basis))
		_tall += now.origin.y - _last_head.origin.y
		_place_rig()
		for hand in hands:
			hand.room_moved(_rig.global_transform.affine_inverse() * before)
	_last_head = now


func _turn(stick: float) -> void:
	if absf(stick) < 0.4:
		_can_turn = true
	if absf(stick) < 0.7 or not _can_turn or feel.snap_turn < 1.0:
		return
	_can_turn = false
	var turn := Basis(Vector3.UP, -signf(stick) * deg_to_rad(feel.snap_turn))
	_body_yaw -= signf(stick) * deg_to_rad(feel.snap_turn)
	# Holding on: swing around the hands, so they stay where you feel them. Otherwise turn on the spot.
	var middle := Vector3.ZERO
	var count := 0
	for hand in hands:
		if hand.is_touching():
			middle += hand.spot
			count += 1
	_rig.global_basis = turn * _rig.global_basis
	if count > 0:
		var arm := _head_at - middle / count
		_bumps.clear()
		_move(turn * arm - arm)
	_place_rig()
	for hand in hands:
		if hand.is_touching():
			hand.slack = hand.spot - _hand_goal(hand)
		else:
			hand.jump_to(_head_at, _hand_goal(hand))


# --- Items and the feel panel ---

## Items call this by themselves.
func add_holdable(item: Holdable) -> void:
	if HOLSTERS.has(item.holster):
		_items[item.holster] = item
	else:
		push_warning("%s wants a holster that does not exist: %s" % [item.name, item.holster])


func remove_holdable(item: Holdable) -> void:
	if _items.get(item.holster) == item:
		_items.erase(item.holster)


## Where a holster is in the world.
func holster_place(holster: StringName) -> Transform3D:
	var turn := Basis(Vector3.UP, _body_yaw)
	var place: Vector3 = HOLSTERS[holster]
	return Transform3D(turn, _head_at + turn * Vector3(place.x, place.y, -place.z))


func _take_item(hand: PlayerHand) -> bool:
	if not hand.wants_to_take():
		return false
	for holster: StringName in _items:
		var item: Holdable = _items[holster]
		if item.hand == null and hand.spot.distance_to(holster_place(holster).origin) < HOLSTER_REACH:
			hand.use_squeeze()
			item.take(hand)
			hand.pulse(0.5, 0.04)
			return true
	return false


func _place_items(delta: float) -> void:
	# The body turns after the head, and not at all for small looks around.
	var off := angle_difference(_body_yaw, _facing(_rig.global_basis * head.basis))
	var extra := signf(off) * maxf(absf(off) - deg_to_rad(20.0), 0.0)
	_body_yaw = wrapf(_body_yaw + extra * (1.0 - exp(-8.0 * delta)), -PI, PI)
	for holster: StringName in _items:
		(_items[holster] as Holdable).follow(holster_place(holster), delta)


## Click both thumbsticks together to show or hide the feel panel.
func _toggle_panel() -> void:
	var both := left_hand.stick_click and right_hand.stick_click
	if both and not _panel_latch:
		_panel.toggle(Transform3D(Basis(Vector3.UP, _facing(_rig.global_basis * head.basis)), _head_at))
	_panel_latch = both
