class_name Snap
extends PlantAbility
## A heavy coil on a stretched stem. Cut the coil off and the stem snaps up, with whoever holds it.
## The coil grows back up there and sinks down again. While it sleeps it is a bud at the anchor.

const RISE := 4.6
const SECONDS := 0.8
## This part of the time it gets faster, the rest slower.
const FASTER := 0.7
const SINK_SECONDS := 4.0
const THICK := 0.04
## Hands come off this far before the anchor, so nobody is pulled into the rock.
const LET_GO := 0.15

## How far the coil is above its lowest place.
var height := 0.0

var _stem := Stem.new()
var _low := Vector3.ZERO
var _from := 0.0
var _to := 0.0
var _time := 0.0
var _seconds := 0.0
var _snapping := false


## Solid and cuttable. Cutting it drops the whole coil.
class Stem:
	extends StaticBody3D

	var plant: Plant
	var tube := MeshInstance3D.new()
	var solid := CollisionShape3D.new()

	func cut(_plane: Plane, velocity: Vector3, swing: int, knife: Knife = null) -> bool:
		return plant.cut(Plane(plant.global_basis.y.normalized(), plant.global_position), velocity, swing, knife)


func _ready() -> void:
	set_physics_process(false)
	_low = plant.global_position
	_stem.plant = plant
	_stem.top_level = true
	_stem.collision_layer = 1 | 16
	_stem.collision_mask = 0
	var round := CylinderMesh.new()
	round.top_radius = THICK * 0.8
	round.bottom_radius = THICK
	round.height = 1.0
	round.radial_segments = 10
	round.rings = 1
	round.cap_top = false
	round.cap_bottom = false
	_stem.tube.mesh = round
	var paint: ShaderMaterial = ToonLook.paint().duplicate()
	paint.set_shader_parameter(&"albedo", _root_color())
	paint.set_shader_parameter(&"sleeps", plant.kind.sleeps)
	_stem.tube.material_override = paint
	_stem.solid.shape = CapsuleShape3D.new()
	(_stem.solid.shape as CapsuleShape3D).radius = THICK
	_stem.add_child(_stem.tube)
	_stem.add_child(_stem.solid)
	add_child(_stem)
	_place(0.0)


## The stem goes on in the colour the model has where it hangs.
func _root_color() -> Color:
	var data := plant.kind.data
	var best := 0
	for i in data.positions.size():
		if data.colors[i].a > 0.5 and data.positions[i].length() < data.positions[best].length():
			best = i
	return Color(data.colors[best], 1.0)


func fell_asleep() -> void:
	_go(RISE, 0.0)


func woke(seconds: float) -> void:
	_go(0.0, seconds * 1.4)


func grew_back() -> void:
	_go(0.0, SINK_SECONDS)


func was_cut(_job: PieceManager.Job, _velocity: Vector3, _swing: int, _knife: Knife) -> void:
	if height >= RISE - 0.01 or _snapping:
		return
	Sounds.play(plant, &"boing", plant.global_position, 0.7)
	for hand in hands_on(find_player(self), _stem):
		hand.pulse(1.0, 0.15)
	_go(RISE, SECONDS * (RISE - height) / RISE)
	_snapping = true


func _go(to: float, seconds: float) -> void:
	_snapping = false
	_from = height
	_to = to
	_time = 0.0
	_seconds = seconds
	set_physics_process(seconds > 0.0)
	if seconds <= 0.0:
		_place(to)


func _physics_process(delta: float) -> void:
	_time = minf(_time + delta, _seconds)
	var t := _time / _seconds
	_place(lerpf(_from, _to, snapped_way(t) if _snapping else smoothstep(0.0, 1.0, t)))
	if _snapping:
		var player := find_player(self)
		for hand in hands_on(player, _stem) + hands_on(player, plant):
			if hand.spot.y > anchor().y - LET_GO:
				hand.release()
	if t >= 1.0:
		set_physics_process(false)
		_snapping = false


## Even push, then even braking. From 0 to 1.
static func snapped_way(t: float) -> float:
	return t * t / FASTER if t < FASTER else 1.0 - (1.0 - t) * (1.0 - t) / (1.0 - FASTER)


func anchor() -> Vector3:
	return _low + Vector3.UP * RISE


func _place(at: float) -> void:
	height = at
	plant.global_position = _low + Vector3.UP * at
	# The stem's origin is where the coil hangs, so hands on it go up at the coil's own speed.
	_stem.global_transform = Transform3D(Basis.IDENTITY, plant.global_position)
	var long := RISE - at
	var there := long > THICK * 2.5
	_stem.visible = there
	_stem.collision_layer = 1 | 16 if there else 0
	if there:
		_stem.tube.scale = Vector3(1.0, long, 1.0)
		_stem.tube.position.y = long * 0.5
		(_stem.solid.shape as CapsuleShape3D).height = long
		_stem.solid.position.y = long * 0.5
