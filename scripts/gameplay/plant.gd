class_name Plant
extends StaticBody3D
## A standing crop. Cut it anywhere: what is still rooted stays as a stump, the rest
## falls as loose pieces, and the missing part grows back out of the cut.

signal harvested(kind: PlantKind)
signal regrown

## The last part of growing is one quick lively push.
const BURST := 1.5
## No growing within this distance of the player's head or hands.
const CLEARANCE := 0.12

@export var kind: PlantKind

## Furled and small. It can not be harvested, a cut only knocks. Set by sleep() and wake().
var is_asleep := false
## Stands upright in a bed on the farm. Set before it is added.
var in_bed := false
## What it does to the player, or null.
var ability: PlantAbility

## The rooted shape that stands now. Null while it grows from a seed.
var stump: SliceMesh

var _visual := MeshInstance3D.new()
var _collision := CollisionShape3D.new()
var _own_shape: ConcavePolygonShape3D
var _shoots: Array[Shoot] = []
var _busy := false
var _last_swing := 0
## The seeds of this growth. A new lot comes when it has grown back.
var _crop: LoosePiece.Crop
var _age := 0.0
var _grow_time := 0.0
## Size of the small shoot at the start, and just before the burst.
var _early_from := 0.0
var _early := 0.15
var _scale := 1.0
## The note it opens with, or -1 for the plain sound of growing back.
var _note := -1
## Growing back evenly now, see PlantKind.steady.
var _steady := false


## The missing part above one cut. It grows out of the middle of that cut.
class Shoot:
	var pivot := Node3D.new()
	var center: Vector3
	var plane: Plane
	## Turns so that z is the way it grows.
	var facing: Basis
	var parts: Array[PieceManager.Part] = []
	var parent: Shoot
	var size := 0.0

	func depth() -> int:
		return 0 if parent == null else 1 + parent.depth()


func _init() -> void:
	collision_layer = 1 | 16
	collision_mask = 0
	add_child(_visual)
	add_child(_collision)


func _ready() -> void:
	if kind == null:
		kind = PlantKind.new()
	kind.prepare()
	# Set here once: the size of a plant does not change after it is placed.
	_scale = global_basis.get_scale().x
	if not is_growing():
		_show_whole()
	ability = PlantAbility.make(self)
	if ability != null:
		add_child(ability)
		PlantTouch.watch(self)
		if is_asleep:
			ability.fell_asleep()


## The seeds of this growth.
func crop() -> LoosePiece.Crop:
	return _crop


## Bursts, and grows again from almost nothing.
func pop(seconds: float) -> void:
	start_from_seed(seconds)


func is_growing() -> bool:
	return _grow_time > 0.0


## 0 just cut or planted, 1 grown.
func growth() -> float:
	return _age / _grow_time if is_growing() else 1.0


## Starts small and grows to full size. Call right after adding it to the scene.
func start_from_seed(seconds: float, size := 0.12) -> void:
	_clear_shoots()
	stump = null
	_visual.mesh = null
	_collision.shape = null
	var part := PieceManager.Part.new()
	part.mesh = kind.mesh
	part.data = kind.data
	_add_shoot([part], Vector3.ZERO, Plane(Vector3.UP * kind.up, 0.0))
	_early_from = size
	_early = maxf(size, 0.4)
	_crop = LoosePiece.Crop.new(kind.most_seeds)
	_steady = false
	_start_growing(seconds)
	_process(0.0)


## Furls up at once.
func sleep() -> void:
	is_asleep = true
	if is_inside_tree():
		_show_whole()
	if ability != null:
		ability.fell_asleep()


## Opens from its sleeping size in one quick push. Every step of `note` is one up the scale.
func wake(note := 0) -> void:
	if not is_asleep:
		return
	is_asleep = false
	_note = note
	var solid := _collision.shape
	start_from_seed(BURST, kind.asleep_size)
	# It stays solid at its old size until it is open, so nobody holding it drops.
	_collision.shape = solid
	_early = kind.asleep_size
	_age = _grow_time - BURST - 0.001
	if ability != null:
		ability.woke(BURST)


## Awake at once, for loading a save.
func show_awake() -> void:
	is_asleep = false
	_show_whole()
	if ability != null:
		ability.woke(0.0)


## A short shiver in its sleep.
func twitch() -> void:
	var tween := create_tween()
	var size := _visual.scale
	tween.tween_property(_visual, ^"scale", size * Vector3(0.85, 1.3, 0.85), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, ^"scale", size, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)


