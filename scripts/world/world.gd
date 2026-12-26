class_name World
extends Node3D
## The whole place: farm, three cave layers and the root chamber, built from the layout tables.
## Building takes about a second, without stalling the headset. Wait for `built`, or ask `is_built`.
##
## How it is built, so that it can never lock up:
##  1. The files are loaded in the background, asked after once a frame.
##  2. The main thread reads them, a few milliseconds a frame. Only it may ask the renderer for the points
##     of a mesh: a thread that asks has to wait for the main thread.
##  3. Threads put the areas together from what is finished then. They load nothing, wait for nothing and
##     share nothing that still changes, so there are no locks.
##  4. Finished areas are added on the main thread.

signal built
signal area_built(area: StringName)
## The player went to another area.
signal entered(area: StringName)

const AREAS := Layout.AREAS
## `sleeps` on the materials of each area, and `layer` of its WakeWave.
const LAYERS: Dictionary[StringName, int] = {&"farm": 0, &"layer1": 1, &"layer2": 2, &"layer3": 3, &"root": 4}
const ASLEEP_LIGHT := Color("#5a6b8c")
const ASLEEP_ENERGY := 0.2
const MOST_LIGHTS := 4
const BUD := "cave_crown_bud"
## The stepping ledges inside the farm's hole still belong to the farm.
const FARM_ENDS := -1.5

## Longest edges allowed in the coarser versions of the scenery, metres.
const COARSE: Array[float] = [0.16, 0.42, 1.1]
## Lower takes the coarser versions sooner.
const COARSE_SOON := 0.05
const SHADOW_COARSE := 0.02
## The same for trees, beds and sails. Their own coarse versions are finer steps.
const ALONE_COARSE := 0.3
## Models with more triangles than this stay a mesh of their own, so each can be coarse by itself.
const BIG := 5000
## Areas further away than this are drawn without outlines, metres up or down.
const LINES_REACH := 9.0
const TOON := preload("res://shaders/toon.gdshader")
const FARM_PAINT := preload("res://scenes/world/farm.gdshader")
const LINE := preload("res://shaders/outline.gdshader")
## Milliseconds of a frame that reading may take.
const READ_TIME := 4.0
## From deeper than this the hole shows only sky, petals and the island itself.
const FARM_SEEN := -12.0

## Strength of the cave lights. They colour the air, while FarmSky's fill light shapes the rock.
@export var light_strength := 1.0
## Put the player at START and hold them until the ground is there.
@export var place_player := true

var is_built := false
## Area the player is in now.
var here: StringName = &"farm"
var gates: Array[Gate] = []
var light_steps: Array[Slider3D] = []
var trees: Array[Node3D] = []
var sails: Sails

var _areas: Dictionary[StringName, Area] = {}
var _items: Dictionary[StringName, Node3D] = {}
var _tasks: Array[int] = []
var _files: Array[String] = []
var _leaving := false
## One place for each area, filled by its thread.
var _made: Array[Area] = []
var _held: Node
var _tree_faces := PackedVector3Array()
var _look_again := 0.0


## One finished area, made on a thread and then added to the scene.
class Area:
	var name: StringName
	var root := Node3D.new()
	## The merged scenery in a few pieces, and things that are only shown near the player.
	var scenery := Node3D.new()
	var things := Node3D.new()
	var items: Dictionary[StringName, Node3D] = {}
	var lights: Array[OmniLight3D] = []
	var gate: Gate
	var triangles := 0
	var paint: ShaderMaterial
	## The same without the outline.
	var plain: ShaderMaterial
	var lines: ShaderMaterial
	var has_lines := true
	## Sails and trees: drawn by themselves, outside of `things`.
	var lonely: Array[Node3D] = []
	var awake := 0.0
	## Parent and child: what still has to go into the scene.
	var waiting: Array[Array] = []
	var _solids: Dictionary[String, ConcavePolygonShape3D] = {}
	var _heaps: Dictionary[String, Heap] = {}


## Models that become one mesh.
class Heap:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	## One list of triangles for near, then one for each of COARSE.
	var orders: Array[PackedInt32Array] = []

	func _init() -> void:
		orders.resize(1 + COARSE.size())


