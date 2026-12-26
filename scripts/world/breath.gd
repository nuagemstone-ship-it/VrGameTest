class_name Breath
extends Node3D
## The warm air that rises through the awake cave and out over the farm (GAME_PLAN 2.3).
## Arms wide: up. Relaxed: down slowly. Tucked: dive. It also catches falls softly, and brings back
## whoever drops off the farm's edge.

@export_group("Rise and dive")
@export var rise_speed := 5.0
@export var dive_speed := 9.0
## How fast the wanted speed is reached, m/s2.
@export var response := 12.0
## Hands this far apart are fully tucked, and this much further is fully wide.
@export var tucked := 0.4
@export var span := 0.9
@export_group("Steering")
@export var drift_speed := 1.5
@export var drift_response := 3.0
@export var dead_zone := 0.15
@export var top_drift := 3.0
@export_group("Column")
## The column of air, not the shaft: the walls may have any shape around it.
@export var radius := 2.7
## In the wide hall of layer 2.
@export var wide_radius := 4.5
## Over the flower, above y -0.5.
@export var top_radius := 6.5
## Feet are carried up to here. The finale lifts it to 11.
@export var top := 2.0
## In the root chamber. The finale makes it 8.
@export var root_radius := 2.7
@export_group("Soft catch")
@export var catch_height := 3.0
@export var catch_speed := 3.0
@export_group("Edge of the farm")
@export var edge_radius := 20.0
@export var edge_lift := 6.0
@export var edge_push := 3.0

const OVER_FLOWER := -0.5
## The edge wind carries the feet this high over the farm.
const EDGE_HEIGHT := 3.5
const SPECKS := 60

## 0 asleep, 1 awake. Fades, so nobody is ever dropped at once.
var strength := 0.0
## How fast the specks go, 1 is the usual pace. Below 0 they sink.
var flow := 1.0
var is_awake := false
var bottom := 0.0
## True while the air is carrying the player right now.
var is_carrying := false

var _player: Player
var _outside := false
## Where the edge wind sets the player down.
var _goal := Vector3.ZERO
var _has_goal := false
## Came out of the column in the air: the landing stays soft.
var _set_down := false
## The wind decides velocity.y in this step.
var _sets_y := false
var _specks := MultiMeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _moved := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	add_to_group(&"breath")
	# Before the player's own step, so the speed counts at once.
	process_physics_priority = -10
	_ray.collision_mask = 1
	_make_specks()


## The column goes down to here.
func set_reach(bottom_y: float) -> void:
	bottom = bottom_y
	_paint.set_shader_parameter(&"bottom", bottom)


func set_awake(on: bool) -> void:
	is_awake = on


## True if the air here is rising. Pieces do not fall in it.
func holds(at: Vector3) -> bool:
	return strength > 0.5 and at.y > bottom and at.y < top and Vector2(at.x, at.z).length() < _radius_at(at.y)


## Brightness of the specks: 1 is normal, 2 says that home is up.
func shine(amount: float) -> void:
	_paint.set_shader_parameter(&"shown", amount)


func _radius_at(y: float) -> float:
	if y > OVER_FLOWER:
		return top_radius
	match World.area_of(y):
		&"layer2":
			return wide_radius
		&"root":
			return root_radius
	return radius


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	strength = move_toward(strength, 1.0 if is_awake else 0.0, delta / 1.5)
	if _player != null and _player.is_physics_processing():
		step(_player, delta)


