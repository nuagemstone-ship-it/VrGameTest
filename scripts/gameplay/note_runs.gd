class_name NoteRuns
extends Node3D
## Four trails of humming dots, GAME_PLAN 7. Touch one and the next lights for a few seconds. All eight in
## one go play back as a tune, leave a faint ribbon, and hang a chime under the eaves of the house.

signal finished(run: int)

const RUNS: Array[Array] = [
	[Vector3(0.5, -13.8, 4.8), Vector3(-1.8, -11.4, 4.5), Vector3(0.5, -9, 4.8), Vector3(-1.8, -6.6, 4.5), Vector3(0.5, -4.2, 4.8), Vector3(0.9, -3.6, 3.5), Vector3(1, -1.2, 2.6), Vector3(0.5, 1.4, 3)],
	[Vector3(6.2, -25.2, 2.3), Vector3(2.8, -25.2, 6), Vector3(-2.3, -25.2, 6.2), Vector3(-6, -25.2, 2.8), Vector3(-6.2, -25.2, -2.3), Vector3(-2.8, -25.2, -6), Vector3(-0.2, -25.2, -6.6), Vector3(2.2, -26.4, -6.7)],
	[Vector3(-2.7, -57.9, 4.1), Vector3(-4.5, -56.1, 1.8), Vector3(-4.8, -54.4, -1), Vector3(-3.4, -52.7, -3.5), Vector3(-0.9, -50.9, -4.8), Vector3(2, -49, -4.4), Vector3(4.1, -47.4, -2.5), Vector3(4.8, -45.7, 0.2)],
	[Vector3(0, 1.4, 10), Vector3(-1.9, 2.8, 9.8), Vector3(-5.8, 3.4, 9.3), Vector3(-10.5, 6.3, 8), Vector3(-13, 3, 0.5), Vector3(-13.6, 6.6, -5), Vector3(-10.4, 5, -8.7), Vector3(-7.5, 8.9, -11)],
]
## The notes of each run, in steps of the game's scale. Every run is its own little tune going up.
const TUNES: Array[Array] = [
	[0, 1, 2, 4, 3, 5, 6, 7], [0, 2, 1, 3, 5, 4, 6, 8], [2, 3, 5, 4, 6, 7, 6, 9], [0, 2, 4, 5, 4, 6, 7, 10],
]
const COLORS: Array[Color] = [Color("#ffb45a"), Color("#35e0c8"), Color("#b39aff"), Color("#fff27a")]
const REACH := 0.4
const SECONDS := 5.0
## The first dot hums on this many seconds, for players this near.
const HUM := 2.4
const HEARD := 9.0
const HOUSE := &"F2"
const CHIME_REACH := 0.16

var _done: Array[bool] = [false, false, false, false]
var _open: Array[bool] = [false, false, false, false]
var _at: Array[int] = [0, 0, 0, 0]
var _left := 0.0
## The run that is being played, or -1.
var _now := -1
var _dots: Array[MeshInstance3D] = []
var _ribbons: Array[RootLine] = [null, null, null, null]
var _chimes: Array[Node3D] = []
var _touching: Array[bool] = [false, false, false, false]
var _time := 0.0
var _hum := 0.0
var _player: Player
var _house: Node3D


func _init(world: World) -> void:
	_house = world.item(HOUSE)


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.12
	ball.height = 0.24
	ball.radial_segments = 16
	ball.rings = 8
	for i in RUNS.size():
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.disable_fog = true
		paint.albedo_color = COLORS[i].lightened(0.3)
		var dot := MeshInstance3D.new()
		dot.mesh = ball
		dot.material_override = paint
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dot)
		_dots.append(dot)
		_chimes.append(_make_chime(i, paint))
	_show()


func state() -> Array[bool]:
	return _done.duplicate()