func _ready() -> void:
	add_to_group(&"world")
	for i in 4:
		gates.append(null)
	if place_player:
		_hold_player.call_deferred()
	_start_building()


func _start_building() -> void:
	Layout.read_all()
	var jobs := _reading()
	var kept := await _load_files()
	if _leaving:
		return
	var since := Time.get_ticks_usec()
	for job in jobs:
		job.call()
		if Time.get_ticks_usec() - since > READ_TIME * 1000.0:
			await get_tree().process_frame
			if _leaving:
				return
			since = Time.get_ticks_usec()
	kept.clear()
	_made.resize(AREAS.size())
	for i in AREAS.size():
		_tasks.append(WorkerThreadPool.add_task(_build.bind(i), false, "build " + AREAS[i]))
	for i in AREAS.size():
		while not WorkerThreadPool.is_task_completed(_tasks[i]):
			await get_tree().process_frame
			if _leaving:
				return
		await _add(_made[i])
		if _leaving:
			return
		_welcome(_made[i])
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()
	_made.clear()
	WorldModels.forget()
	is_built = true
	built.emit()


## Everything the threads will need, as small jobs for the main thread.
func _reading() -> Array[Callable]:
	var out: Array[Callable] = []
	var known := {}
	for name in AREAS:
		var models: Array[String] = []
		for row in Layout.items(name):
			if row.model != "player" and not row.model.begins_with("glow sphere"):
				models.append(row.model)
		for small in Layout.dressing(name):
			models.append(small.model)
		if name == &"root":
			models.append(BUD)
		for model in models:
			if not known.has(name + model):
				known[name + model] = true
				_files.append(WorldModels.path_of(model, name))
				out.append(WorldModels.open.bind(model, name))
	for name in AREAS:
		for row in Layout.items(name):
			if WorldPlants.is_plant(row.model):
				out.append(WorldPlants.open.bind(row.model, name, LAYERS[name], row.copies))
	return out


## Loads the files in the background. Returns them, so they stay loaded as long as the caller keeps them.
func _load_files() -> Array[Resource]:
	var out: Array[Resource] = []
	for path in _files:
		if path != "":
			ResourceLoader.load_threaded_request(path)
	for path in _files:
		if path == "":
			continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if _leaving:
				return out
		out.append(ResourceLoader.load_threaded_get(path))
	_files.clear()
	return out


func _exit_tree() -> void:
	# The threads never wait for this one, so this is over after the row they are at.
	_leaving = true
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()
	for area in _made:
		if area != null:
			for pair in area.waiting:
				(pair[1] as Node).free()
			area.waiting.clear()
			if area.root.get_parent() == null:
				area.root.free()
	_made.clear()


## Finds anything in the layout by its id: M7, BED3, C1, HEART2, START.
func item(id: StringName) -> Node3D:
	return _items.get(id)


static func area_of(y: float) -> StringName:
	if y > FARM_ENDS:
		return &"farm"
	for i in range(1, AREAS.size() - 1):
		if y > float(Layout.area(AREAS[i]).bottom):
			return AREAS[i]
	return &"root"


func has_area(area: StringName) -> bool:
	return _areas.has(area)


## Makes the solid shape of a tree fit its new size.
func resize_tree(tree: Node3D, size: float) -> void:
	var solid: CollisionShape3D = tree.get_child(0)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(Transform3D(Basis.from_scale(tree.get_meta(&"tree") * size), Vector3.ZERO) * _tree_faces)
	solid.shape = shape


## The materials of an area's scenery, petals and light steps: with and without outlines.
func paints(area: StringName) -> Array[ShaderMaterial]:
	return [_areas[area].paint, _areas[area].plain]


## The cave lights of an area: 0 asleep, 1 awake.
func set_awake(area: StringName, amount: float) -> void:
	var place := _areas[area]
	place.awake = amount
	var colors: Array = Layout.area(area).colors
	for i in place.lights.size():
		var full: float = Layout.area(area).lights[i].energy
		place.lights[i].light_energy = light_strength * full * lerpf(ASLEEP_ENERGY, 1.0, amount)
		place.lights[i].light_color = ASLEEP_LIGHT.lerp(Color(colors[i]), amount)


func awake(area: StringName) -> float:
	return _areas[area].awake if _areas.has(area) else 0.0


