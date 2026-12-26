class_name Knife
extends Holdable
## Cuts whatever its edge sweeps through. The plane comes from the path the edge
## really travelled, so the cut runs exactly where the swing went.

signal cut_made(width: float)
## Pulled out of the mushroom it stood in.
signal pulled_out

## What the edge can cut.
const PLANTS := 16
const PIECES := 2
## Rays along the path of the edge, spread from handle to tip.
const PATH_RAYS := 6
const PATH_STEPS := 3

const MODEL := "res://assets/models/knife.glb"
const TRAIL_STEPS := 9
## How long the light of a glowbulb stays on the blade, and how far it reaches.
const LIGHT_SECONDS := 60.0
const LIGHT_FADE := 5.0
const LIGHT_REACH := 6.0
const LIGHT_POWER := 1.4
## How near the handle a hand must be to pull it out of a mushroom, and how deep it stands in it.
const PULL_REACH := 0.25
const HANDLE := Vector3(0.0, 0.0, 0.04)
const DEEP := 0.075

## Leave empty for the game's knife.
@export var model: PackedScene
## The sharp edge, in the knife's own space, and the way it faces.
## It reaches further than the steel, as far as the trail of light behind it shows.
@export var edge_start := Vector3(0.0, -0.032, -0.04)
@export var edge_end := Vector3(0.0, -0.036, -0.49)
@export var edge_facing := Vector3.DOWN
## Slowest swing that still cuts, in metres per second.
@export var min_speed := 1.1
## How squarely the edge must lead. 1 is dead straight, 0 allows a slap with the flat.
@export_range(0.0, 1.0) var min_lead := 0.55

static var _swings := 0
static var _lit: Knife

var _swing := 0
var _path: Array[PackedVector3Array] = []
var _hand: PlayerHand
var _query := PhysicsShapeQueryParameters3D.new()
var _box := BoxShape3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _bounced := 0
## The plant it stands in at the start of a game, or null.
var _host: Plant
var _shimmer := 0.0
var _trail := MeshInstance3D.new()
var _trail_paint := ShaderMaterial.new()
var _trail_edges: Array[PackedVector3Array] = []
var _light_left := 0.0
var _lamp := OmniLight3D.new()
var _coat := MeshInstance3D.new()
var _coat_paint := StandardMaterial3D.new()


func _ready() -> void:
	_query.shape = _box
	_query.collision_mask = PIECES
	_ray.collision_mask = PLANTS
	var visual: Node3D
	if model == null and ResourceLoader.exists(MODEL):
		model = load(MODEL)
	if model != null:
		visual = model.instantiate()
	else:
		visual = MeshInstance3D.new()
		visual.mesh = Placeholder.knife()
	add_child(visual)
	ToonLook.apply(visual)
	_trail.mesh = ImmediateMesh.new()
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_paint.shader = preload("res://shaders/trail.gdshader")
	add_child(_trail)
	_trail.global_transform = Transform3D.IDENTITY
	_make_light(visual)
	set_physics_process(is_standing())


## The knife that shines now, or null.
static func lit() -> Knife:
	return _lit if is_instance_valid(_lit) and _lit.is_lit() else null


## Stands in a plant with the handle towards a point, until a hand pulls it out.
func stand_in(plant: Plant, towards: Vector3) -> void:
	_host = plant
	var way := towards - plant.global_position
	way.y = 0.0
	way = way.normalized()
	var top := plant.global_transform * Vector3(0.0, plant.kind.bounds.end.y, 0.0)
	# Leaning back to the hand, with the edge away from it.
	var up := (Vector3.UP + way * 0.7).normalized()
	var side := up.cross(way).normalized()
	global_transform = Transform3D(Basis(side, up.cross(side), up), top + way * 0.12 + up * (0.222 - DEEP))
	var player := _player()
	if player != null:
		player.remove_holdable(self)
	set_physics_process(true)


## The player moves everything that lives on it. Not while it stands somewhere else.
func follow(holster_place: Transform3D, delta: float) -> void:
	if not is_standing():
		super(holster_place, delta)


func is_standing() -> bool:
	return is_instance_valid(_host)


