class_name FarmSky
extends Node3D
## Sky, sun and air of the whole game. The farm is the progress bar (GAME_PLAN section 5).
## It also fades the daylight out and the cave's own dim air in as the player goes down.
## The blueprint calls this Sky, but Godot already has a class with that name.

## The rows of the plan's table.
enum { START, SEED_BED, WAVE_1, BED_1, BED_2, WAVE_2_BED_3, BED_4, WAVE_3_BED_5, BED_6, FINALE }

const SUN_HIGH := 50.0
const SUN_LOW := 12.0
const STAGES: Array[Dictionary] = [
	{"top": Color("#a9b9c4"), "horizon": Color("#d9d4c7"), "energy": 0.6, "sun": Color("#fff1dc"), "green": 0.0},
	{},
	{"top": Color("#7fc4e8"), "green": 9.0},
	{"sails": 1.0},
	{"top": Color("#4fb4f0"), "horizon": Color("#ffe9b8"), "energy": 0.9, "green": 23.0},
	{},
	{"top": Color("#3f9cf0"), "energy": 1.0, "trees": 1.15},
	{"horizon": Color("#ffc98a"), "sun": Color("#ffd896")},
	{"top": Color("#3b6fd6"), "horizon": Color("#ff9f6b")},
	{"top": Color("#2a2f7a"), "horizon": Color("#ff8a5c"), "energy": 0.8, "sun": Color("#ffb27a"), "high": SUN_LOW, "stars": 1.0, "glow": 1.6, "air": 1.5},
]
## The plan gives no colours for the night that the tree brings.
const NIGHT := {"top": Color("#10143f"), "horizon": Color("#3b3f91"), "energy": 0.35, "sun": Color("#a9c2ff"), "high": 38.0, "stars": 1.0, "glow": 1.6}

## Air of each cave area, asleep and awake: ambient colour and strength, then fog colour.
const CAVE_ASLEEP := {"air": Color("#5a6b8c"), "strength": 0.6, "fog": Color("#0b0f1c"), "fill": Color("#cfe0ff")}
const CAVE_AWAKE: Dictionary[StringName, Dictionary] = {
	&"layer1": {"air": Color("#a78ac0"), "strength": 0.7, "fog": Color("#7a2f3c"), "fill": Color("#ffe9cf")},
	&"layer2": {"air": Color("#8fa4d8"), "strength": 0.7, "fog": Color("#0c4a5c"), "fill": Color("#dcfff4")},
	&"layer3": {"air": Color("#8f8ad8"), "strength": 0.7, "fog": Color("#1d1450"), "fill": Color("#dfe6ff")},
	&"root": {"air": Color("#b08cc0"), "strength": 0.7, "fog": Color("#4a1f3a"), "fill": Color("#ffe6cf")},
}
## Fog in the cave: where it starts and where it is thickest, asleep and awake. Metres.
const FOG_ASLEEP := Vector2(5.0, 34.0)
const FOG_AWAKE := Vector2(14.0, 95.0)

## Strength of the sun for energy 1.0 in the plan.
@export var sun_strength := 1.0
@export var sky_light := 0.5
## The even light in the cave that gives every stone a lit and a shaded side. It has no shadows.
@export var fill_strength := 0.75

var stage := 0
var is_night := false

var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var environment := Environment.new()

var _look := {}
var _from := {}
var _to := {}
var _time := 0.0
var _seconds := 0.0
var _closing := false
var _air := {}
var _world: World
var _dome := MeshInstance3D.new()
var _stars := MeshInstance3D.new()
var _clouds := MultiMeshInstance3D.new()
var _haze := MeshInstance3D.new()
var _dome_paint := ShaderMaterial.new()
var _star_paint := ShaderMaterial.new()
var _cloud_paint := ShaderMaterial.new()
var _haze_paint := StandardMaterial3D.new()


func _ready() -> void:
	add_to_group(&"sky")
	_look = _of_stage(0)
	_to = _look
	_make_sun()
	_make_dome()
	_make_stars()
	_make_clouds()
	_air = {"air": _look.horizon, "strength": sky_light, "fog": _look.horizon, "thick": 0.0, "near": 40.0, "far": 200.0, "day": 1.0, "fill": Color.WHITE}
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_sky_affect = 0.0
	environment.fog_depth_curve = 1.0
	var holder := WorldEnvironment.new()
	holder.environment = environment
	add_child(holder)
	_show()


## Moves the farm to a row of the plan's table. Earlier rows are always included.
func set_stage(new_stage: int, seconds: float) -> void:
	var before := stage
	stage = clampi(new_stage, 0, STAGES.size() - 1)
	# In the finale the dusk closes over the sky from the horizon up.
	_go(seconds, stage == FINALE and before != FINALE and not is_night)


## Day into night and back, from the tree.
func set_night(on: bool, seconds := 3.0) -> void:
	is_night = on
	_go(seconds, false)


func _go(seconds: float, closing: bool) -> void:
	_from = _look
	_to = _of_stage(stage)
	if is_night:
		_to.merge(NIGHT, true)
	_time = 0.0
	_seconds = seconds
	_closing = closing
	if _find_world() and _world.sails != null:
		_world.sails.spin(_to.sails, maxf(seconds, 0.001))
	if seconds <= 0.0:
		_look = _to
		_show()
		_grow_trees()


