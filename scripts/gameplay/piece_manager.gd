class_name PieceManager
extends Node3D
## Looks after loose pieces: cuts on worker threads, reuses pieces, limits how many
## exist, and plays the effects that go with them. Made on demand by PieceManager.of().

const GROUP := &"piece_manager"
## Bits smaller than this (about 1 cm across) become juice instead of pieces.
const CRUMB_VOLUME := 1.5e-6
## How long pieces hang still after the blade passes.
const HOLD := 0.045
const THUD_SPEED := 0.9
const SPARE := 24
## A cut this soon after the last one plays the next note up.
const CHAIN_TIME := 1.2
## Something big does not vanish while the player looks at it from nearer than this.
const LOOKS_AT := 5.0

## The most loose pieces at once. Over it, the oldest worthless crumbs out of view shrink away
## and the oldest pieces with a seed fly to the player.
@export var max_pieces := 150
## The most big pieces at once. They stay until they are cut smaller, but over this the oldest one flies
## to the hand by itself.
@export var max_big_pieces := 24
## This many pieces of one material that draw themselves are joined into a PieceBatch.
@export var batch_from := 8
## Time per frame for turning finished cuts into pieces. At least one always goes through.
@export var budget_usec := 1000

## In order of age.
var pieces: Array[LoosePiece] = []
## Seconds of play, for telling how old a piece is.
var clock := 0.0
## What finishing cuts cost on the main thread last time, in microseconds.
var last_cost := 0

var _spare: Array[LoosePiece] = []
var _jobs: Array[Job] = []
var _later: Array[Callable] = []
var _batches: Array[PieceBatch] = []
var _building: PieceBatch
var _juice: Array[CPUParticles3D] = []
var _next_juice := 0
var _slashes: Array[MeshInstance3D] = []
var _next_slash := 0
var _next_limit_check := 0.0
var _chain := 0
var _last_cut := -INF
var _breath: Breath
var _clouds: Array[CPUParticles3D] = []
var _next_cloud := 0


## A finished part of a cut, ready to show.
class Part:
	var data: SliceMesh
	var mesh: ArrayMesh
	## Where its middle was in the shape it came from.
	var offset := Vector3.ZERO
	var hull: PackedVector3Array
	## Every triangle, of the rooted part and of big ones.
	var faces: PackedVector3Array
	## Longest side of a loose part, in metres.
	var length := 0.0
	## A plant's ability or a mover does something else with it than let it drop.
	var taken := false


class Job:
	var data: SliceMesh
	## In the space of `data`.
	var plane: Plane
	var material: Material
	## Loose parts are scaled by this, because physics bodies can not be.
	var scale := 1.0
	## Called on the main thread with this job. `parts` is empty if the plane missed.
	var done: Callable
	## Loose parts get every triangle too, because one of them goes on carrying the player.
	var exact := false
	var parts: Array[Part] = []
	var center := Vector3.ZERO
	var area := 0.0
	var task := -1

	func work() -> void:
		for cut in Slicer.cut(data, plane):
			center = cut.cut_center
			area = cut.cut_area * scale * scale
			var part := Part.new()
			if cut.root >= 0:
				part.data = cut
				part.faces = cut.faces()
			else:
				if cut.volume * scale * scale * scale < CRUMB_VOLUME:
					continue
				PieceManager.make_loose(part, cut, scale)
				if exact or part.length > LoosePiece.BIG_SIZE:
					part.faces = part.data.faces()
			part.mesh = part.data.to_mesh(material)
			parts.append(part)


## Moves a part's origin to its middle and prepares its collision shape.
static func make_loose(part: Part, from: SliceMesh, scale: float) -> void:
	part.offset = from.aabb().get_center()
	part.data = from.transformed(Transform3D(Basis.from_scale(Vector3.ONE * scale), -part.offset * scale))
	part.hull = part.data.hull_points()
	var size := part.data.aabb().size
	part.length = maxf(size.x, maxf(size.y, size.z))


## The manager for this scene tree. Makes one if there is none yet.
static func of(node: Node) -> PieceManager:
	var found: PieceManager = node.get_tree().get_first_node_in_group(GROUP)
	if found == null:
		found = PieceManager.new()
		found.name = "PieceManager"
		found.add_to_group(GROUP)
		node.get_tree().root.add_child(found)
	return found


func _init() -> void:
	add_to_group(GROUP)
	# After Harvest has moved the pieces that fly.
	process_priority = 10