## Goes to its holster, as if it had been pulled out before.
func set_free() -> void:
	if not is_standing():
		return
	_host = null
	_coat.visible = false
	_lamp.visible = false
	set_physics_process(false)
	_join()


func _physics_process(_delta: float) -> void:
	var player := _player()
	if not is_standing() or player == null:
		return
	# Until now it wanted to live on the chest.
	player.remove_holdable(self)
	for by: PlayerHand in player.hands:
		if by.held == null and by.wants_to_take() and by.global_position.distance_to(global_transform * HANDLE) < PULL_REACH:
			by.use_squeeze()
			_pull_out(by)
			return


## The cut it leaves takes the front of the cap off.
func _pull_out(by: PlayerHand) -> void:
	var plant := _host
	var plane := Plane((global_basis.y + Vector3.UP * 0.5).normalized(), plant.global_transform * Vector3(0.0, plant.kind.bounds.end.y * 0.72, 0.0))
	set_free()
	take(by)
	by.pulse(0.8, 0.08)
	_swings += 1
	plant.cut(plane, by.velocity.limit_length(3.0) + Vector3.UP * 1.5, _swings, self)
	pulled_out.emit()


## One soft glint.
func glint() -> void:
	_shimmer = 1.0


func is_lit() -> bool:
	return _light_left > 0.0


## Coats the blade with light for a minute.
func light_up(color: Color) -> void:
	if not is_lit():
		Sounds.play(self, &"bell", global_position, 0.75, -4.0)
	_light_left = LIGHT_SECONDS
	_lit = self
	_lamp.light_color = color
	_coat_paint.albedo_color = color.lightened(0.35)
	_lamp.visible = true
	_coat.visible = true


func _process(delta: float) -> void:
	if is_standing():
		# The brightest thing in view, breathing slowly.
		_shimmer = maxf(_shimmer - delta * 0.7, 0.0)
		_coat_paint.albedo_color = Color("#fff6d8")
		_coat.transparency = 1.0 - clampf(0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.0025) + _shimmer, 0.0, 1.0)
		_coat.visible = true
		_lamp.light_color = Color("#fff1c4")
		_lamp.light_energy = 1.0 - _coat.transparency + _shimmer
		_lamp.visible = true
		return
	if not is_lit():
		return
	_light_left = maxf(_light_left - delta, 0.0)
	var left := minf(_light_left / LIGHT_FADE, 1.0)
	_lamp.light_energy = LIGHT_POWER * left
	_coat.transparency = 1.0 - left
	_lamp.visible = is_lit()
	_coat.visible = is_lit()


func _make_light(visual: Node3D) -> void:
	_lamp.omni_range = LIGHT_REACH
	_lamp.position = Vector3(0.0, 0.0, -0.15)
	_lamp.visible = false
	add_child(_lamp)
	# A thin skin over the steel.
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var meshes: Array[Node] = [visual] if visual is MeshInstance3D else visual.find_children("*", "MeshInstance3D", true, false)
	for node: MeshInstance3D in meshes:
		var arrays := node.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, order.size(), 3):
			if maxf(points[order[i]].z, maxf(points[order[i + 1]].z, points[order[i + 2]].z)) < -0.062:
				for k in 3:
					skin.add_vertex(points[order[i + k]] + normals[order[i + k]] * 0.0015)
	_coat.mesh = skin.commit()
	_coat_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_coat.material_override = _coat_paint
	_coat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coat.visible = false
	add_child(_coat)


func _on_taken(hand_now: PlayerHand) -> void:
	_hand = hand_now
	_path.clear()
	_swing = 0


func _on_stowed() -> void:
	_hand = null
	_path.clear()
	_trail_edges.clear()
	(_trail.mesh as ImmediateMesh).clear_surfaces()