## Pressed flat by something landing on it, and back up.
func squash(amount: float) -> void:
	var tween := create_tween()
	var size := Vector3.ONE * (kind.asleep_size if is_asleep else 1.0)
	_visual.scale = size * Vector3(1.0 + amount * 0.4, 1.0 - amount, 1.0 + amount * 0.4)
	tween.tween_property(_visual, ^"scale", size, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)


## Cuts along a plane in world space. False if it can not be cut right now.
func cut(plane: Plane, velocity: Vector3, swing: int, knife: Knife = null) -> bool:
	if _busy or stump == null or (swing != 0 and swing == _last_swing):
		return false
	if is_asleep:
		_last_swing = swing
		Sounds.play(self, &"knock", global_position)
		if knife != null:
			knife.knock()
		return false
	if kind.blunts(velocity, swing, knife):
		return false
	var local := global_transform.affine_inverse() * plane
	# A cut across close to the root is moved a little so a stump always stays.
	if absf(local.normal.y) > 0.3 and local.d / local.normal.y * kind.up < kind.stump_height:
		local.d = local.normal.y * kind.stump_height * kind.up
	_busy = true
	_last_swing = swing
	var job := PieceManager.Job.new()
	job.data = stump
	job.plane = local
	job.material = kind.material
	job.scale = _scale
	job.done = _on_sliced.bind(velocity, swing, knife)
	PieceManager.of(self).slice(job)
	return true


func _on_sliced(job: PieceManager.Job, velocity: Vector3, swing: int, knife: Knife) -> void:
	_busy = false
	if job.parts.is_empty() or not is_inside_tree():
		return
	var loose: Array[PieceManager.Part] = []
	for part in job.parts:
		if part.data.root >= 0:
			stump = part.data
			_visual.mesh = part.mesh
			# The new collider costs as much as the rest together, so it waits for the next frame.
			PieceManager.of(self).do_later(_shape_stump.bind(part))
		else:
			loose.append(part)
	if ability != null:
		ability.was_cut(job, velocity, swing, knife)
	var pieces := PieceManager.of(self)
	pieces.throw(job, global_transform, kind, _crop, Vector3.ZERO, velocity, swing)
	pieces.cut_effects(job, global_transform, kind, velocity, knife)
	_drop_young_shoots(swing)
	var up := job.plane if stump.above == false else Plane(-job.plane.normal, -job.plane.d)
	_add_shoot(loose, job.center, up)
	_early_from = 0.0
	_early = 0.15
	_steady = kind.steady
	var missing := 1.0 - stump.aabb().size.y / kind.bounds.size.y if _steady else 1.0
	_start_growing(kind.regrow_seconds * missing)
	harvested.emit(kind)


func _shape_stump(part: PieceManager.Part) -> void:
	if stump != part.data:
		return
	if _own_shape == null:
		_own_shape = ConcavePolygonShape3D.new()
	_own_shape.set_faces(part.faces)
	if _collision.shape != _own_shape:
		_collision.shape = _own_shape


## A half-grown top comes off whole when the stump below is cut.
func _drop_young_shoots(swing: int) -> void:
	for shoot in _shoots:
		if shoot.size > 0.5:
			for part in shoot.parts:
				var whole := PieceManager.Part.new()
				whole.data = part.data.transformed(Transform3D(Basis.from_scale(Vector3.ONE * shoot.size), Vector3.ZERO))
				whole.mesh = whole.data.to_mesh(kind.material)
				whole.hull = whole.data.hull_points()
				var at := shoot.pivot.global_transform * (part.offset - shoot.center)
				var piece := PieceManager.of(self).add_piece(whole, kind, Transform3D(global_basis.orthonormalized(), at))
				piece.crop = _crop
				piece.swing = swing
		shoot.size = 0.0
		shoot.pivot.visible = false


func _add_shoot(parts: Array[PieceManager.Part], center: Vector3, outward: Plane) -> void:
	var shoot := Shoot.new()
	shoot.center = center
	shoot.plane = outward
	shoot.parts = parts
	var side := outward.normal.cross(Vector3.RIGHT if absf(outward.normal.x) < 0.9 else Vector3.UP).normalized()
	shoot.facing = Basis(side, outward.normal.cross(side), outward.normal)
	add_child(shoot.pivot)
	shoot.pivot.position = center
	shoot.pivot.visible = false
	for part in parts:
		var visual := MeshInstance3D.new()
		visual.mesh = part.mesh
		# Loose parts were centred and scaled for physics. Undo that here.
		if part.data != kind.data:
			visual.transform = Transform3D(Basis.from_scale(Vector3.ONE / _scale), part.offset - center)
		visual.material_override = kind.material
		shoot.pivot.add_child(visual)
	# Parts cut off earlier from what is now missing too sit on top of this one.
	for older in _shoots:
		if older.parent == null and outward.is_point_over(older.center):
			older.parent = shoot
			older.pivot.reparent(shoot.pivot, false)
			older.pivot.position = older.center - center
	_shoots.append(shoot)