## One step of wind on the player. Call it before the player's own step.
func step(player: Player, delta: float) -> void:
	var was_set := _sets_y
	is_carrying = false
	_sets_y = false
	if player.is_supported():
		_outside = false
		_set_down = false
		return
	var feet := player.global_position
	var away := Vector2(feet.x, feet.z).length()
	if _edge_wind(player, feet, away, delta):
		return
	var speed := player.velocity
	var ground := _height_above_ground(feet)
	if strength > 0.0 and feet.y > bottom - 1.0 and feet.y < top + 1.0 and away < _radius_at(feet.y):
		speed = _carry(player, feet, ground, speed, delta)
		is_carrying = ground > 0.05 or speed.y > 0.1
		_sets_y = is_carrying
		_set_down = true
	elif ground < 0.05:
		_set_down = false
	if _set_down and ground > 0.05:
		# The first step of a catch still gets the player's own gravity on top.
		var pull := 0.0 if was_set else player.feel.weight * delta
		if speed.y - player.feel.weight * delta < -_catch(ground):
			speed.y = pull - _catch(ground)
			_sets_y = true
		if not is_carrying and ground < 1.5:
			# Set down, not dropped sideways: nobody slides over the grass.
			var flat := Vector3(speed.x, 0.0, speed.z).move_toward(Vector3.ZERO, 6.0 * delta)
			speed = Vector3(flat.x, speed.y, flat.z)
	if _sets_y and speed.y == player.velocity.y:
		# The player only leaves out gravity while someone changes velocity.y every step.
		speed.y += 0.0001
	if speed != player.velocity:
		player.velocity = speed


## The speed the column gives.
func _carry(player: Player, feet: Vector3, ground: float, speed: Vector3, delta: float) -> Vector3:
	var hands := player.left_hand.global_position.distance_to(player.right_hand.global_position)
	var spread := clampf((hands - tucked) / span, 0.0, 1.0)
	var wanted := lerpf(-dive_speed, rise_speed, spread)
	# Slows down below the top instead of bobbing around it.
	wanted = minf(wanted, (top - feet.y) * 3.0)
	if ground < 0.05 and wanted <= 0.0:
		return speed
	speed.y = move_toward(speed.y, wanted, response * strength * delta)

	var head := player.head.global_position
	var lean := (player.left_hand.global_position + player.right_hand.global_position) * 0.5 - head
	lean.y = 0.0
	var steer := lean.normalized() * clampf((lean.length() - dead_zone) / 0.3, 0.0, 1.0)
	var fast := drift_speed
	if feet.y > OVER_FLOWER:
		fast = top_drift
		if steer == Vector3.ZERO and wanted > -1.0:
			# Hands are still: go where the eyes go.
			var look := -player.head.global_basis.z
			steer = Vector3(look.x, 0.0, look.z).normalized()
	var push := steer * fast
	# The hall of layer 2 is wider than the hole in its ceiling: lean inwards on the way up to it.
	var ceiling := float(Layout.area(&"layer2").top)
	var out := Vector3(feet.x, 0.0, feet.z)
	if wanted > 0.0 and feet.y < ceiling and feet.y > ceiling - 9.0 and out.length() > radius * 0.8:
		push = push.slide(out.normalized()) - out.normalized() * drift_speed
	var flat := Vector3(speed.x, 0.0, speed.z).move_toward(push, drift_response * strength * delta)
	return Vector3(flat.x, speed.y, flat.z)


## Fastest fall allowed this high above the ground: never more than catch_speed in the last metres,
## and braking no harder than the air pushes before that.
func _catch(ground: float) -> float:
	return sqrt(catch_speed * catch_speed + 2.0 * response * maxf(ground - catch_height, 0.0))


## Metres of air under the feet, up to ten.
func _height_above_ground(feet: Vector3) -> float:
	_ray.from = feet + Vector3.UP * 0.3
	_ray.to = feet + Vector3.DOWN * 10.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return maxf(feet.y - hit.position.y, 0.0) if not hit.is_empty() else 10.0