## Triangles in the merged scenery of an area.
func triangles(area: StringName) -> int:
	return _areas[area].triangles


# --- Near and far ---

func _process(delta: float) -> void:
	var eye := _eye()
	var now := area_of(eye.y)
	_look_again -= delta
	if now == here and _look_again > 0.0:
		return
	_look_again = 0.2
	if now != here:
		here = now
		entered.emit(now)
	_show_near(eye)


func _eye() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.ZERO


## Plants and other things show in this area and the ones next to it. Scenery shows further, but never
## through a closed gate.
func _show_near(eye: Vector3) -> void:
	var mine := AREAS.find(here)
	# From the grass you only see down the hole when you are near it or high up.
	var over_hole := gates[0] != null and eye.y > 0.62 * (Vector2(eye.x, eye.z).length() - gates[0].reach())
	var lights: Array[OmniLight3D] = []
	for i in AREAS.size():
		var area: Area = _areas.get(AREAS[i])
		if area == null:
			continue
		var clear := mine > 0 or i == 0 or over_hole
		for g in range(mini(i, mine), maxi(i, mine)):
			clear = clear and gates[g] != null and gates[g].is_open
		var near := absi(i - mine) <= 1
		area.scenery.visible = clear
		area.things.visible = clear and near
		if i == 0:
			for part: Node3D in area.scenery.get_children() + area.lonely:
				part.visible = part.name == &"Ground" or eye.y > FARM_SEEN
		if area.gate != null:
			area.gate.visible = clear or near
		var above := eye.y - float(Layout.area(area.name).top)
		var below := float(Layout.area(area.name).bottom) - eye.y
		_draw_lines(area, maxf(above, below) < LINES_REACH)
		for light in area.lights:
			light.visible = false
			if clear:
				lights.append(light)
	lights.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return eye.distance_squared_to(a.global_position) < eye.distance_squared_to(b.global_position))
	for light in lights.slice(0, MOST_LIGHTS):
		light.visible = true


func _draw_lines(area: Area, on: bool) -> void:
	if on != area.has_lines:
		area.has_lines = on
		for paint: ShaderMaterial in [area.paint] + WorldPlants.paints(area.name):
			paint.next_pass = area.lines if on else null


# --- Building ---

## Runs on a thread. Nothing here may touch the scene tree.
func _build(i: int) -> void:
	var name := AREAS[i]
	var area := Area.new()
	_made[i] = area
	area.name = name
	area.root.name = String(name).to_pascal_case()
	area.things.name = "Things"
	area.scenery.name = "Scenery"
	area.root.add_child(area.scenery)
	area.root.add_child(area.things)
	area.paint = _make_paint(name)
	area.lines = ShaderMaterial.new()
	area.lines.shader = LINE
	area.paint.next_pass = area.lines
	area.plain = _make_paint(name)
	for row in Layout.items(name):
		if _leaving:
			break
		_make(area, row)
	_finish_crowds(area)
	for small in Layout.dressing(name):
		_collect(_heap(area, "Dressing"), WorldModels.find(small.model, name), small.place)
	_merge(area)
	for drawn: GeometryInstance3D in area.root.find_children("*", "GeometryInstance3D", true, false):
		drawn.layers = 1 if name == &"farm" else 2
		if drawn.material_override == area.paint or drawn.has_meta(&"no_shadow"):
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if name == &"farm" and not drawn.has_meta(&"no_shadow"):
				_cast(area, drawn)
		elif name != &"farm":
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lamp: Dictionary in Layout.area(name).lights:
		var light := OmniLight3D.new()
		light.position = Layout.vector(lamp.at)
		light.omni_range = lamp.range
		light.omni_attenuation = 0.6
		light.light_specular = 0.0
		area.lights.append(light)
		area.root.add_child(light)
	# What is left goes into the scene bit by bit, because each solid shape takes the main thread a moment.
	for parent: Node3D in [area.root, area.things]:
		for child in parent.get_children():
			if child != area.scenery and child != area.things:
				parent.remove_child(child)
				area.waiting.append([parent, child])


