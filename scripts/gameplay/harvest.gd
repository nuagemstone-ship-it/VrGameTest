class_name Harvest
extends Node3D
## Collects cut pieces by itself. Pieces left alone for a moment fly into the free hand one
## after another, and what is carried circles that wrist as glowing seeds. Hold the hand over
## something in the group `pour_target` and the seeds stream out.
##
## A pour target has accepts(kind) -> int, how many more it wants, and pour(kind). It may also
## have is_over(point) -> bool and pour_point(kind) -> Vector3 to say where it is.

signal collected(kind: PlantKind, total: int)
signal poured(kind: PlantKind, target: Node3D)
## Now carrying enough of a kind for every open spot that wants it.
signal ring_closed(kind: PlantKind)

const GROUP := &"harvest"
const TARGET_GROUP := &"pour_target"
const SHOWN_PER_KIND := 12
const SHOWN := 36
## Seeds lean towards a bed that wants them from this far.
const LEAN_REACH := 1.5

## Seconds a piece must be left uncut before it is collected.
@export var wait := 1.0
## Pieces further from the player's head than this stay where they are. Wide enough for a whole
## area, because every piece you cut comes to you.
@export var reach := 60.0
## Seconds a piece is in the air.
@export var flight_time := 0.35
## Seconds between two pieces. A big pile goes faster.
@export var gap := 0.06
@export var pour_gap := 0.1
## Middle of the ring of seeds, in the hand's space. The hand points along -Z.
@export var wrist := Vector3(0.0, 0.0, 0.07)

## Seeds carried, by plant kind id.
var counts: Dictionary[StringName, int] = {}

var _kinds: Dictionary[StringName, PlantKind] = {}
var _flights: Array[Flight] = []
var _seeds: Array[SeedFlight] = []
var _next_launch := 0.0
var _next_pour := 0.0
var _streak := 0
var _streak_left := 0.0
var _pulse_size := 0.0
var _time := 0.0
## The hand the seeds circle now.
var _home: Node3D
var _ring := Vector3.ZERO
var _show := MultiMeshInstance3D.new()
## Kinds with enough for every open spot. Their seeds form an even ring.
var _ringed: Dictionary[StringName, bool] = {}
var _lean := Vector3.ZERO
var _pour_streak := 0


## A piece on its way to the hand.
class Flight:
	var piece: LoosePiece
	var hand: Node3D
	var from: Vector3
	var lift: Vector3
	var spin: Vector3
	var time := 0.0


## A seed on its way to a pour target.
class SeedFlight:
	var kind: PlantKind
	var target: Node3D
	var from: Vector3
	var time := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	var ball := SphereMesh.new()
	ball.radius = 0.008
	ball.height = 0.02
	ball.radial_segments = 8
	ball.rings = 4
	var shine := ShaderMaterial.new()
	shine.shader = preload("res://shaders/seed.gdshader")
	ball.material = shine
	_show.multimesh = MultiMesh.new()
	_show.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_show.multimesh.use_colors = true
	_show.multimesh.mesh = ball
	_show.multimesh.instance_count = SHOWN + 16
	_show.multimesh.visible_instance_count = 0
	_show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Always near the player, so there is no point in working out its size.
	_show.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	add_child(_show)


func total() -> int:
	var sum := 0
	for id in counts:
		sum += counts[id]
	return sum


## Restores what was carried from a save: seeds by plant name.
func set_counts(saved: Dictionary) -> void:
	counts.clear()
	for name: String in saved:
		var id := StringName(name)
		if PlantKinds.TABLE.has(id) and int(saved[name]) > 0:
			counts[id] = int(saved[name])
			_kinds[id] = PlantKinds.named(id)
	check_rings()


## Sends a piece to the hand now, however far away it is.
func take(piece: LoosePiece, even_big := false) -> bool:
	var hand := _free_hand(piece.global_position)
	if hand == null or not piece.is_idle() or (piece.is_big() and not even_big):
		return false
	piece.set_state(LoosePiece.State.TAKEN)
	var flight := Flight.new()
	flight.piece = piece
	flight.hand = hand
	flight.from = piece.global_position
	var way := hand.global_position - flight.from
	var side := way.cross(Vector3.UP).normalized() * (0.16 if _streak % 2 == 0 else -0.16)
	flight.lift = flight.from + way * 0.25 + Vector3.UP * (0.3 + minf(way.length(), 6.0) * 0.1) + side * minf(way.length(), 4.0)
	flight.spin = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 16.0
	_flights.append(flight)
	return true


func _process(delta: float) -> void:
	_time += delta
	_streak_left -= delta
	if _streak_left <= 0.0:
		_streak = 0
	_pulse_size = move_toward(_pulse_size, 0.0, delta * 6.0)
	var player := _player()
	if player != null:
		_collect(player, delta)
		_pour(delta)
	_move_pieces(delta)
	_move_seeds(delta)
	_draw_seeds(delta)