static func _of_stage(number: int) -> Dictionary:
	var out := {"high": SUN_HIGH, "stars": 0.0, "glow": 0.5, "air": 1.0, "trees": 1.0, "sails": 0.0}
	for i in number + 1:
		out.merge(STAGES[i], true)
	return out


func _process(delta: float) -> void:
	if _time < _seconds:
		_time = minf(_time + delta, _seconds)
		var t := smoothstep(0.0, 1.0, _time / _seconds)
		_look = {}
		for key: String in _to:
			_look[key] = lerp(_from[key], _to[key], t)
		if _closing:
			_look.top = _to.top
			_look.horizon = _to.horizon
			_dome_paint.set_shader_parameter(&"closed", _time / _seconds)
		_show()
		if _time == _seconds:
			_grow_trees()
	_breathe(delta)


# --- Air: daylight above, the cave's own below ---

func _breathe(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var y := camera.global_position.y
	var day := smoothstep(-11.0, -1.5, y)
	var awake := 0.0
	var below: StringName = &"layer1"
	if _find_world():
		below = _world.here if _world.here != &"farm" else &"layer1"
		awake = _world.awake(below)
	var bright: Dictionary = CAVE_AWAKE[below]
	var goal := {
		"air": CAVE_ASLEEP.air.lerp(bright.air, awake).lerp(_look.horizon.lerp(_look.top, 0.35), day),
		"strength": lerpf(lerpf(CAVE_ASLEEP.strength, bright.strength, awake), sky_light * _look.air, day),
		"fog": CAVE_ASLEEP.fog.lerp(bright.fog, awake),
		"thick": 1.0 - day,
		"near": lerpf(FOG_ASLEEP.x, FOG_AWAKE.x, awake),
		"far": lerpf(FOG_ASLEEP.y, FOG_AWAKE.y, awake),
		"day": day,
		"fill": CAVE_ASLEEP.fill.lerp(bright.fill, awake),
	}
	# Never a jump, however fast the player falls through a border.
	var soft := 1.0 - exp(-3.0 * delta)
	for key: String in goal:
		_air[key] = lerp(_air[key], goal[key], soft)
	environment.ambient_light_color = _air.air
	environment.ambient_light_energy = _air.strength
	environment.fog_light_color = _air.fog
	environment.fog_density = _air.thick
	environment.fog_depth_begin = _air.near
	environment.fog_depth_end = _air.far
	sun.light_energy = sun_strength * _look.energy * _air.day
	sun.visible = _air.day > 0.01
	fill.light_color = _air.fill
	# Down there it also lights the hands and pieces, which the sun does up here.
	fill.light_cull_mask = 2 if _air.day > 0.5 else 3
	_clouds.visible = y > -13.0
	# Only seen from outside, over the edge or falling off it.
	_haze.visible = Vector2(camera.global_position.x, camera.global_position.z).length() > 14.0
	_clouds.rotation.y += delta * 0.003


## Jumps to the right air at once, after a teleport or for a picture.
func settle() -> void:
	_breathe(100.0)


func _show() -> void:
	var high := deg_to_rad(_look.high)
	var to_sun := Vector3(cos(high) * sqrt(0.5), sin(high), cos(high) * sqrt(0.5))
	sun.basis = Basis.looking_at(-to_sun)
	sun.light_color = _look.sun
	_dome_paint.set_shader_parameter(&"top", _look.top)
	_dome_paint.set_shader_parameter(&"horizon", _look.horizon)
	_dome_paint.set_shader_parameter(&"sun_way", to_sun)
	_dome_paint.set_shader_parameter(&"sun_color", (_look.sun as Color).lerp(Color.WHITE, 0.4))
	if _closing:
		_dome_paint.set_shader_parameter(&"old_top", _from.top)
		_dome_paint.set_shader_parameter(&"old_horizon", _from.horizon)
	else:
		_dome_paint.set_shader_parameter(&"closed", 1.0)
	_star_paint.set_shader_parameter(&"shown", _look.stars)
	_stars.visible = _look.stars > 0.01
	_cloud_paint.set_shader_parameter(&"sun_way", to_sun)
	_cloud_paint.set_shader_parameter(&"light_color", (_look.horizon as Color).lerp(Color.WHITE, 0.75 - 0.6 * _look.stars))
	_cloud_paint.set_shader_parameter(&"shade_color", (_look.horizon as Color).lerp(_look.top, 0.4))
	_haze_paint.albedo_color = _look.horizon
	if _find_world() and _world.has_area(&"farm"):
		for paint in _world.paints(&"farm"):
			paint.set_shader_parameter(&"green_radius", _look.green)
			paint.set_shader_parameter(&"marked_glow", _look.glow)
		for tree in _world.trees:
			var visual: Node3D = tree.get_node("Visual")
			visual.scale = tree.get_meta(&"tree") * _look.trees


## The solid shape follows once the trees have their new size.
func _grow_trees() -> void:
	if not _find_world():
		return
	for tree in _world.trees:
		_world.resize_tree(tree, _look.trees)


func _find_world() -> bool:
	if _world == null and is_inside_tree():
		_world = get_tree().get_first_node_in_group(&"world")
		if _world != null:
			_world.area_built.connect(func(area: StringName) -> void:
				if area == &"farm":
					_show()
					_grow_trees()
					_world.sails.spin(_to.sails, 0.0))
	return _world != null


# --- Making the parts ---

func _make_sun() -> void:
	sun.shadow_enabled = true
	sun.light_specular = 0.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	# The cave is on layer 2: the sun has no shadow that deep, so it must not light it.
	sun.light_cull_mask = 1
	add_child(sun)
	fill.rotation_degrees = Vector3(-50, 150, 0)
	fill.light_energy = fill_strength
	fill.light_specular = 0.0
	add_child(fill)


func _make_dome() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 32
	ball.rings = 16
	_dome.mesh = ball
	_dome_paint.shader = load("res://scenes/world/sky_dome.gdshader")
	_dome_paint.render_priority = -100
	_add_far(_dome, _dome_paint)
	# Hides everything under the island when you look over the edge.
	var ring := SurfaceTool.new()
	ring.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := Vector3(cos(TAU * i / 48), 0, sin(TAU * i / 48))
		var b := Vector3(cos(TAU * (i + 1) / 48), 0, sin(TAU * (i + 1) / 48))
		for p: Vector3 in [Vector3.ZERO, a * 400, b * 400]:
			ring.add_vertex(p)
	_haze.mesh = ring.commit()
	_haze_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_haze_paint.disable_fog = true
	_haze_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_haze.position.y = -12.0
	_add_far(_haze, _haze_paint)


func _make_stars() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 130:
		var high := asin(rng.randf_range(0.06, 1.0))
		var way := Vector3.BACK.rotated(Vector3.RIGHT, -high).rotated(Vector3.UP, rng.randf() * TAU)
		var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := side.cross(way)
		var size := 0.028 if i % 9 == 0 else rng.randf_range(0.009, 0.017)
		st.set_color(Color([Color("#fff4d0"), Color("#d9e6ff"), Color("#ffd0e6")][i % 3], rng.randf()))
		for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(uv)
			st.add_vertex(way + side * (uv.x - 0.5) * 2.0 * size + up * (uv.y - 0.5) * 2.0 * size)
	_stars.mesh = st.commit()
	_star_paint.shader = load("res://scenes/world/stars.gdshader")
	_star_paint.render_priority = -99
	_add_far(_stars, _star_paint)


## Clouds placed by hand: angle in degrees, distance, height, size.
const CLOUDS: Array[Vector4] = [
	Vector4(20, 95, 26, 9), Vector4(62, 120, 38, 12), Vector4(105, 90, 18, 8), Vector4(150, 130, 33, 13), Vector4(196, 100, 24, 10),
	Vector4(238, 125, 44, 12), Vector4(275, 88, 20, 8), Vector4(318, 115, 30, 11), Vector4(345, 140, 50, 13),
	Vector4(0, 60, -13, 12), Vector4(33, 72, -12, 14), Vector4(70, 58, -14, 12), Vector4(104, 75, -12, 15), Vector4(142, 60, -13, 12),
	Vector4(178, 70, -12, 14), Vector4(214, 58, -14, 12), Vector4(250, 74, -12, 15), Vector4(288, 61, -13, 12), Vector4(324, 70, -12, 14),
	Vector4(16, 120, -10, 22), Vector4(88, 125, -10, 24), Vector4(160, 120, -10, 22), Vector4(232, 125, -10, 24), Vector4(304, 120, -10, 22),
]
## One cloud: x, y, z and size of each ball.
const PUFFS: Array[Vector4] = [Vector4(0, 0, 0, 1), Vector4(0.95, -0.12, 0.1, 0.72), Vector4(-1.0, -0.15, 0.05, 0.78), Vector4(0.4, 0.42, -0.1, 0.62), Vector4(1.65, -0.28, 0, 0.45), Vector4(-1.75, -0.3, 0.1, 0.42)]


func _make_clouds() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 5
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = ball
	crowd.instance_count = CLOUDS.size() * PUFFS.size()
	for i in CLOUDS.size():
		var c := CLOUDS[i]
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(-c.x + 90.0 + 25.0 * sin(i * 2.4))), Vector3(cos(deg_to_rad(c.x)) * c.y, c.z, sin(deg_to_rad(c.x)) * c.y))
		for k in PUFFS.size():
			var p := PUFFS[k]
			var size := Vector3(1.0, 0.62, 1.0) * p.w * c.w
			crowd.set_instance_transform(i * PUFFS.size() + k, place * Transform3D(Basis.from_scale(size), Vector3(p.x, p.y, p.z) * c.w))
	_clouds.multimesh = crowd
	_cloud_paint.shader = load("res://scenes/world/cloud.gdshader")
	_clouds.material_override = _cloud_paint
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_clouds)


func _add_far(node: MeshInstance3D, material: Material) -> void:
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 16000.0
	add_child(node)