func _on_held(hand_now: PlayerHand, delta: float) -> void:
	_hand = hand_now
	var now := PackedVector3Array([global_transform * edge_start, global_transform * edge_end])
	if _path.is_empty():
		_path.append(now)
		return
	var before := _path[-1]
	var along := (now[1] - now[0]).normalized()
	var move := ((now[0] - before[0]) + (now[1] - before[1])) * 0.5
	if move.length() > 1.0:
		# Teleported, not swung.
		_path = [now]
		_swing = 0
		return
	var velocity := (move - along * move.dot(along)) / delta
	var speed := velocity.dot((global_basis * edge_facing).normalized())
	_draw_trail(now, speed)
	if speed < min_speed * (1.0 if _swing == 0 else 0.6) or speed < velocity.length() * min_lead:
		_path = [now]
		_swing = 0
		return
	if _swing == 0:
		_swings += 1
		_swing = _swings
	var from := _path[0]
	_path.append(now)
	if _path.size() > PATH_STEPS:
		_path.pop_front()
	# The sheet between an earlier edge and this one. Its diagonals give the plane.
	var normal := (now[1] - from[0]).cross(from[1] - now[0]).normalized()
	if normal == Vector3.ZERO:
		return
	var center := (now[0] + now[1]) * 0.5
	_strike(Plane(normal, center), velocity, along, before, now)


func _strike(plane: Plane, velocity: Vector3, along: Vector3, before: PackedVector3Array, now: PackedVector3Array) -> void:
	var forward := velocity.normalized()
	var travel := ((now[0] + now[1]) - (before[0] + before[1])).length() * 0.5
	_box.size = Vector3(travel + 0.01, 0.008, now[0].distance_to(now[1]))
	_query.transform = Transform3D(Basis(forward, along.cross(forward), along), (now[0] + now[1] + before[0] + before[1]) * 0.25)
	var targets := _plants_on_path(before, now)
	for hit in get_world_3d().direct_space_state.intersect_shape(_query, 16):
		targets.append(hit.collider)
	for target in targets:
		if target.has_method(&"cut") and target.cut(plane, velocity, _swing, self):
			# Felt the moment the edge touches, before the cut itself is worked out.
			_pulse(0.55, 0.025)


## Plant colliders are hollow skins, and a thin box can slip through a skin unseen.
## Rays along the edge and along its path always meet the skin they cross.
func _plants_on_path(before: PackedVector3Array, now: PackedVector3Array) -> Array[Object]:
	var found: Array[Object] = []
	var skip: Array[RID] = []
	_cast(now[0], now[1], found, skip)
	for i in PATH_RAYS:
		var t := float(i) / (PATH_RAYS - 1)
		_cast(before[0].lerp(before[1], t), now[0].lerp(now[1], t), found, skip)
	return found


func _cast(from: Vector3, to: Vector3, found: Array[Object], skip: Array[RID]) -> void:
	_ray.from = from
	_ray.to = to
	while true:
		_ray.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if hit.is_empty():
			return
		found.append(hit.collider)
		skip.append(hit.rid)


## A stroke too slow for a hard plant.
func bounce_off(swing: int) -> void:
	if swing == _bounced:
		return
	_bounced = swing
	_pulse(1.0, 0.09)
	Sounds.play(self, &"ting", global_transform * edge_start)


## Something that does not want to be cut yet.
func knock() -> void:
	_pulse(0.35, 0.05)


## A thin sheet of light behind the edge, only while it moves fast enough to cut.
func _draw_trail(now: PackedVector3Array, speed: float) -> void:
	if speed > min_speed:
		_trail_edges.append(now)
		if _trail_edges.size() > TRAIL_STEPS:
			_trail_edges.pop_front()
	else:
		_trail_edges = _trail_edges.slice(2)
	var sheet := _trail.mesh as ImmediateMesh
	sheet.clear_surfaces()
	if _trail_edges.size() < 2:
		return
	sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _trail_paint)
	for i in _trail_edges.size():
		var age := float(i) / (_trail_edges.size() - 1)
		for end in 2:
			sheet.surface_set_uv(Vector2(age, end))
			sheet.surface_add_vertex(_trail_edges[i][end])
	sheet.surface_end()


## Called when a cut is finished. Wide cuts kick harder.
func cut_through(width: float) -> void:
	_pulse(clampf(0.45 + width * 3.0, 0.5, 1.0), clampf(0.03 + width * 0.25, 0.04, 0.1))
	cut_made.emit(width)


func _pulse(strength: float, seconds: float) -> void:
	if _hand != null:
		_hand.pulse(strength, seconds)
