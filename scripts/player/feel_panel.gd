class_name FeelPanel
extends Node3D
## Sliders for every feel value, dragged with your own hands.
## Click both thumbsticks together to show or hide it. Pinch or squeeze a knob and move it.
## Values change at once and are saved when you let go.

const NOTHING := -1
const RESET := -2
const ROWS := 9
const ROW := 0.042
const COLUMN := 0.31
const TRACK := 0.15
const GRAB := 0.04
const HOLD_SECONDS := 0.6
const TOO_FAR := 1.6
const DIM := Color(0.75, 0.78, 0.9)
const BRIGHT := Color(1.0, 0.8, 0.2)

var _feel: Feel
var _values: Array[Dictionary] = []
var _labels: Array[Label3D] = []
var _tracks := MultiMesh.new()
var _knobs := MultiMesh.new()
var _reset_label: Label3D
## What each hand drags: a slider number, RESET or NOTHING.
var _drag: Array[int] = [NOTHING, NOTHING]
var _drag_off: Array[float] = [0.0, 0.0]
var _was_closed: Array[bool] = [false, false]
var _held_for := 0.0


func setup(feel: Feel) -> void:
	_feel = feel
	_values = feel.values()
	visible = false
	_build()


func toggle(head: Transform3D) -> void:
	visible = not visible
	if visible:
		var place := head.translated_local(Vector3(0.0, -0.16, -0.45))
		place.basis = place.basis * Basis(Vector3.RIGHT, deg_to_rad(-22.0))
		global_transform = place
		for i in _values.size():
			_show(i)


## Lets both hands use the panel. Called by the player every physics step.
func use(hands: Array[PlayerHand], head: Vector3, delta: float) -> void:
	if visible and global_position.distance_to(head) > TOO_FAR:
		visible = false
	var bright := {}
	var holding_reset := false
	for i in hands.size():
		var hand := hands[i]
		if not visible or hand.held != null or hand.is_touching():
			_let_go(i)
			hand.busy = false
			continue
		var at := global_transform.affine_inverse() * hand.pinch_point()
		var closed := maxf(hand.grip, hand.trigger) > 0.5
		var near := _nearest(at)
		hand.busy = _drag[i] != NOTHING or _is_over(at)
		if closed and not _was_closed[i] and near != NOTHING:
			_drag[i] = near
			if near != RESET:
				_drag_off[i] = _knob_place(near).x - at.x
			hand.pulse(0.4, 0.03)
		elif not closed:
			_let_go(i)
		_was_closed[i] = closed
		if _drag[i] == RESET:
			holding_reset = true
			if _held_for < HOLD_SECONDS and _held_for + delta >= HOLD_SECONDS:
				reset()
				hand.pulse(0.9, 0.12)
		elif _drag[i] != NOTHING:
			_slide(_drag[i], at.x + _drag_off[i], hand)
		bright[_drag[i] if _drag[i] != NOTHING else near] = true
	_held_for = _held_for + delta if holding_reset else 0.0
	if visible:
		for i in _values.size():
			_knobs.set_instance_color(i, BRIGHT if bright.has(i) else DIM)
		_reset_label.modulate = BRIGHT if bright.has(RESET) else DIM
		_reset_label.text = "hold..." if holding_reset and _held_for < HOLD_SECONDS else "reset to defaults"


func reset() -> void:
	_feel.reset()
	_feel.save()
	for i in _values.size():
		_show(i)


## Where a slider's knob is, in panel space.
func knob_place(value_name: StringName) -> Vector3:
	for i in _values.size():
		if _values[i].name == value_name:
			return _knob_place(i)
	return Vector3.ZERO


func reset_place() -> Vector3:
	return Vector3(0.0, -(ROWS * 0.5 + 0.4) * ROW, 0.012)


func _knob_place(i: int) -> Vector3:
	var v := _values[i]
	return _row_place(i) + Vector3(TRACK * inverse_lerp(v.low, v.high, _feel.get(v.name)), 0.0, 0.0)


func _row_place(i: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3((i / ROWS) * COLUMN - 0.155, (ROWS * 0.5 - i % ROWS) * ROW, 0.012)


func _nearest(at: Vector3) -> int:
	var best := NOTHING
	var best_gap := GRAB
	for i in _values.size():
		var gap := at.distance_to(_knob_place(i))
		if gap < best_gap:
			best_gap = gap
			best = i
	var to_reset := (at - reset_place()).abs()
	if best == NOTHING and to_reset.x < 0.09 and to_reset.y < 0.03 and to_reset.z < 0.05:
		best = RESET
	return best


func _is_over(at: Vector3) -> bool:
	return absf(at.x) < COLUMN + 0.05 and absf(at.y) < ROWS * ROW * 0.5 + 0.08 and absf(at.z) < 0.1


func _slide(i: int, x: float, hand: PlayerHand) -> void:
	var v := _values[i]
	var before: float = _feel.get(v.name)
	_feel.set_value(v.name, lerpf(v.low, v.high, clampf((x - _row_place(i).x) / TRACK, 0.0, 1.0)))
	if not is_equal_approx(before, _feel.get(v.name)):
		hand.pulse(0.12, 0.01)
		_show(i)


func _let_go(i: int) -> void:
	if _drag[i] >= 0:
		_feel.save()
	_drag[i] = NOTHING


func _show(i: int) -> void:
	_knobs.set_instance_transform(i, Transform3D(Basis.IDENTITY, _knob_place(i)))
	var v := _values[i]
	var places := 3 if v.step < 0.01 else (2 if v.step < 0.1 else (1 if v.step < 1.0 else 0))
	_labels[i].text = "%s  %s" % [(v.name as String).replace("_", " "), String.num(_feel.get(v.name), places)]


func _build() -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var back := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(COLUMN * 2.0 + 0.04, ROW * (ROWS + 2.4), 0.008)
	back.mesh = board
	back.position.y = -0.2 * ROW
	var dark := paint.duplicate() as StandardMaterial3D
	dark.albedo_color = Color(0.1, 0.09, 0.16)
	back.material_override = dark
	add_child(back)
	var line := BoxMesh.new()
	line.size = Vector3(TRACK, 0.004, 0.004)
	var ball := SphereMesh.new()
	ball.radius = 0.0115
	ball.height = 0.023
	ball.radial_segments = 12
	ball.rings = 6
	for set_up: Array in [[_tracks, line], [_knobs, ball]]:
		var many: MultiMesh = set_up[0]
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = set_up[1]
		many.instance_count = _values.size()
		var show_many := MultiMeshInstance3D.new()
		show_many.multimesh = many
		show_many.material_override = paint
		add_child(show_many)
	for i in _values.size():
		_tracks.set_instance_transform(i, Transform3D(Basis.IDENTITY, _row_place(i) + Vector3(TRACK * 0.5, 0.0, -0.006)))
		_tracks.set_instance_color(i, Color(0.4, 0.4, 0.55))
		_knobs.set_instance_color(i, DIM)
		_labels.append(_label(_row_place(i) + Vector3(-0.018, 0.0, -0.007), HORIZONTAL_ALIGNMENT_RIGHT, 30))
		_show(i)
	_reset_label = _label(reset_place(), HORIZONTAL_ALIGNMENT_CENTER, 40)
	_reset_label.text = "reset to defaults"


func _label(at: Vector3, align: HorizontalAlignment, size: int) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.horizontal_alignment = align
	label.font_size = size
	label.pixel_size = 0.0005
	label.outline_size = 0
	label.modulate = DIM
	add_child(label)
	return label
