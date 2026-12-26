class_name Swing
extends PlantAbility
## A hanging rope to swing on. A straight rod with an angle and a speed, no rope physics: always the same
## long lazy swing, whatever hangs on it.

const PULL := 9.8 / 6.0
const DRAG := 0.05
## Nobody holds it: it comes to rest.
const LOOSE_DRAG := 0.9
## How much swinging your body along helps.
const PUMP := 0.4
const WIDEST := deg_to_rad(70.0)
## Room kept between the hand and a wall.
const ROOM := 0.45

## How far it leans, in radians, and which way: x and z of the lower end.
var lean := Vector2.ZERO
var speed := Vector2.ZERO

var _rest := Basis.IDENTITY
var _head_before := Vector3.INF
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	set_physics_process(false)
	_rest = plant.global_basis
	_ray.collision_mask = 1
	_ray.exclude = [plant.get_rid()]


## The speed you arrive with becomes the swing.
func gripped(player: Player, hand: PlayerHand) -> void:
	var length := maxf(plant.global_position.distance_to(hand.spot), 0.5)
	speed += Vector2(player.velocity.x, player.velocity.z) / length
	_head_before = Vector3.INF
	set_physics_process(true)


func fell_asleep() -> void:
	lean = Vector2.ZERO
	speed = Vector2.ZERO
	plant.global_basis = _rest
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	var player := find_player(self)
	var on := hands_on(player, plant)
	var angle := lean.length()
	if angle > 0.0001:
		speed -= lean / angle * PULL * sin(angle) * delta
	speed -= speed * (LOOSE_DRAG if on.is_empty() else DRAG) * delta
	if on.is_empty():
		_head_before = Vector3.INF
		if angle < 0.004 and speed.length() < 0.004:
			fell_asleep()
			return
	else:
		# Head against hand: that is the body being thrown forward and back.
		var hand := on[0]
		var head := player.head.global_position - hand.spot
		if _head_before != Vector3.INF:
			var pushed := (head - _head_before).limit_length(0.05)
			speed += Vector2(pushed.x, pushed.z) * PUMP
		_head_before = head
		_stop_at_walls(hand.spot, delta)
	lean += speed * delta
	if lean.length() > WIDEST:
		var out := lean.normalized()
		lean = out * WIDEST
		speed -= out * maxf(speed.dot(out), 0.0)
	_show()


func _stop_at_walls(at: Vector3, delta: float) -> void:
	var length := plant.global_position.distance_to(at)
	var way := Vector3(speed.x, 0.0, speed.y) * length
	if way.length() < 0.05:
		return
	_ray.from = at
	_ray.to = at + way * delta + way.normalized() * ROOM
	if not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		speed *= -0.3


func _show() -> void:
	var angle := lean.length()
	if angle < 0.0001:
		plant.global_basis = _rest
		return
	var out := Vector3(lean.x, 0.0, lean.y) / angle
	plant.global_basis = Basis(Vector3.DOWN.cross(out).normalized(), angle) * _rest