## Off the edge: up past the rim, then in over the farm to a clear patch of grass.
func _edge_wind(player: Player, feet: Vector3, away: float, delta: float) -> bool:
	if away > edge_radius and feet.y < -4.0:
		_outside = true
		_has_goal = false
	if not _outside:
		return false
	var out := Vector3(feet.x, 0.0, feet.z) / maxf(away, 0.01)
	var wanted := Vector3.UP * edge_lift
	if feet.y > 3.0 and not _has_goal:
		_goal = _clear_grass(feet)
		_has_goal = true
	if _has_goal:
		var way := Vector3(_goal.x - feet.x, 0.0, _goal.z - feet.z)
		wanted = way.limit_length(1.0) * edge_push
		wanted.y = clampf((EDGE_HEIGHT - feet.y) * 2.0, -1.0, 1.0)
		if way.length() < 0.3:
			_outside = false
			_set_down = true
	elif away < edge_radius + 1.5:
		# Clear of the rim on the way up.
		wanted += out * edge_push
	player.velocity = player.velocity.move_toward(wanted, response * 1.5 * delta)
	is_carrying = true
	return true


## The nearest place on the farm with nothing but grass around it and nothing in the way there.
func _clear_grass(feet: Vector3) -> Vector3:
	var from := Vector3(feet.x, EDGE_HEIGHT, feet.z)
	var angle := atan2(feet.z, feet.x)
	for turn in 19:
		# 0, 8, -8, 16, -16 degrees and so on along the rim.
		@warning_ignore("integer_division")
		var aside := deg_to_rad(8.0 * ((turn + 1) / 2) * (1 if turn % 2 == 1 else -1))
		for inwards: float in [edge_radius - 4.0, edge_radius - 5.5, edge_radius - 7.0]:
			var to := Vector3(cos(angle + aside) * inwards, EDGE_HEIGHT, sin(angle + aside) * inwards)
			if _is_free(from, to):
				return to
	return Vector3(cos(angle), 0.0, sin(angle)) * (edge_radius - 4.0)


## Room for a body with its arms out, on the way there and down to the ground.
func _is_free(from: Vector3, to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.8
	var way := PhysicsShapeQueryParameters3D.new()
	way.shape = ball
	way.collision_mask = 1
	way.transform.origin = from + Vector3.UP * 0.5
	way.motion = to - from
	if space.cast_motion(way)[0] < 1.0:
		return false
	_ray.from = to
	_ray.to = to + Vector3.DOWN * 8.0
	var hit := space.intersect_ray(_ray)
	if hit.is_empty() or not _is_soft(hit.collider):
		return false
	way.transform.origin = to + Vector3.UP * 0.5
	way.motion = Vector3.DOWN * maxf(to.y - hit.position.y - 0.7, 0.0)
	if space.cast_motion(way)[0] < 1.0:
		return false
	# Low things on the ground, like a fence.
	way.transform.origin = hit.position
	way.motion = Vector3.ZERO
	return space.intersect_shape(way, 8).all(func(near: Dictionary) -> bool: return _is_soft(near.collider))


static func _is_soft(thing: Object) -> bool:
	return thing is not Plant and thing.get_meta(&"surface", &"") == &"plant"


# --- What you see ---

func _process(delta: float) -> void:
	_moved += flow * 2.2 * delta
	_specks.visible = strength > 0.01 or flow < 0.0
	_paint.set_shader_parameter(&"moved", _moved)
	_paint.set_shader_parameter(&"top", top)


func _make_specks() -> void:
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_custom_data = true
	crowd.mesh = card
	crowd.instance_count = SPECKS
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in SPECKS:
		crowd.set_instance_transform(i, Transform3D.IDENTITY)
		crowd.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_paint.shader = load("res://scenes/world/specks.gdshader")
	var hall := Layout.area(&"layer2")
	_paint.set_shader_parameter(&"wide", Vector2(hall.top, hall.bottom))
	_paint.set_shader_parameter(&"radius", Vector2(radius, wide_radius))
	shine(1.0)
	_specks.multimesh = crowd
	_specks.material_override = _paint
	_specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves them, so the usual box is wrong.
	_specks.extra_cull_margin = 16000.0
	add_child(_specks)