func _ready() -> void:
	for i in SPARE:
		_spare.append(LoosePiece.new())
	for i in 6:
		_juice.append(_make_juice())
	for i in 3:
		_clouds.append(_make_cloud())
	for i in 3:
		_slashes.append(_make_slash())


func _exit_tree() -> void:
	for job in _jobs:
		WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()
	if _building != null:
		_building.free_drawing()
		_building = null
	for batch in _batches:
		batch.free_drawing()
	_batches.clear()
	for piece in _spare:
		piece.free()
	_spare.clear()


func slice(job: Job) -> void:
	job.task = WorkerThreadPool.add_task(job.work, true, "slice")
	_jobs.append(job)


## Runs something heavy in a following frame of its own.
func do_later(work: Callable) -> void:
	_later.append(work)


func _process(_delta: float) -> void:
	_finish_cuts()
	_draw_together()


func _finish_cuts() -> void:
	var start := Time.get_ticks_usec()
	if not _later.is_empty():
		var work: Callable = _later.pop_front()
		if work.is_valid():
			work.call()
			last_cost = Time.get_ticks_usec() - start
			return
	for job: Job in _jobs.duplicate():
		if not WorkerThreadPool.is_task_completed(job.task):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_jobs.erase(job)
		if job.done.is_valid():
			job.done.call(job)
		last_cost = Time.get_ticks_usec() - start
		if last_cost > budget_usec:
			return


## Joins piles of pieces into few draw calls, and moves the ones already joined.
func _draw_together() -> void:
	if _building != null:
		if _building.is_built():
			_building.show(get_world_3d())
			_batches.append(_building)
			_building = null
	elif pieces.size() >= batch_from:
		_start_batch()
	for batch: PieceBatch in _batches.duplicate():
		if batch.live == 0:
			batch.free_drawing()
			_batches.erase(batch)
		else:
			batch.follow()


func _start_batch() -> void:
	var alone: Dictionary[Material, int] = {}
	for piece in pieces:
		if piece.batch == null:
			var paint := piece.kind.material
			alone[paint] = alone.get(paint, 0) + 1
			if alone[paint] == batch_from:
				# Everything of this material goes into the new one, so there is never more than one for long.
				var same := pieces.filter(func(p: LoosePiece) -> bool: return p.kind.material == paint)
				_building = PieceBatch.new(same, paint)
				return


func _physics_process(delta: float) -> void:
	clock += delta
	if not is_instance_valid(_breath):
		_breath = get_tree().get_first_node_in_group(&"breath")
	for piece in pieces:
		if piece.state == LoosePiece.State.HELD:
			piece.hold -= delta
			if piece.hold <= 0.0:
				piece.let_go()
			continue
		if piece.state == LoosePiece.State.FREE and not piece.sleeping:
			# In the warm air they do not fall at all.
			var floats: bool = _breath != null and _breath.holds(piece.global_position)
			piece.gravity_scale = 0.0 if floats else (LoosePiece.HANG_GRAVITY if clock - piece.cut_at <= LoosePiece.HANG_TIME else 1.0)
			if floats:
				piece.linear_velocity *= 1.0 - 1.5 * delta
		if piece.state == LoosePiece.State.FREE and not piece.sleeping:
			var now := piece.linear_velocity
			var hit := now.distance_to(piece.last_velocity)
			if hit > THUD_SPEED:
				Sounds.play(self, &"thud", piece.global_position, clampf(1.5 - piece.mass * 0.4, 0.7, 1.5), linear_to_db(clampf(hit * 0.2, 0.1, 0.9)))
			piece.last_velocity = now
	_next_limit_check -= delta
	if _next_limit_check <= 0.0:
		_next_limit_check = 0.25
		_keep_to_limit()
		_keep_to_big_limit()


## Puts a piece in the world. It hangs still for `wait` seconds, then moves.
func add_piece(part: Part, kind: PlantKind, at: Transform3D, velocity := Vector3.ZERO, spin := Vector3.ZERO, wait := 0.0) -> LoosePiece:
	var piece: LoosePiece = _spare.pop_back() if not _spare.is_empty() else LoosePiece.new()
	piece.fill(part, kind)
	piece.transform = at
	piece.start_velocity = velocity
	piece.start_spin = spin
	piece.hold = wait
	piece.cut_at = clock
	pieces.append(piece)
	add_child(piece)
	if wait > 0.0:
		piece.set_state(LoosePiece.State.HELD)
	else:
		piece.let_go()
	return piece