func _start_growing(seconds: float) -> void:
	_age = 0.0
	_grow_time = maxf(seconds, BURST + 0.1)
	set_process(true)


func _process(delta: float) -> void:
	if not is_growing():
		set_process(false)
		return
	if _busy:
		return
	var wait := _grow_time - BURST
	var was := _age
	_age += delta
	if _steady:
		_grow_evenly()
		return
	if _age >= wait:
		if _in_the_way():
			# Stay as it is until there is room.
			_age = maxf(was, wait) if was >= wait else wait
			return
		if was < wait:
			if _note >= 0:
				Sounds.play(self, &"pluck", global_transform * kind.bounds.get_center(), Sounds.note(_note), 0.0, false)
			else:
				Sounds.play(self, &"grow", global_position, clampf(1.2 / _scale, 0.7, 1.4))
			_note = -1
			PieceManager.of(self).push_out(global_transform, kind.bounds)
	if _age >= _grow_time:
		_finish_growing()
		return
	var sprout := lerpf(_early_from, _early, smoothstep(0.0, 1.0, _age / wait))
	var deepest := 0
	for shoot in _shoots:
		deepest = maxi(deepest, shoot.depth())
	for shoot in _shoots:
		var depth := shoot.depth()
		# Lower parts go first, so it unfolds from the stump outwards.
		var t := clampf((_age - wait) / BURST * (1.0 + 0.45 * deepest) - 0.45 * depth, 0.0, 1.0)
		var tall := _spring(sprout if depth == 0 else 0.0, t)
		var wide := _spring(sprout * 0.8 if depth == 0 else 0.0, clampf(t * 1.08 - 0.08, 0.0, 1.0))
		shoot.size = minf(tall, 1.0)
		shoot.pivot.visible = tall > 0.02
		wide = maxf(wide, 0.02)
		shoot.pivot.basis = shoot.facing * Basis.from_scale(Vector3(wide, wide, maxf(tall, 0.02))) * shoot.facing.transposed()


## The lowest missing part first, then the next one out of its end.
func _grow_evenly() -> void:
	if _age >= _grow_time:
		_finish_growing()
		return
	var deepest := 0
	for shoot in _shoots:
		deepest = maxi(deepest, shoot.depth())
	for shoot in _shoots:
		shoot.size = clampf(_age / _grow_time * (deepest + 1) - shoot.depth(), 0.0, 1.0)
		shoot.pivot.visible = shoot.size > 0.005
		var wide := minf(0.35 + shoot.size * 4.0, 1.0)
		shoot.pivot.basis = shoot.facing * Basis.from_scale(Vector3(wide, wide, maxf(shoot.size, 0.005))) * shoot.facing.transposed()


## From `from` to 1, past it, and settling back.
func _spring(from: float, t: float) -> float:
	return 1.0 + (from - 1.0) * exp(-5.5 * t) * cos(t * 9.5) * (1.0 - t * t * t)


func _finish_growing() -> void:
	_show_whole()
	PieceManager.of(self).juice(global_transform * kind.bounds.get_center(), Vector3.UP, kind.rind_color, 8.0)
	Sounds.play(self, &"pop", global_position, 0.9, -6.0)
	if ability != null:
		ability.grew_back()
	regrown.emit()


func _show_whole() -> void:
	_clear_shoots()
	_grow_time = 0.0
	_crop = LoosePiece.Crop.new(kind.most_seeds)
	stump = kind.data
	_visual.mesh = kind.mesh
	_visual.material_override = kind.material
	_visual.scale = Vector3.ONE * (kind.asleep_size if is_asleep else 1.0)
	_collision.shape = kind.shape
	_collision.scale = _visual.scale
	_last_swing = 0
	set_process(false)


func _clear_shoots() -> void:
	for shoot in _shoots:
		if shoot.parent == null:
			shoot.pivot.queue_free()
	_shoots.clear()


func _in_the_way() -> bool:
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null:
		return false
	var room := kind.bounds.grow(CLEARANCE / _scale)
	for part: StringName in [&"head", &"left_hand", &"right_hand"]:
		var node := player.get(part) as Node3D
		if node != null and room.has_point(to_local(node.global_position)):
			return true
	return false