## `open` says which runs are there by now.
func restore(saved: Array, open: Array[bool]) -> void:
	_now = -1
	for i in RUNS.size():
		_done[i] = i < saved.size() and bool(saved[i])
		_at[i] = 0
		if _ribbons[i] != null:
			_ribbons[i].queue_free()
			_ribbons[i] = null
		if _done[i]:
			_draw_ribbon(i).show_lit()
	set_open(open)


func set_open(open: Array[bool]) -> void:
	_open = open.duplicate()
	_show()


func _show() -> void:
	for i in RUNS.size():
		_dots[i].visible = _open[i] and not _done[i]
		_dots[i].position = RUNS[i][_at[i]]
		_chimes[i].visible = _done[i]


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = PlantAbility.find_player(self)
		if _player == null:
			return
	_time += delta
	_hum -= delta
	var hums := _hum <= 0.0
	if hums:
		_hum = HUM
	if _now >= 0:
		_left -= delta
		if _left <= 0.0:
			_at[_now] = 0
			_now = -1
			_show()
	for i in RUNS.size():
		if _dots[i].visible:
			var size := 1.0 + 0.15 * sin(_time * 4.0)
			_dots[i].scale = Vector3.ONE * (size if i != _now else size * lerpf(0.5, 1.2, _left / SECONDS))
			if hums and i != _now and _player.head.global_position.distance_to(_dots[i].position) < HEARD:
				Sounds.play(self, &"tap", _dots[i].position, 2.0 * Sounds.note(TUNES[i][0]), -8.0, false)
			if _is_touched(_dots[i].position, REACH):
				_take(i)
		if _done[i]:
			var touched := _is_touched(_chimes[i].global_position, CHIME_REACH)
			if touched and not _touching[i]:
				_play_tune(i, _chimes[i].global_position)
			_touching[i] = touched


func _is_touched(at: Vector3, reach: float) -> bool:
	return _player.head.global_position.distance_to(at) < reach or _player.hands.any(
			func(hand: PlayerHand) -> bool: return hand.global_position.distance_to(at) < reach)


func _take(run: int) -> void:
	if _now >= 0 and _now != run:
		_at[_now] = 0
	Sounds.play(self, &"bell", RUNS[run][_at[run]], Sounds.note(TUNES[run][_at[run]]), 0.0, false)
	for hand in _player.hands:
		hand.pulse(0.35, 0.04)
	_at[run] += 1
	_now = run
	_left = SECONDS
	if _at[run] == RUNS[run].size():
		_now = -1
		_at[run] = 0
		_done[run] = true
		_draw_ribbon(run).run(12.0)
		_play_tune(run, _player.head.global_position)
		finished.emit(run)
	_show()


## The eight notes on half beats.
func _play_tune(run: int, at: Vector3) -> void:
	var tween := create_tween()
	for i in RUNS[run].size():
		tween.tween_callback(Sounds.play.bind(self, &"pluck", at, 2.0 * Sounds.note(TUNES[run][i]), 0.0, false))
		tween.tween_interval(0.3)


func _draw_ribbon(run: int) -> RootLine:
	var line := RootLine.new()
	line.color = COLORS[run].darkened(0.35)
	line.radius = 0.012
	add_child(line)
	var points: Array[Vector3] = []
	points.assign(RUNS[run])
	line.through(points)
	_ribbons[run] = line
	return line


## A little crystal on a thread, under the beam over the door of the house.
func _make_chime(run: int, paint: Material) -> Node3D:
	var chime := Node3D.new()
	var glass := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.045
	shape.bottom_radius = 0.0
	shape.height = 0.2
	shape.radial_segments = 6
	shape.rings = 0
	glass.mesh = shape
	var thread := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.004
	stick.bottom_radius = 0.004
	stick.height = 0.3
	stick.radial_segments = 4
	stick.rings = 0
	thread.mesh = stick
	thread.position.y = 0.25
	for part: MeshInstance3D in [glass, thread]:
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chime.add_child(part)
	add_child(chime)
	chime.global_transform = _house.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.75 + 0.5 * run, 1.9, -2.12))
	return chime