## Puts a finished area into the scene, a few milliseconds a frame.
func _add(area: Area) -> void:
	var since := Time.get_ticks_usec()
	add_child(area.root)
	while not area.waiting.is_empty():
		var pair: Array = area.waiting.pop_front()
		(pair[0] as Node).add_child(pair[1])
		if Time.get_ticks_usec() - since > READ_TIME * 1000.0:
			await get_tree().process_frame
			if _leaving:
				return
			since = Time.get_ticks_usec()


func _welcome(area: Area) -> void:
	_areas[area.name] = area
	_items.merge(area.items)
	if area.gate != null:
		gates[area.gate.number] = area.gate
	for id in area.items:
		var node := area.items[id]
		if node is Sails:
			sails = node
		elif String(id).begins_with("X"):
			light_steps.append(node)
		elif node.has_meta(&"tree"):
			trees.append(node)
	set_awake(area.name, 0.0)
	if area.name == &"farm":
		# Before the signal: FarmSky answers it by giving the trees their size.
		_tree_faces = WorldModels.find("farm_tree", &"farm").faces
	area_built.emit(area.name)
	if area.name == &"farm":
		_free_player()


func _make(area: Area, row: Layout.Item) -> void:
	var node: Node3D
	var model := row.model
	if model == "player":
		node = Node3D.new()
		node.transform = _place(row)
		area.root.add_child(node)
	elif model.begins_with("glow sphere"):
		node = _heart(Color(Layout.area(area.name).colors[0]))
		node.transform = _place(row)
		area.things.add_child(node)
	elif row.id == &"CROWN":
		node = _crown(area, row)
		node.transform = _place(row)
		area.things.add_child(node)
	elif WorldPlants.is_plant(model):
		node = _plant(area, row)
		node.transform = _place(row) * _pose(area, row)
		area.things.add_child(node)
	elif model == "cave_petal":
		_petal(area, row)
		return
	elif model == "farm_bed" or (area.name == &"layer3" and row.id.begins_with("X")):
		node = _slider(area, row)
		area.things.add_child(node)
	elif model == "farm_windmill_blades":
		node = Sails.new()
		area.lonely.append(node)
		_fill(area, node, row, true)
		node.transform = _place(row)
		area.root.add_child(node)
	elif model == "farm_tree":
		# Trees fill out later, so they are not merged. The meta is the size in the plan.
		node = StaticBody3D.new()
		_fill(area, node, row, true)
		node.set_meta(&"tree", row.scale)
		area.lonely.append(node)
		node.transform = _place(row)
		area.root.add_child(node)
	else:
		node = StaticBody3D.new()
		_fill(area, node, row, false)
		node.transform = _place(row)
		var drawn := WorldModels.find(model, area.name)
		_collect(_heap(area, _heap_of(area, row, drawn)), drawn, node.transform * _pose(area, row))
		area.root.add_child(node)
	node.name = row.id
	area.items[row.id] = node


## Where the row is and which way it faces, without its size.
static func _place(row: Layout.Item) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(row.turn)), row.at)


static func _size(row: Layout.Item) -> Vector3:
	if row.wide > 0.0:
		return Vector3.ONE * (row.wide / WorldModels.kit("wide", row.model))
	if row.tall > 0.0:
		return Vector3.ONE * (row.tall / WorldModels.kit("tall", row.model))
	return row.scale


## How the model lies inside its place. Models are made standing or hanging at their origin.
static func _pose(area: Area, row: Layout.Item) -> Transform3D:
	var size := Transform3D(Basis.from_scale(_size(row)), Vector3.ZERO)
	var middle := Transform3D(Basis.IDENTITY, Vector3(0, -WorldModels.kit("middle", row.model), 0))
	var id := String(row.id)
	match row.model:
		"cave_root":
			if id.begins_with("B"):
				# A bar along -Z with its middle here. B6 points down towards the heart ledge.
				var dip := deg_to_rad(-40.0) if id == "B6" else 0.0
				return Transform3D(Basis(Vector3.RIGHT, dip) * Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO) * size * middle
		"cave_crystal":
			if area.name == &"layer3":
				# Lying down with the tip to the centre, the middle here.
				return Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO) * size * middle
			# Glow accents grow out of the wall, upwards.
			return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-50.0)), Vector3.ZERO) * size
		"mushroom_puff":
			return Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO) * size
		"crop_spiral":
			# Upside down at the end of its 4.6 m stem.
			return Transform3D(Basis(Vector3.BACK, PI), Vector3(0, -4.6, 0)) * size
	return size


