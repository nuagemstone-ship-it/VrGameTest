class_name Moths
extends Node3D
## Seven light moths sleep in hard places, GAME_PLAN 7. Touch one and it circles you once and flies home to
## the tree on the farm, where one of seven buds lights up. With all seven the tree blooms, and a hand
## on its trunk turns day into night and back.

signal found(count: int)
signal night_changed(on: bool)

const PLACES: Array[Vector3] = [
	Vector3(3.6, -11.3, -3.7), Vector3(3.8, -12.3, -3.9), Vector3(6.9, -21.4, -4.0), Vector3(2.8, -47.6, 4.8),
	Vector3(0, -82.4, -10.8), Vector3(5.8, 15.6, -10.0), Vector3(-6.6, 6.0, -8.8),
]
## This one is only seen in the light of a lit blade.
const HIDDEN := 3
const TREE := &"F4"
const REACH := 0.3
const COLOR := Color("#ffe9a0")
const SPEED := 9.0
const CIRCLE_SECONDS := 2.4
## No moth moves its wings further away than this.
const SEEN := 30.0
const BUD := 0.13
const NIGHT_PAUSE := 4.0

var is_night := false

var _tree: Node3D
var _moths: Array[Moth] = []
var _buds: Array[MeshInstance3D] = []
var _bud_paint := StandardMaterial3D.new()
var _dark_paint := StandardMaterial3D.new()
var _player: Player
var _pause := 0.0


class Moth:
	var body := Node3D.new()
	var wings: Array[MeshInstance3D] = []
	var paint := StandardMaterial3D.new()
	var body_paint := StandardMaterial3D.new()
	var place: Vector3
	var is_found := false
	## Seconds since it woke, or -1.
	var flying := -1.0
	var way: Array[Vector3] = []
	var beat := 0.0


func _init(world: World) -> void:
	_tree = world.item(TREE)


func _ready() -> void:
	for paint: StandardMaterial3D in [_bud_paint, _dark_paint]:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bud_paint.albedo_color = COLOR
	_dark_paint.albedo_color = Color("#6d4a5c")
	for at in PLACES:
		_moths.append(_make_moth(at))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_hang_buds()
	_show_buds()


func count() -> int:
	return _moths.filter(func(moth: Moth) -> bool: return moth.is_found).size()


func state() -> Array[bool]:
	var out: Array[bool] = []
	for moth in _moths:
		out.append(moth.is_found)
	return out


func restore(saved: Array, night: bool) -> void:
	for i in _moths.size():
		var moth := _moths[i]
		moth.is_found = i < saved.size() and bool(saved[i])
		moth.flying = -1.0
		moth.body.position = moth.place
		moth.body.visible = not moth.is_found and i != HIDDEN
		_fold(moth)
	is_night = night and count() == _moths.size()
	_show_buds()


func _make_moth(at: Vector3) -> Moth:
	var moth := Moth.new()
	moth.place = at
	moth.body_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moth.body_paint.albedo_color = Color("#c8642c")
	moth.paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moth.paint.disable_fog = true
	moth.paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.12
	ball.radial_segments = 10
	ball.rings = 5
	var middle := MeshInstance3D.new()
	middle.mesh = ball
	middle.rotation.x = PI / 2
	moth.body.add_child(middle)
	for side: float in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		wing.mesh = _wing(side)
		moth.wings.append(wing)
		moth.body.add_child(wing)
	for part: MeshInstance3D in [middle, moth.wings[0], moth.wings[1]]:
		part.material_override = moth.paint if part != middle else moth.body_paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moth.body)
	moth.body.position = at
	_fold(moth)
	return moth


## Two rounded leaves on each side, the front one larger.
static func _wing(side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf: Array in [[Vector3(0.1, 0, -0.045), 0.085, 0.055], [Vector3(0.07, 0, 0.05), 0.06, 0.045]]:
		var middle: Vector3 = leaf[0]
		for i in 10:
			for corner: Vector3 in [Vector3.ZERO, _rim(leaf, i), _rim(leaf, i + 1)]:
				st.set_normal(Vector3.UP)
				st.add_vertex((middle + corner) * Vector3(side, 1, 1))
	return st.commit()


static func _rim(leaf: Array, i: int) -> Vector3:
	return Vector3(cos(TAU * i / 10.0) * leaf[1], 0.0, sin(TAU * i / 10.0) * leaf[2])


func _fold(moth: Moth) -> void:
	moth.paint.albedo_color = COLOR.darkened(0.45)
	moth.wings[0].rotation.z = -1.3
	moth.wings[1].rotation.z = 1.3


# --- The tree ---

## Spread over the crown, where a look from outside meets the leaves. They are children of the drawn tree,
## so they stay on it when it grows.
func _hang_buds() -> void:
	var visual := _tree.get_node(^"Visual") as MeshInstance3D
	var box := visual.global_transform * visual.mesh.get_aabb()
	var middle := box.get_center()
	var space := get_world_3d().direct_space_state
	var ball := SphereMesh.new()
	ball.radius = BUD
	ball.height = BUD * 2.0
	ball.radial_segments = 12
	ball.rings = 6
	for i in PLACES.size():
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / PLACES.size())
		var y := lerpf(box.position.y + box.size.y * 0.6, box.end.y - 0.4, float(i % 3) / 2.0)
		var from := Vector3(middle.x, y, middle.z) + out * box.size.length()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(middle.x, y, middle.z), 1))
		var bud := MeshInstance3D.new()
		bud.mesh = ball
		bud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(bud)
		bud.global_position = hit.position if not hit.is_empty() else Vector3(middle.x, y, middle.z) + out * box.size.x * 0.4
		_buds.append(bud)


