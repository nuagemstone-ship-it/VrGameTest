class_name Crown
extends Node3D
## The top of the giant root: a bud that opens into a wide mushroom and carries the player up through
## the whole cave, GAME_PLAN 8.4. Goes as a child on the Mover that World makes.

signal arrived

enum State { BUD, OPEN, RIDING, UP }

## Where it stops, so somebody standing on it is 12 m over the farm.
const TOP := 10.6
const SPEED := 4.4
const EASE := 1.2
## Held or stood on for this long, it leaves even after the wave has gone.
const HOLD_SECONDS := 1.2
const MIDDLE := Vector3(0, 1.1, 0)
## Half the width of the bud, and its size compared to the open cap.
const BUD_RADIUS := 1.25
const BUD_SIZE := Vector3(0.6, 1.68, 0.6)
## While it opens it is not solid, and the air carries everybody this near to a place just above it.
const NEAR := 2.6
const LIFT := 3.2
const LIFT_IN := 2.0
const LIFT_PUSH := 40.0
const OVER := 0.12

var state := State.BUD
var heart := Heart.new()

var _mover: Mover
var _bottom := Vector3.ZERO
var _bud: MeshInstance3D
var _open: MeshInstance3D
var _open_place: Transform3D
var _solid: CollisionShape3D
var _bud_shape: Shape3D
var _paint: ShaderMaterial
var _sleeping: Material
var _held := 0.0
var _opening := 1.0
var _lifted: Player
## Height of the open cap.
var _tall := 0.0


func _ready() -> void:
	_mover = get_parent()
	_bottom = _mover.position
	_bud = _mover.get_node(^"Bud")
	_open = _mover.get_node(^"Open")
	_open_place = _open.transform
	_tall = (_open_place * _open.mesh.get_aabb()).end.y
	_solid = _mover.get_child(0)
	_bud_shape = _solid.shape
	_sleeping = _bud.material_override
	_paint = _sleeping.duplicate()
	_paint.set_shader_parameter(&"sleeps", -1)
	heart.radius = BUD_RADIUS
	heart.position = MIDDLE
	add_child(heart)
	process_physics_priority = -25
	set_physics_process(false)


## As it is at the start, or loosened by the third knot, or up in the sky. At once, for loading a save.
func restore(loose: bool, up: bool) -> void:
	state = State.UP if up else State.BUD
	_held = 0.0
	_lifted = null
	_opening = 1.0
	set_physics_process(false)
	_mover.travel(func(_t: float) -> Transform3D: return Transform3D(Basis.IDENTITY, _at_height(1.0 if up else 0.0)), 0.0)
	_solid.shape = _mover.get_meta(&"open_shape") if up else _bud_shape
	_solid.disabled = false
	_bud.visible = not up
	_open.visible = up
	_open.transform = _open_place
	loosen(loose or up)


## Shows its own colours in the dark, and glows.
func loosen(on := true) -> void:
	_paint.set_shader_parameter(&"glow", 0.35)
	for part: MeshInstance3D in [_bud, _open]:
		part.material_override = _paint if on else _sleeping


## Turns the bud into the cap under whoever is on it.
func open(seconds: float) -> void:
	if state != State.BUD:
		return
	state = State.OPEN
	_bud.visible = false
	_open.visible = true
	_opening = 0.0
	_grow(0.0)
	set_physics_process(true)
	Sounds.play(self, &"grow", global_position + MIDDLE, 0.45, 4.0, false)
	_start_lifting()
	_solid.disabled = true
	_solid.shape = _mover.get_meta(&"open_shape")
	create_tween().tween_property(self, ^"_opening", 1.0, seconds)


func _start_lifting() -> void:
	var player := PlantAbility.find_player(self)
	if player == null:
		return
	var from := player.global_position - global_position
	if is_ridden() or Vector2(from.x, from.z).length() < NEAR and absf(from.y) < 3.0:
		_lifted = player
		for hand in player.hands:
			hand.release()
			hand.pulse(0.5, 0.1)


func _lift_step(delta: float) -> void:
	if not is_instance_valid(_lifted):
		return
	var from := _lifted.global_position - global_position
	var over := _tall * _open.scale.y / _open_place.basis.get_scale().y + OVER - from.y
	var wanted := Vector3(from.x, 0.0, from.z) * -4.0
	wanted = wanted.limit_length(LIFT_IN) + Vector3.UP * clampf(over * 8.0, -LIFT, LIFT)
	_lifted.velocity = _lifted.velocity.move_toward(wanted, LIFT_PUSH * delta)


func _grow(t: float) -> void:
	var size := BUD_SIZE.lerp(Vector3.ONE, smoothstep(0.0, 1.0, t))
	var scaled := Transform3D(Basis.from_scale(size), Vector3.ZERO)
	_open.transform = scaled * _open_place


## Somebody holds it or stands on it. Without a player it is always ridden, so the game can run by itself.
func is_ridden() -> bool:
	var player := PlantAbility.find_player(self)
	return player == null or player.ground() == _mover or not PlantAbility.hands_on(player, _mover).is_empty()


func _physics_process(delta: float) -> void:
	if state != State.OPEN:
		return
	_lift_step(delta)
	if _solid.disabled:
		_grow(_opening)
		if _opening < 1.0:
			return
		_solid.disabled = false
		_lifted = null
	# Only after the wave: during it the story says when to leave.
	_held = _held + delta if is_ridden() and heart.state == Heart.State.AWAKE else 0.0
	if _held >= HOLD_SECONDS:
		lift()


## Leaves now if somebody is on it, else it waits here until it is held.
func leave() -> void:
	if state == State.OPEN and is_ridden():
		lift()


func lift() -> void:
	state = State.RIDING
	set_physics_process(false)
	var seconds := (TOP - _bottom.y) / SPEED + EASE
	_mover.arrived.connect(_on_arrived, CONNECT_ONE_SHOT)
	_mover.travel(func(t: float) -> Transform3D: return Transform3D(Basis.IDENTITY, _at_height(_way(t * seconds, seconds))), seconds)


## Part of the way after some time: softly off, steady, and softly to a stop.
func _way(time: float, seconds: float) -> float:
	var far := TOP - _bottom.y
	if time < EASE:
		return SPEED * time * time / (2.0 * EASE) / far
	if time > seconds - EASE:
		return 1.0 - SPEED * (seconds - time) * (seconds - time) / (2.0 * EASE) / far
	return SPEED * (time - EASE * 0.5) / far


func _at_height(part: float) -> Vector3:
	return Vector3(_bottom.x, lerpf(_bottom.y, TOP, part), _bottom.z)


func _on_arrived() -> void:
	state = State.UP
	arrived.emit()
