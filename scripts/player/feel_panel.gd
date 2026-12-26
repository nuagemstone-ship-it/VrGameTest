class_name FeelPanel
extends Node3D
## Sliders for the feel values, dragged with your own hands.
## Click both thumbsticks together to show or hide it. Pinch or squeeze a knob and move it.
## The first page has the four values that matter most, the second page has the rest.
## Values change at once and are saved when you let go.

const NOTHING := -1
const RESET := -2
const PAGE := -3
const FIRST_PAGE: Array[StringName] = [&"jump", &"speed_cap", &"weight", &"body_height"]
const NAMES := {
	&"speed_cap": "top speed", &"body_height": "height", &"min_push": "soft push", &"release_window": "smooth",
	&"max_fall_speed": "max fall", &"ground_stop": "stop", &"let_go": "lift off", &"grip_reach": "grab reach",
	&"hand_tilt": "hand tilt", &"hand_forward": "hand ahead", &"snap_turn": "turn",
}
const GRAB := 0.04
const HOLD_SECONDS := 0.6
const TOO_FAR := 1.6
const WIDTH := 0.6
const TALL := 0.36
const DIM := Color(0.75, 0.78, 0.9)
const BRIGHT := Color(1.0, 0.8, 0.2)
const FACE := 0.012


## One slider: which value, and where it sits.
class Row:
	var name: StringName
	var low: float
	var high: float
	var step: float
	var page: int
	var start: Vector3
	var length: float
	var label: Label3D


var _feel: Feel
var _rows: Array[Row] = []
var _page := 0
var _tracks := MultiMesh.new()
var _knobs := MultiMesh.new()
var _reset_label: Label3D
var _page_label: Label3D
## What each hand drags: a slider number, RESET, PAGE or NOTHING.
var _drag: Array[int] = [NOTHING, NOTHING]
var _drag_off: Array[float] = [0.0, 0.0]
var _was_closed: Array[bool] = [false, false]
var _held_for := 0.0


func setup(feel: Feel) -> void:
	_feel = feel
	visible = false
	_make_rows()
	_build()


func toggle(head: Transform3D) -> void:
	visible = not visible
	if visible:
		var place := head.translated_local(Vector3(0.0, -0.16, -0.45))
		place.basis = place.basis * Basis(Vector3.RIGHT, deg_to_rad(-22.0))
		global_transform = place
		show_page(0)


func show_page(page: int) -> void:
	_page = page
	_page_label.text = "more >" if page == 0 else "< back"
	for i in _rows.size():
		_show(i)


## Lets both hands use the panel. Called by the player every physics step.
func use(hands: Array[PlayerHand], head: Vector3, delta: float) -> void:
	if visible and global_position.distance_to(head) > TOO_FAR:
		visible = false
	var bright := {}
	var holding_reset := false
	for i in hands.size():
		var hand := hands[i]
		var closed := maxf(hand.grip, hand.trigger) > 0.5
		var pinched := closed and not _was_closed[i]
		_was_closed[i] = closed
		if not visible or hand.held != null or hand.is_touching():
			_let_go(i)
			hand.busy = false
			continue
		var at := global_transform.affine_inverse() * hand.pinch_point()
		var near := _nearest(at)
		hand.busy = _drag[i] != NOTHING or _is_over(at)
		if not closed:
			_let_go(i)
		elif pinched and near == PAGE:
			show_page(1 - _page)
			hand.pulse(0.4, 0.03)
		elif pinched and near != NOTHING:
			_drag[i] = near
			if near != RESET:
				_drag_off[i] = _knob_place(_rows[near]).x - at.x
			hand.pulse(0.4, 0.03)
		if _drag[i] == RESET:
			holding_reset = true
			if _held_for < HOLD_SECONDS and _held_for + delta >= HOLD_SECONDS:
				reset()
				hand.pulse(0.9, 0.12)
		elif _drag[i] != NOTHING:
			_slide(_drag[i], at.x + _drag_off[i], hand)
		bright[_drag[i] if _drag[i] != NOTHING else near] = true
	_held_for = _held_for + delta if holding_reset else 0.0
	if not visible:
		return
	for i in _rows.size():
		_knobs.set_instance_color(i, BRIGHT if bright.has(i) else DIM)
	_page_label.modulate = BRIGHT if bright.has(PAGE) else DIM
	_reset_label.modulate = BRIGHT if bright.has(RESET) else DIM
	_reset_label.text = "hold..." if holding_reset and _held_for < HOLD_SECONDS else "reset all"


## Puts every value on both pages back to its default.
func reset() -> void:
	_feel.reset()
	_feel.save()
	for i in _rows.size():
		_show(i)


