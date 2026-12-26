class_name RootLine
extends MeshInstance3D
## A root from a bed along the ground, over the rim and down the wall, and the ball of light that runs
## along it. The way is found by feeling for whatever is solid there, so it fits any cave.

## The light has come this low. Sent all the way down.
signal passed_height(y: float)
signal arrived

const RADIUS := 0.12
const SIDES := 6
const GROUND_SPEED := 4.0
const WALL_SPEED := 9.0
const STEP := 0.5
const TAP := 0.6
## Out from the wall, so the root lies on it.
const LIFT := 0.04
## Metres from the middle where it feels for the giant root.
const CLIMB_FROM := 4.5

var color := Color("#ffd98a")
## How thick the root is.
var radius := RADIUS
## The light waits at the end until this is set.
var stays := false

var _points := PackedVector3Array()
## Distance along the root at each point.
var _along := PackedFloat32Array()
## Where the wall begins.
var _rim := 0.0
var _at := 0.0
var _running := false
var _even_speed := 0.0
var _paint := ShaderMaterial.new()
var _ball := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _next_tap := 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = preload("res://shaders/root_line.gdshader")
	_paint.set_shader_parameter(&"radius", radius)
	_paint.set_shader_parameter(&"color", color)
	material_override = _paint
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	ball.radial_segments = 16
	ball.rings = 8
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.disable_fog = true
	shine.albedo_color = Color("#fff3cf")
	ball.material = shine
	_ball.mesh = ball
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.light_color = color
	_light.omni_range = 4.0
	_light.light_energy = 1.5
	_light.light_specular = 0.0
	_ball.add_child(_light)
	_ball.visible = false
	add_child(_ball)
	set_process(false)


## Feels its way from a bed to `rim` metres from the middle, then down to `bottom`. Needs the world's shapes,
## so call it when they are there. With `bottom` above the ground it stops at the rim.
func lay(from: Vector3, rim: float, bottom: float) -> void:
	_points.clear()
	var out := Vector3(from.x, 0.0, from.z)
	var way := out.normalized()
	var steps := ceili((out.length() - rim) / STEP)
	for i in steps + 1:
		var flat := way * lerpf(out.length(), rim, float(i) / steps)
		var hit := _feel(Vector3(flat.x, from.y + 2.0, flat.z), Vector3(flat.x, from.y - 6.0, flat.z))
		_points.append(hit if hit != Vector3.INF else Vector3(flat.x, from.y, flat.z))
	var last := _points[-1]
	_rim = 0.0
	for i in range(1, _points.size()):
		_rim += _points[i].distance_to(_points[i - 1])
	var y := last.y - STEP
	while y > bottom:
		var hit := _feel(Vector3(0, y, 0), way * 40.0 + Vector3(0, y, 0))
		if hit != Vector3.INF:
			_points.append(hit)
		y -= STEP
	_build()


## Winds up the giant root from a knot to a height.
func climb(from: Vector3, top: float) -> void:
	_points = [from]
	_rim = 0.0
	var angle := atan2(from.z, from.x)
	var y := from.y + STEP
	while y < top:
		angle += 0.14
		var out := Vector3(cos(angle), 0.0, sin(angle)) * CLIMB_FROM
		var hit := _feel(Vector3(out.x, y, out.z), Vector3(0, y, 0))
		if hit != Vector3.INF:
			_points.append(hit)
		y += STEP
	_build()


## Straight from point to point.
func through(points: Array[Vector3]) -> void:
	_points = PackedVector3Array(points)
	_rim = 0.0
	_build()


func _feel(from: Vector3, to: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	var skip: Array[RID] = []
	for i in 6:
		ray.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			break
		if not hit.collider is Plant:
			return hit.position + hit.normal * LIFT
		skip.append(hit.rid)
	return Vector3.INF


func _build() -> void:
	_along.clear()
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var side := Vector3.UP
	var length := 0.0
	for i in _points.size():
		if i > 0:
			length += _points[i].distance_to(_points[i - 1])
		_along.append(length)
		var ahead := (_points[mini(i + 1, _points.size() - 1)] - _points[maxi(i - 1, 0)]).normalized()
		side = (side - ahead * side.dot(ahead)).normalized()
		if side == Vector3.ZERO:
			side = ahead.cross(Vector3.RIGHT if absf(ahead.x) < 0.9 else Vector3.UP).normalized()
		for k in SIDES:
			var n := side.rotated(ahead, TAU * k / SIDES)
			positions.append(_points[i] + n * radius)
			normals.append(n)
			uvs.append(Vector2(length, 0.0))
			if i > 0:
				var a := (i - 1) * SIDES + k
				var b := (i - 1) * SIDES + (k + 1) % SIDES
				order.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var tube := ArrayMesh.new()
	tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = tube


func length() -> float:
	return _along[-1] if not _along.is_empty() else 0.0


## Where the light is.
func head() -> Vector3:
	return _point_at(_at)


## With a `speed` it goes at that all the way.
func run(speed := 0.0) -> void:
	_even_speed = speed
	_at = 0.0
	_running = true
	_ball.scale = Vector3.ONE
	_ball.visible = true
	_next_tap = 0.0
	set_process(true)
	Sounds.play(self, &"tap", head(), 0.5, 2.0, false)


## All of it lit at once, without a light running. For loading a save.
func show_lit() -> void:
	_at = length() + 5.0
	_running = false
	_ball.visible = false
	set_process(false)
	_paint.set_shader_parameter(&"reached", _at)


## The waiting light sinks in and goes out.
func sink() -> void:
	stays = false
	var tween := create_tween()
	tween.tween_property(_ball, ^"scale", Vector3.ONE * 0.01, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(show_lit)


## Taps while it waits: call it on each heartbeat.
func beat() -> void:
	if stays and not _running and _ball.visible:
		_tap()


func _process(delta: float) -> void:
	_at += delta * (_even_speed if _even_speed > 0.0 else GROUND_SPEED if _at < _rim else WALL_SPEED)
	_paint.set_shader_parameter(&"reached", _at)
	_ball.global_position = head()
	_next_tap -= delta
	if _next_tap <= 0.0:
		_next_tap += TAP
		_tap()
	passed_height.emit(head().y)
	if _at >= length():
		_running = false
		set_process(false)
		if not stays:
			sink()
		arrived.emit()


func _tap() -> void:
	Sounds.play(self, &"tap", head(), 1.0, 0.0, false)
	var tween := create_tween()
	tween.tween_property(_ball, ^"scale", Vector3.ONE * 1.35, 0.08)
	tween.tween_property(_ball, ^"scale", Vector3.ONE, 0.4)


func _point_at(along: float) -> Vector3:
	if _points.is_empty():
		return Vector3.ZERO
	var i := clampi(_along.bsearch(along), 1, _points.size() - 1)
	return _points[i - 1].lerp(_points[i], clampf((along - _along[i - 1]) / maxf(_along[i] - _along[i - 1], 0.001), 0.0, 1.0))