func recycle(piece: LoosePiece) -> void:
	pieces.erase(piece)
	draw_alone(piece)
	if piece.mover != null:
		piece.mover.stop()
	remove_child(piece)
	piece.mesh = null
	piece.data = null
	piece.swing = 0
	piece.crop = null
	_spare.append(piece)


## Takes a piece out of the batch that draws it.
func draw_alone(piece: LoosePiece) -> void:
	if _building != null:
		_building.drop(piece)
	if piece.batch != null:
		piece.batch.drop(piece)
		piece.batch = null


## Turns the loose parts of a cut into pieces that slide off along the blade.
func throw(job: Job, from: Transform3D, kind: PlantKind, crop: LoosePiece.Crop, base: Vector3, blade: Vector3, swing: int) -> void:
	var normal := (from.basis * job.plane.normal).normalized()
	var push := blade.limit_length(6.0) * 0.09
	for part in job.parts:
		if part.data.root >= 0 or part.taken:
			continue
		var side := normal if part.data.above else -normal
		# Heavy pieces lean away slowly, small ones hop.
		var light := clampf(0.9 / pow(maxf(part.data.volume * kind.density, 0.05), 0.33), 0.35, 1.4)
		var velocity := base + (side * 0.45 + push + Vector3.UP * 0.35) * light
		var spin := (blade.normalized().cross(side) * -1.6 + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5)) * light * 1.3
		var at := Transform3D(from.basis.orthonormalized(), from * part.offset)
		var piece := add_piece(part, kind, at, velocity, spin, HOLD)
		piece.swing = swing
		piece.crop = crop


## Bumps pieces out of a box, so a plant does not grow through them.
func push_out(space: Transform3D, box: AABB) -> void:
	var inverse := space.affine_inverse()
	for piece in pieces:
		var at := inverse * piece.global_position
		if piece.state == LoosePiece.State.FREE and box.has_point(at):
			var away := (space.basis * Vector3(at.x, 0.0, at.z)).normalized()
			piece.linear_velocity = away * 1.1 + Vector3.UP * 1.3
			piece.angular_velocity = Vector3.UP.cross(away) * 5.0
			piece.last_velocity = piece.linear_velocity


## The hit feel: a streak along the cut, juice, sound and a kick in the hand.
func cut_effects(job: Job, from: Transform3D, kind: PlantKind, blade: Vector3, knife: Knife) -> void:
	var center := from * job.center
	var normal := (from.basis * job.plane.normal).normalized()
	var width := sqrt(job.area)
	juice(center, blade.normalized() * 0.6 + Vector3.UP * 0.5, kind.inside_color, clampf(width * 90.0, 5.0, 18.0))
	_slash(center, normal, blade, clampf(width * 3.5, 0.25, 1.2), kind.inside_color)
	# Cuts in quick succession climb a scale.
	_chain = _chain + 1 if clock - _last_cut < CHAIN_TIME else 0
	_last_cut = clock
	Sounds.play(self, &"slice", center, 0.8 * Sounds.note(mini(_chain, 12)), 0.0, false)
	if knife != null:
		knife.cut_through(width)
		if kind.lights_blade:
			knife.light_up(kind.seed_color)


## A few drops in the colour of the inside.
func juice(at: Vector3, toward: Vector3, color: Color, amount: float) -> void:
	var drops := _juice[_next_juice]
	_next_juice = (_next_juice + 1) % _juice.size()
	drops.global_position = at
	drops.direction = toward
	drops.color = color.srgb_to_linear()
	drops.amount = roundi(amount)
	drops.restart()


## A soft ball of dust that swells and is gone. `size` 1 is as big as a puff.
func cloud(at: Vector3, color: Color, size: float) -> void:
	var dust := _clouds[_next_cloud]
	_next_cloud = (_next_cloud + 1) % _clouds.size()
	dust.global_position = at
	dust.scale = Vector3.ONE * size
	dust.color = color.lightened(0.25).srgb_to_linear()
	dust.restart()