## Where a slider's knob is, in panel space.
func knob_place(value_name: StringName) -> Vector3:
	for row in _rows:
		if row.name == value_name:
			return _knob_place(row)
	return Vector3.ZERO


func reset_place() -> Vector3:
	return Vector3(-0.17, -TALL * 0.5 + 0.03, FACE)


func page_place() -> Vector3:
	return Vector3(0.17, -TALL * 0.5 + 0.03, FACE)


func _knob_place(row: Row) -> Vector3:
	return row.start + Vector3(row.length * inverse_lerp(row.low, row.high, _feel.get(row.name)), 0.0, 0.0)


func _nearest(at: Vector3) -> int:
	var best := NOTHING
	var best_gap := GRAB
	for i in _rows.size():
		if _rows[i].page != _page:
			continue
		var gap := at.distance_to(_knob_place(_rows[i]))
		if gap < best_gap:
			best_gap = gap
			best = i
	if best != NOTHING:
		return best
	for button: Array in [[RESET, reset_place()], [PAGE, page_place()]]:
		var off := (at - (button[1] as Vector3)).abs()
		if off.x < 0.09 and off.y < 0.03 and off.z < 0.05:
			return button[0]
	return NOTHING


func _is_over(at: Vector3) -> bool:
	return absf(at.x) < WIDTH * 0.5 + 0.06 and absf(at.y) < TALL * 0.5 + 0.06 and absf(at.z) < 0.1


func _slide(i: int, x: float, hand: PlayerHand) -> void:
	var row := _rows[i]
	var before: float = _feel.get(row.name)
	_feel.set_value(row.name, lerpf(row.low, row.high, clampf((x - row.start.x) / row.length, 0.0, 1.0)))
	if not is_equal_approx(before, _feel.get(row.name)):
		hand.pulse(0.12, 0.01)
		_show(i)


func _let_go(i: int) -> void:
	if _drag[i] >= 0:
		_feel.save()
	_drag[i] = NOTHING


func _show(i: int) -> void:
	var row := _rows[i]
	var here := row.page == _page
	# Sliders of the other page shrink to nothing, so both pages stay two draw calls.
	var size := Basis.IDENTITY if here else Basis.from_scale(Vector3.ONE * 0.0001)
	var stretch := Basis.from_scale(Vector3(row.length, 1.0, 1.0))
	_knobs.set_instance_transform(i, Transform3D(size, _knob_place(row)))
	_tracks.set_instance_transform(i, Transform3D(stretch * size, row.start + Vector3(row.length * 0.5, 0.0, -0.006)))
	row.label.visible = here
	var places := 3 if row.step < 0.01 else (2 if row.step < 0.1 else (1 if row.step < 1.0 else 0))
	row.label.text = "%s  %s" % [NAMES.get(row.name, row.name), String.num(_feel.get(row.name), places)]


func _make_rows() -> void:
	var rest := 0
	for v in _feel.values():
		var row := Row.new()
		row.name = v.name
		row.low = v.low
		row.high = v.high
		row.step = v.step
		var first := FIRST_PAGE.find(row.name)
		if first >= 0:
			row.start = Vector3(-0.03, 0.125 - first * 0.066, FACE)
			row.length = 0.28
		else:
			row.page = 1
			@warning_ignore("integer_division")
			row.start = Vector3(-0.14 + (rest / 7) * 0.295, 0.15 - (rest % 7) * 0.043, FACE)
			row.length = 0.125
			rest += 1
		_rows.append(row)


func _build() -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var back := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(WIDTH, TALL, 0.008)
	back.mesh = board
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.1, 0.09, 0.16)
	back.material_override = dark
	add_child(back)
	var line := BoxMesh.new()
	line.size = Vector3(1.0, 0.004, 0.004)
	var ball := SphereMesh.new()
	ball.radius = 0.0125
	ball.height = 0.025
	ball.radial_segments = 12
	ball.rings = 6
	for pair: Array in [[_tracks, line], [_knobs, ball]]:
		var many: MultiMesh = pair[0]
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = pair[1]
		many.instance_count = _rows.size()
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.material_override = paint
		add_child(shown)
	for i in _rows.size():
		var row := _rows[i]
		_tracks.set_instance_color(i, Color(0.4, 0.4, 0.55))
		_knobs.set_instance_color(i, DIM)
		row.label = _label(row.start + Vector3(-0.02, 0.0, -0.007), HORIZONTAL_ALIGNMENT_RIGHT, 52 if row.page == 0 else 28)
	_reset_label = _label(reset_place(), HORIZONTAL_ALIGNMENT_CENTER, 44)
	_reset_label.text = "reset all"
	_page_label = _label(page_place(), HORIZONTAL_ALIGNMENT_CENTER, 44)
	show_page(0)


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
