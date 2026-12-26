class_name Heart
extends Node3D
## The glowing ball that wakes a layer. Hold a hand to it: it warms, beats in the palm, and when it is
## full `filled` is sent. Goes as a child on the ball that World makes.

## Which hand did it. Null without a player.
signal filled(hand: Node3D)

enum State { DARK, READY, FULL, AWAKE }

## A hand this close to the surface warms it.
const NEAR := 0.35
const HOLD_SECONDS := 1.2

## Of the thing that is held.
var radius := 0.3
var state := State.DARK
var color := Color.WHITE
var warmth := 0.0
## Fades the light of the heart itself, while a wave gathers.
var strength := 1.0

var _paint := StandardMaterial3D.new()
var _ball: MeshInstance3D
var _light := OmniLight3D.new()
var _swell := 0.0
var _hand: Node3D


func _ready() -> void:
	_ball = get_parent() as MeshInstance3D
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.disable_fog = true
	_light.omni_range = 5.0
	_light.light_specular = 0.0
	_light.light_color = color
	add_child(_light)
	if _ball != null:
		_ball.material_override = _paint
	_show()


func set_state(to: State) -> void:
	state = to
	warmth = 1.0 if to >= State.FULL else 0.0
	_show()


## One heartbeat.
func beat() -> void:
	_swell = 1.0
	if state == State.READY and _hand != null and _hand.has_method(&"pulse"):
		_hand.call(&"pulse", 0.3, 0.08)


func _process(delta: float) -> void:
	_swell = move_toward(_swell, 0.0, delta * 2.2)
	if state == State.READY:
		_hand = _touching()
		warmth = clampf(warmth + (delta / HOLD_SECONDS if _hand != null else -delta / HOLD_SECONDS * 0.5), 0.0, 1.0)
		if warmth >= 1.0:
			state = State.FULL
			filled.emit(_hand)
	_show()


func _touching() -> Node3D:
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null:
		return null
	var best: Node3D = null
	for side: StringName in [&"left_hand", &"right_hand"]:
		var hand := player.get(side) as Node3D
		if hand != null and _away(hand) < radius + NEAR and (best == null or _away(hand) < _away(best)):
			best = hand
	return best


func _away(hand: Node3D) -> float:
	return hand.global_position.distance_to(global_position)


func _show() -> void:
	var bright: float = {State.DARK: 0.08, State.READY: 0.38 + 0.2 * _swell, State.FULL: 1.0, State.AWAKE: 0.9}[state]
	bright = lerpf(bright, 1.0, warmth) * strength
	_paint.albedo_color = color.lightened(0.45 * bright) * maxf(bright, 0.05)
	_light.light_energy = bright * 1.4
	_light.visible = state == State.READY or state == State.FULL
	if _ball != null:
		_ball.scale = Vector3.ONE * (1.0 + 0.05 * _swell + 0.12 * warmth * float(state == State.READY))
