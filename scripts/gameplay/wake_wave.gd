class_name WakeWave
extends Node3D
## The cave waking up: a bright front spreads from one point and colour stays behind it.
## The look is in shaders/toon.gdshaderinc. This moves the front and tells things it has passed.
## One WakeWave per cave layer. Only one wave travels at a time.

signal passed(node: Node3D)
signal finished

const REACT_GROUP := &"wake_react"

## Matches `sleeps` on the materials of this layer.
@export_range(0, 30) var layer := 0

static var _awake := 0

var _origin := Vector3.ZERO
var _speed := 0.0
var _radius := 0.0
var _max_radius := 0.0
var _waiting: Array[Node3D] = []


func _ready() -> void:
	set_process(false)


func is_awake() -> bool:
	return (_awake >> layer) & 1 == 1


## Starts the wave. Nodes in the group `wake_react` are reported through `passed` as the front
## reaches them. Give a node the meta `wake_layer` if it must only answer to one layer.
func play(origin: Vector3, speed: float, max_radius: float, color: Color) -> void:
	_origin = origin
	_speed = maxf(speed, 0.01)
	_radius = 0.0
	_max_radius = max_radius
	_waiting.clear()
	for node in get_tree().get_nodes_in_group(REACT_GROUP):
		if node is Node3D and node.global_position.distance_to(origin) <= max_radius \
				and node.get_meta(&"wake_layer", layer) == layer:
			_waiting.append(node)
	# Nearest last, so the next one to reach is always at the end.
	_waiting.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(origin) > b.global_position.distance_squared_to(origin))
	_mark_awake(false)
	RenderingServer.global_shader_parameter_set(&"wake_radius", 0.0)
	RenderingServer.global_shader_parameter_set(&"wake_origin", origin)
	RenderingServer.global_shader_parameter_set(&"wake_color", color)
	RenderingServer.global_shader_parameter_set(&"wake_layer", layer)
	set_process(true)


## Everything in this layer is awake at once, without a wave. For loading a save.
func set_awake() -> void:
	set_process(false)
	_waiting.clear()
	_mark_awake(true)


func set_asleep() -> void:
	set_process(false)
	_waiting.clear()
	RenderingServer.global_shader_parameter_set(&"wake_radius", 0.0)
	_mark_awake(false)


func _process(delta: float) -> void:
	_radius += _speed * delta
	RenderingServer.global_shader_parameter_set(&"wake_radius", _radius)
	while not _waiting.is_empty():
		var node := _waiting[-1]
		if is_instance_valid(node):
			if node.global_position.distance_to(_origin) > _radius:
				break
			_waiting.pop_back()
			passed.emit(node)
		else:
			_waiting.pop_back()
	# A little further, so the bright front has left the last surfaces too.
	if _radius >= _max_radius + 1.5:
		set_awake()
		finished.emit()


func _mark_awake(yes: bool) -> void:
	_awake = (_awake | (1 << layer)) if yes else (_awake & ~(1 << layer))
	RenderingServer.global_shader_parameter_set(&"wake_awake", _awake)
