class_name FloatingMelon
extends PieceMover
## A melon that lost its stalk. It rises, hovers while somebody holds it, and once they let go it goes on
## a little and bursts.

const RISE_SPEED := 2.2
const SINK_SPEED := 1.0
const CLIMB := 12.0
const LAST_CLIMB := 3.0
## It drifts in to this distance from the middle, over the first metres.
const DRIFT_TO := 3.0
const DRIFT_OVER := 3.0
## Nobody came: it waits this long.
const PATIENCE := 8.0

var speed := 0.0

var _start := Vector3.ZERO
var _goal := Vector3.ZERO
var _place := Vector3.ZERO
var _whole := 1.0
var _waited := 0.0
var _was_held := false
var _leaving := false
var _bob := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func float_off(melon: LoosePiece, drifts: bool) -> void:
	start(melon)
	_whole = melon.data.volume
	_start = melon.global_position
	_place = _start
	_goal = _start
	var out := Vector2(_start.x, _start.z)
	if drifts and out.length() > DRIFT_TO:
		out = out.normalized() * DRIFT_TO
		_goal = Vector3(out.x, _start.y, out.y)
	_ray.collision_mask = 1
	Sounds.play(melon, &"grow", _start, 0.8)


func is_held() -> bool:
	var player := PlantAbility.find_player(self)
	return player != null and (player.ground() == piece or not PlantAbility.hands_on(player, piece).is_empty())


func _physics_process(delta: float) -> void:
	if piece == null:
		return
	var held := is_held()
	_was_held = _was_held or held
	var top := _start.y + CLIMB + (LAST_CLIMB if _leaving else 0.0)
	var left := piece.data.volume / _whole
	var want := RISE_SPEED if left > 0.55 else (0.0 if left > 0.4 else -SINK_SPEED)
	var blocked := _is_blocked(signf(want))
	if want > 0.0 and (_place.y >= top - 0.02 or blocked):
		want = 0.0
		if _leaving:
			_burst()
			return
		_waited = 0.0 if held else _waited + delta
		_leaving = not held and (_was_held or _waited > PATIENCE)
	elif want < 0.0 and blocked or want <= 0.0 and _was_held and not held:
		_burst()
		return
	# Braked in time for the top.
	if want > 0.0:
		want = minf(want, sqrt(2.0 * 2.0 * (top - _place.y)) + 0.05)
	speed = move_toward(speed, want, 3.0 * delta)
	_place.y += speed * delta
	var along := smoothstep(0.0, 1.0, (_place.y - _start.y) / DRIFT_OVER)
	_place.x = lerpf(_start.x, _goal.x, along)
	_place.z = lerpf(_start.z, _goal.z, along)
	_bob += delta
	piece.global_position = _place + Vector3.UP * 0.04 * sin(_bob * 1.7) * smoothstep(0.6, 0.0, absf(speed))


func _is_blocked(way: float) -> bool:
	if way == 0.0:
		return false
	_ray.exclude = [piece.get_rid()]
	_ray.from = piece.global_transform * piece.shift
	_ray.to = _ray.from + Vector3.UP * way * (piece.length * 0.5 + 0.1)
	return not piece.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


## The part somebody holds goes on, else the biggest.
func keep(parts: Array[PieceManager.Part]) -> PieceManager.Part:
	var hands := PlantAbility.hands_on(PlantAbility.find_player(self), piece)
	var best: PieceManager.Part = null
	var score := -INF
	for part in parts:
		var now := part.data.volume
		if not hands.is_empty():
			now = -INF
			for p in part.hull:
				now = maxf(now, -(piece.global_transform * (p + part.offset + piece.shift)).distance_to(hands[0].spot))
		if now > score:
			score = now
			best = part
	return best


## A soft pop, and what is left comes to the hand like any other piece.
func _burst() -> void:
	var old := piece
	var middle := old.global_transform * old.shift
	stop()
	PieceManager.of(old).cloud(middle, old.kind.inside_color, 0.7)
	Sounds.play(old, &"puff", middle, 1.3, -3.0)
	old.set_state(LoosePiece.State.FREE)
	var harvest: Harvest = old.get_tree().get_first_node_in_group(Harvest.GROUP)
	if harvest == null or not harvest.take(old, true):
		PieceManager.of(old).shrink_away(old)