func _player() -> Node:
	return get_tree().get_first_node_in_group(&"player")


## Hands that are not holding anything, nearest first.
func _free_hands(near: Vector3) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var player := _player()
	if player == null:
		return out
	for side: StringName in [&"left_hand", &"right_hand"]:
		var hand := player.get(side) as Node3D
		if hand != null and hand.get(&"held") == null:
			out.append(hand)
	if out.size() == 2 and out[1].global_position.distance_to(near) < out[0].global_position.distance_to(near):
		out.reverse()
	return out


func _free_hand(near: Vector3) -> Node3D:
	var hands := _free_hands(near)
	return null if hands.is_empty() else hands[0]


func _collect(player: Node, delta: float) -> void:
	_next_launch -= delta
	if _next_launch > 0.0:
		return
	var head := player.get(&"head") as Node3D
	var center := head.global_position if head != null else (player as Node3D).global_position
	var pieces := PieceManager.of(self)
	var next: LoosePiece = null
	var ready_count := 0
	# Oldest first.
	for piece in pieces.pieces:
		if piece.is_idle() and not piece.is_big() and pieces.clock - piece.cut_at >= wait and piece.global_position.distance_to(center) <= reach:
			ready_count += 1
			if next == null:
				next = piece
	if next != null and take(next):
		_next_launch = clampf(1.6 / ready_count, 0.02, gap)


func _move_pieces(delta: float) -> void:
	for flight: Flight in _flights.duplicate():
		flight.time += delta / flight_time
		var piece := flight.piece
		if flight.time >= 1.0:
			_flights.erase(flight)
			_arrive(flight)
			continue
		# Floats up first, then rushes in.
		var t := flight.time
		var s := t * t * (2.2 - 1.2 * t)
		var goal := flight.hand.global_position
		piece.global_position = flight.from.lerp(flight.lift, s).lerp(flight.lift.lerp(goal, s), s)
		piece.rotation += flight.spin * delta * (0.3 + t)
		# Big ones shrink sooner, so nothing huge flies past the eyes.
		piece.show_size(lerpf(1.0, 0.12, smoothstep(0.0, 0.5, s) if piece.is_big() else smoothstep(0.25, 1.0, s)))


func _arrive(flight: Flight) -> void:
	var kind := flight.piece.kind
	var crop := flight.piece.crop
	# The first pieces of a plant to arrive carry its seeds. The rest come along for fun.
	var is_seed := flight.piece.has_seed()
	PieceManager.of(self).recycle(flight.piece)
	_home = flight.hand
	# Pops climb the scale while the stream keeps coming.
	Sounds.play(self, &"pop", _home.global_position, 0.75 * Sounds.note(mini(_streak, 14)), -4.0 if is_seed else -10.0, false)
	_streak += 1
	_streak_left = 0.7
	_pulse_size = 1.0
	_tick(_home, 0.4 if is_seed else 0.2, 0.015)
	if is_seed:
		crop.seeds_left -= 1
		_add(kind)
		collected.emit(kind, counts[kind.id])
		check_rings()


func _add(kind: PlantKind) -> void:
	_kinds[kind.id] = kind
	counts[kind.id] = counts.get(kind.id, 0) + 1


func _tick(hand: Node3D, strength: float, seconds: float) -> void:
	if hand.has_method(&"pulse"):
		hand.call(&"pulse", strength, seconds)


## Seeds all open spots together still want of a kind.
func wanted(kind: PlantKind) -> int:
	var sum := 0
	for target in get_tree().get_nodes_in_group(TARGET_GROUP):
		sum += int(target.call(&"accepts", kind))
	return sum


## Closes the ring of every kind there is now enough of, with two notes and a tick.
## Call it when beds appear or change by themselves.
func check_rings() -> void:
	for id in _kinds:
		var want := wanted(_kinds[id])
		var enough: bool = want > 0 and counts.get(id, 0) >= want
		if enough and not _ringed.get(id, false) and _home != null:
			Sounds.play(self, &"pop", _home.global_position, 0.75 * Sounds.note(5), -2.0, false)
			Sounds.play(self, &"pop", _home.global_position, 0.75 * Sounds.note(8), -2.0, false)
			_tick(_home, 0.7, 0.04)
			_pulse_size = 2.0
			ring_closed.emit(_kinds[id])
		_ringed[id] = enough