## Gives a body the solid shape of its model, and its own mesh if it is drawn by itself.
func _fill(area: Area, body: CollisionObject3D, row: Layout.Item, drawn: bool) -> void:
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"surface", WorldModels.surface(row.model))
	var pose := _pose(area, row)
	var solid := CollisionShape3D.new()
	solid.shape = _solid(area, row.model, pose)
	body.add_child(solid)
	if drawn:
		var visual := MeshInstance3D.new()
		visual.name = "Visual"
		visual.lod_bias = ALONE_COARSE
		visual.mesh = WorldModels.find(row.model, area.name).mesh
		visual.transform = pose
		visual.material_override = area.paint
		body.add_child(visual)
		area.triangles += _count(visual.mesh)


func _solid(area: Area, model: String, pose: Transform3D) -> ConcavePolygonShape3D:
	var key := model + str(pose)
	if not area._solids.has(key):
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(pose * WorldModels.find(model, area.name).faces)
		area._solids[key] = shape
	return area._solids[key]


func _petal(area: Area, row: Layout.Item) -> void:
	if area.gate == null:
		area.gate = Gate.new()
		area.gate.number = maxi(LAYERS[area.name] - 1, 0)
		area.gate.name = "Gate%d" % area.gate.number
		area.root.add_child(area.gate)
	var petal := Mover.new()
	petal.name = row.id
	_fill(area, petal, row, false)
	area.gate.add_petal(petal, _place(row))
	area.items[row.id] = petal


## Light steps hide in the wall. Beds wait in the ground, all but the first one and the knots.
func _slider(area: Area, row: Layout.Item) -> Slider3D:
	var slider := Slider3D.new()
	var is_step := row.model == "cave_crystal"
	_fill(area, slider, row, not is_step)
	slider.out_place = _place(row)
	slider.transform = slider.out_place
	if is_step:
		slider.hide_by = slider.out_place.basis.z * 1.2
		slider.slide_in(0.0)
	else:
		slider.hide_by = Vector3.DOWN * 0.7 * row.scale.y
		slider.vanish = true
		if row.id != &"BED0" and area.name == &"farm":
			slider.slide_in(0.0)
	return slider


static func _plant(area: Area, row: Layout.Item) -> Plant:
	var plant := WorldPlants.make(row.model, area.name, row.copies)
	plant.set_meta(&"layout_note", row.note)
	return plant


## The lift on top of the root: a closed bud, and the wide cap it opens into.
func _crown(area: Area, row: Layout.Item) -> Mover:
	var crown := Mover.new()
	_fill(area, crown, row, true)
	var open: MeshInstance3D = crown.get_node("Visual")
	open.name = "Open"
	open.visible = false
	var bud := MeshInstance3D.new()
	bud.name = "Bud"
	bud.mesh = WorldModels.find(BUD, area.name).mesh
	bud.material_override = area.paint
	crown.add_child(bud)
	(crown.get_child(0) as CollisionShape3D).shape = _solid(area, BUD, Transform3D.IDENTITY)
	crown.set_meta(&"open_shape", _solid(area, row.model, _pose(area, row)))
	return crown


static func _heart(color: Color) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 0.3
	ball.height = 0.6
	ball.radial_segments = 24
	ball.rings = 12
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = color.lightened(0.45)
	ball.material = glow
	var heart := MeshInstance3D.new()
	heart.mesh = ball
	return heart


func _finish_crowds(area: Area) -> void:
	var steps: Array[Mover] = []
	for id in area.items:
		if area.items[id] is Slider3D and id.begins_with("X"):
			steps.append(area.items[id])
	if not steps.is_empty():
		_crowd(area, area.things, steps, "X1")
	if area.gate != null:
		_crowd(area, area.gate, area.gate.petals, String(area.gate.petals[0].name))


func _crowd(area: Area, parent: Node3D, movers: Array[Mover], first: String) -> void:
	for row in Layout.items(area.name):
		if row.id == first:
			var crowd := MoverCrowd.new()
			crowd.name = "Crowd"
			var mesh := WorldModels.find(row.model, area.name).mesh
			crowd.lod_bias = COARSE_SOON
			crowd.draw(movers, mesh, area.paint, _pose(area, row))
			parent.add_child(crowd)
			area.triangles += _count(mesh) * movers.size()