func _make_cloud() -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.17
	ball.height = 0.34
	ball.radial_segments = 14
	ball.rings = 7
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/puff.gdshader")
	var line := ShaderMaterial.new()
	line.shader = preload("res://shaders/outline.gdshader")
	line.set_shader_parameter(&"line_color", Color(0.24, 0.13, 0.4))
	paint.next_pass = line
	ball.material = paint
	dust.mesh = ball
	dust.amount = 22
	dust.scale_amount_min = 0.55
	dust.scale_amount_max = 1.25
	dust.lifetime = 0.9
	dust.one_shot = true
	dust.emitting = false
	dust.explosiveness = 1.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.32
	dust.direction = Vector3.UP
	dust.spread = 180.0
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 1.7
	dust.damping_min = 2.5
	dust.damping_max = 3.5
	dust.gravity = Vector3(0, 0.4, 0)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.5))
	shrink.add_point(Vector2(0.2, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	dust.scale_amount_curve = shrink
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	return dust


func _make_juice() -> CPUParticles3D:
	var drops := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.009
	ball.height = 0.018
	ball.radial_segments = 6
	ball.rings = 3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	ball.material = paint
	drops.mesh = ball
	drops.emitting = false
	drops.one_shot = true
	drops.explosiveness = 0.95
	drops.lifetime = 0.55
	drops.spread = 55.0
	drops.initial_velocity_min = 0.6
	drops.initial_velocity_max = 2.0
	drops.gravity = Vector3(0, -7, 0)
	drops.scale_amount_min = 0.4
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	drops.scale_amount_curve = shrink
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)
	return drops


func _slash(center: Vector3, normal: Vector3, blade: Vector3, length: float, color: Color) -> void:
	var streak := _slashes[_next_slash]
	_next_slash = (_next_slash + 1) % _slashes.size()
	var along := blade - normal * blade.dot(normal)
	if along.length() < 0.01:
		return
	along = along.normalized()
	streak.global_transform = Transform3D(Basis(along * length, normal * 0.05, along.cross(normal)), center)
	var light := streak.material_override as ShaderMaterial
	light.set_shader_parameter(&"tint", color.lightened(0.5))
	streak.visible = true
	var tween := streak.create_tween()
	tween.tween_method(func(f: float) -> void: light.set_shader_parameter(&"fade", f), 1.0, 0.0, 0.12)
	tween.tween_callback(streak.hide)


func _make_slash() -> MeshInstance3D:
	var streak := MeshInstance3D.new()
	streak.mesh = QuadMesh.new()
	var light := ShaderMaterial.new()
	light.shader = preload("res://shaders/slash.gdshader")
	streak.material_override = light
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak.visible = false
	add_child(streak)
	return streak


## One at a time, a few times a second.
func _keep_to_big_limit() -> void:
	var big := pieces.filter(func(piece: LoosePiece) -> bool: return piece.is_big() and piece.is_idle())
	var harvest: Harvest = get_tree().get_first_node_in_group(Harvest.GROUP)
	if big.size() <= max_big_pieces or harvest == null:
		return
	for piece: LoosePiece in big:
		if not _in_use(piece) and harvest.take(piece, true):
			return


## The player holds it, stands on it or looks at it up close.
func _in_use(piece: LoosePiece) -> bool:
	var player := PlantAbility.find_player(self)
	if player == null:
		return false
	if player.ground() == piece or not PlantAbility.hands_on(player, piece).is_empty():
		return true
	var from := player.head.global_position
	var to := piece.global_position - from
	# Half its length may reach into view.
	var wide := asin(clampf(piece.length * 0.5 / maxf(to.length(), 0.01), 0.0, 1.0)) + deg_to_rad(55.0)
	return to.length() - piece.length * 0.5 < LOOKS_AT and to.angle_to(-player.head.global_basis.z) < wide


func _keep_to_limit() -> void:
	var idle := pieces.filter(func(piece: LoosePiece) -> bool: return piece.is_idle() and not piece.is_big())
	var extra := idle.size() - max_pieces
	if extra <= 0:
		return
	var camera := get_viewport().get_camera_3d()
	for piece: LoosePiece in idle:
		if extra > 0 and not piece.has_seed() and (camera == null or not camera.is_position_in_frustum(piece.global_position)):
			shrink_away(piece)
			extra -= 1
	var harvest: Harvest = get_tree().get_first_node_in_group(Harvest.GROUP)
	for piece: LoosePiece in idle:
		if extra > 0 and piece.is_idle() and clock - piece.cut_at > 0.5:
			if harvest != null and harvest.take(piece):
				extra -= 1
			elif not piece.has_seed():
				shrink_away(piece)
				extra -= 1


func shrink_away(piece: LoosePiece, seconds := 0.35) -> void:
	piece.set_state(LoosePiece.State.TAKEN)
	var tween := create_tween()
	tween.tween_method(piece.show_size, 1.0, 0.01, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(recycle.bind(piece))