func _pour(delta: float) -> void:
	_next_pour -= delta
	if _next_pour > 0.0:
		return
	_next_pour = pour_gap
	_lean = Vector3.ZERO
	if counts.is_empty():
		return
	for hand in _free_hands(Vector3.ZERO):
		for target: Node3D in get_tree().get_nodes_in_group(TARGET_GROUP):
			var way := target.global_position - hand.global_position
			if way.length() > 4.0:
				continue
			var kind := _kind_for(target)
			if kind == null:
				continue
			var goal := _pour_point(target, kind) - hand.global_position
			if hand == _home and goal.length() < LEAN_REACH:
				_lean = goal.normalized() * (1.0 - goal.length() / LEAN_REACH)
			if not _is_over(target, hand.global_position):
				continue
			_home = hand
			counts[kind.id] -= 1
			if counts[kind.id] == 0:
				counts.erase(kind.id)
			var flying := SeedFlight.new()
			flying.kind = kind
			flying.target = target
			flying.from = hand.global_transform * wrist
			_seeds.append(flying)
			_tick(hand, 0.22, 0.012)
			return
	_pour_streak = 0


func _pour_point(target: Node3D, kind: PlantKind) -> Vector3:
	return target.call(&"pour_point", kind) if target.has_method(&"pour_point") else target.global_position


func _is_over(target: Node3D, point: Vector3) -> bool:
	if target.has_method(&"is_over"):
		return target.call(&"is_over", point)
	var away := point - target.global_position
	return away.y > -0.1 and away.y < 1.0 and Vector2(away.x, away.z).length() < 0.6


## The kind the player has most of, among those the target still wants.
func _kind_for(target: Node3D) -> PlantKind:
	var best: PlantKind = null
	for id in counts:
		var kind := _kinds[id]
		if best != null and counts[id] <= counts[best.id]:
			continue
		var coming := 0
		for flying in _seeds:
			if flying.target == target and flying.kind.id == id:
				coming += 1
		if int(target.call(&"accepts", kind)) > coming:
			best = kind
	return best


func _move_seeds(delta: float) -> void:
	for flying: SeedFlight in _seeds.duplicate():
		flying.time += delta / 0.38
		if flying.time < 1.0:
			continue
		_seeds.erase(flying)
		if not is_instance_valid(flying.target) or int(flying.target.call(&"accepts", flying.kind)) <= 0:
			# The target changed its mind: the seed goes back.
			_add(flying.kind)
			continue
		# The same notes as collecting, running down.
		Sounds.play(self, &"pop", _pour_point(flying.target, flying.kind), 0.75 * Sounds.note(maxi(9 - _pour_streak, -5)), -6.0, false)
		_pour_streak += 1
		flying.target.call(&"pour", flying.kind)
		poured.emit(flying.kind, flying.target)


func _draw_seeds(delta: float) -> void:
	var hands := _free_hands(_ring)
	if not hands.is_empty() and not hands.has(_home):
		_home = hands[0]
	var many := _show.multimesh
	if _home == null or not is_instance_valid(_home):
		many.visible_instance_count = 0
		return
	var center := _home.global_transform * wrist
	# A touch behind the hand, so the ring trails a little when it moves.
	_ring = center if _ring.distance_to(center) > 0.4 else _ring.lerp(center, 1.0 - exp(-28.0 * delta))
	var turn := _home.global_basis.orthonormalized()
	var lean := turn.inverse() * _lean * 0.05
	var count := 0
	var lane := 0
	for id in counts:
		var shown := mini(counts[id], SHOWN_PER_KIND)
		# More than can be shown makes them brighter.
		var color := _kinds[id].seed_color.lerp(Color.WHITE, clampf((counts[id] - shown) / 40.0, 0.0, 0.5)).srgb_to_linear()
		var even: bool = _ringed.get(id, false)
		var way := -1.0 if lane % 2 == 1 else 1.0
		for i in shown:
			if count >= SHOWN:
				break
			var angle := (TAU * i / shown if even else i * 2.39996) + _time * way * (1.2 if even else 1.7 - i % 3 * 0.35)
			var radius := (0.058 if even else 0.056 + i % 3 * 0.009) + _pulse_size * 0.012
			var drift := 0.0 if even else sin(angle * 2.0 + i) * 0.014
			var at := Vector3(cos(angle) * radius, sin(angle) * radius, drift + lane * 0.022)
			var size := (0.95 if even else 0.75 + 0.2 * sin(_time * 3.0 + i)) + _pulse_size * 0.25
			many.set_instance_transform(count, Transform3D(Basis.from_scale(Vector3.ONE * size), _ring + turn * (at + lean * (1.0 + 0.4 * sin(angle)))))
			many.set_instance_color(count, color)
			count += 1
		lane += 1
	for flying in _seeds:
		if count >= many.instance_count or not is_instance_valid(flying.target):
			break
		var goal := _pour_point(flying.target, flying.kind)
		var top := flying.from.lerp(goal, 0.4) + Vector3.UP * 0.12
		var t := flying.time
		many.set_instance_transform(count, Transform3D(Basis.from_scale(Vector3.ONE * 1.3), flying.from.lerp(top, t).lerp(top.lerp(goal, t), t)))
		many.set_instance_color(count, flying.kind.seed_color.srgb_to_linear())
		count += 1
	many.visible_instance_count = count