func _show_buds() -> void:
	var lit := count()
	for i in _buds.size():
		_buds[i].material_override = _bud_paint if i < lit else _dark_paint
		_buds[i].scale = Vector3.ONE * (1.8 if lit == PLACES.size() else 1.0 if i < lit else 0.6)


func _bud_place(number: int) -> Vector3:
	return _buds[number].global_position if number < _buds.size() else _tree.global_position + Vector3.UP * 4.0


# --- Every frame ---

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = PlantAbility.find_player(self)
		if _player == null:
			return
		for hand in _player.hands:
			hand.planted.connect(func(_at: Vector3, _n: Vector3, _s: float) -> void: _on_planted(hand))
	_pause -= delta
	var head := _player.head.global_position
	for i in _moths.size():
		var moth := _moths[i]
		if moth.flying >= 0.0:
			_fly(moth, delta)
		elif not moth.is_found and moth.place.distance_to(head) < SEEN:
			_sleep(moth, i == HIDDEN, delta)


func _sleep(moth: Moth, hidden: bool, delta: float) -> void:
	if hidden:
		var lamp := Knife.lit()
		moth.body.visible = lamp != null and lamp.global_position.distance_to(moth.place) < Knife.LIGHT_REACH
		if not moth.body.visible:
			return
	# It breathes, slowly.
	moth.beat += delta
	var open := 1.3 - 0.12 * (0.5 + 0.5 * sin(moth.beat * 1.8))
	moth.wings[0].rotation.z = -open
	moth.wings[1].rotation.z = open
	var touched := _player.head.global_position.distance_to(moth.place) < REACH
	for hand in _player.hands:
		if hand.global_position.distance_to(moth.place) < REACH:
			touched = true
			hand.pulse(0.4, 0.05)
	if touched:
		_wake(moth)


func _wake(moth: Moth) -> void:
	moth.is_found = true
	moth.flying = 0.0
	moth.paint.albedo_color = COLOR
	# Up the middle of the shaft and over the grass.
	moth.way = [_bud_place(count() - 1)]
	if moth.place.y < 0.0:
		moth.way = [Vector3(0, moth.place.y, 0), Vector3(0, 5, 0), moth.way[0]]
	for step in 3:
		Sounds.play(self, &"bell", moth.place, Sounds.note(step * 2 + 2), -4.0 - step * 2.0, false)
	found.emit(count())


func _fly(moth: Moth, delta: float) -> void:
	moth.flying += delta
	var flap := sin(moth.flying * 26.0) * 0.9
	moth.wings[0].rotation.z = flap
	moth.wings[1].rotation.z = -flap
	var from := moth.body.global_position
	var goal: Vector3
	if moth.flying < CIRCLE_SECONDS:
		var angle := TAU * moth.flying / CIRCLE_SECONDS
		var start := moth.place - _player.head.global_position
		goal = _player.head.global_position + Vector3(start.x, 0, start.z).normalized().rotated(Vector3.UP, angle) * 0.8 + Vector3.UP * (0.1 + 0.2 * sin(angle * 2.0))
	else:
		goal = moth.way[0]
		if from.distance_to(goal) < 0.05:
			moth.way.pop_front()
			if moth.way.is_empty():
				_arrive(moth)
			return
	var next := from.move_toward(goal, SPEED * minf(moth.flying + 0.3, 1.0) * delta)
	if next.distance_to(from) > 0.0001:
		var look := (next - from).normalized()
		if absf(look.y) < 0.98:
			moth.body.global_basis = moth.body.global_basis.slerp(Basis.looking_at(look), 1.0 - exp(-8.0 * delta)).orthonormalized()
	moth.body.global_position = next


func _arrive(moth: Moth) -> void:
	moth.flying = -1.0
	moth.body.visible = false
	Sounds.play(self, &"bell", moth.body.global_position, Sounds.note(count()), 0.0, false)
	_show_buds()


func _on_planted(hand: PlayerHand) -> void:
	if hand.surface.node != _tree or _pause > 0.0 or count() < _moths.size():
		return
	_pause = NIGHT_PAUSE
	is_night = not is_night
	hand.pulse(0.6, 0.2)
	Sounds.play(self, &"bell", hand.global_position, 0.5, 2.0, false)
	night_changed.emit(is_night)