static func _count(mesh: Mesh) -> int:
	@warning_ignore("integer_division")
	return (mesh as ArrayMesh).surface_get_array_index_len(0) / 3


## Upper and lower half are separate, and so is every big model, because the far ones are drawn coarser.
static func _heap_of(area: Area, row: Layout.Item, model: WorldModels.Model) -> String:
	if row.model == "farm_island":
		return "Ground"
	if area.name != &"farm" and (model.arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > BIG * 3:
		return String(row.id)
	var middle := (float(Layout.area(area.name).top) + float(Layout.area(area.name).bottom)) * 0.5
	return "Low" if row.at.y < middle and area.name != &"farm" else "High"


static func _heap(area: Area, which: String) -> Heap:
	return area._heaps.get_or_add(which, Heap.new())


## Adds a model to a heap.
static func _collect(heap: Heap, model: WorldModels.Model, at: Transform3D) -> void:
	var start := heap.points.size()
	heap.points.append_array(at * (model.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	heap.colors.append_array(model.arrays[Mesh.ARRAY_COLOR])
	var normals: PackedVector3Array = model.arrays[Mesh.ARRAY_NORMAL]
	var size := at.basis.get_scale()
	if is_equal_approx(size.x, size.y) and is_equal_approx(size.y, size.z):
		heap.normals.append_array(Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * normals)
	else:
		var turn := at.basis.inverse().transposed()
		for n in normals:
			heap.normals.append((turn * n).normalized())
	for k in heap.orders.size():
		var from: PackedInt32Array = model.arrays[Mesh.ARRAY_INDEX] if k == 0 else WorldModels.order_for(model, COARSE[k - 1] / size.x)
		var order := heap.orders[k]
		var next := order.size()
		order.resize(next + from.size())
		for i in from:
			order[next] = i + start
			next += 1
		heap.orders[k] = order


static func _merge(area: Area) -> void:
	for which in area._heaps:
		var heap := area._heaps[which]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = heap.points
		arrays[Mesh.ARRAY_NORMAL] = heap.normals
		arrays[Mesh.ARRAY_COLOR] = heap.colors
		arrays[Mesh.ARRAY_INDEX] = heap.orders[0]
		var coarse := {}
		for k in COARSE.size():
			if heap.orders[k + 1].size() < heap.orders[k].size():
				coarse[COARSE[k]] = heap.orders[k + 1]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], coarse)
		var drawn := MeshInstance3D.new()
		drawn.name = which
		drawn.mesh = mesh
		drawn.lod_bias = COARSE_SOON
		# Dressing is too small and fine for outlines and shadows. The ground only catches shadows.
		drawn.material_override = area.plain if which == "Dressing" else area.paint
		if which == "Dressing" or which == "Ground":
			drawn.set_meta(&"no_shadow", true)
		area.scenery.add_child(drawn)
		@warning_ignore("integer_division")
		area.triangles += heap.orders[0].size() / 3
	area._heaps.clear()


func _make_paint(area: StringName) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = FARM_PAINT if area == &"farm" else TOON
	out.set_shader_parameter(&"sleeps", LAYERS[area])
	return out


## The outline would cast every shadow a second time. So the shadow comes from a copy without one, which
## may also be much coarser.
static func _cast(area: Area, drawn: GeometryInstance3D) -> void:
	var caster: GeometryInstance3D
	if drawn is MultiMeshInstance3D:
		caster = MultiMeshInstance3D.new()
		caster.multimesh = drawn.multimesh
	else:
		caster = MeshInstance3D.new()
		caster.mesh = drawn.mesh
	caster.name = "Shadow"
	caster.material_override = area.plain
	caster.lod_bias = SHADOW_COARSE
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	drawn.add_child(caster)


# --- The player ---

## No ground yet: keep the player from falling.
func _hold_player() -> void:
	_held = get_tree().get_first_node_in_group(&"player")
	if _held != null and not _areas.has(&"farm"):
		_held.set_physics_process(false)


func _free_player() -> void:
	if _held != null:
		_held.set_physics_process(true)
		if _held.has_method(&"teleport"):
			_held.call(&"teleport", item(&"START").global_transform)
	_held = null
