class_name Finale
extends Node3D
## The root chamber at the bottom of the cave: the three knots, the light in the veins of the giant root,
## the glow that hands leave there in the dark, and the crown. The story runs its wave.

## With the number of knots that are full now.
signal knot_filled(count: int)

## `opens` are the plants of the chamber that come up when the knot is full.
const KNOTS: Array[Dictionary] = [
	{"id": &"KN1", "layer": 1, "opens": [&"C8", &"C9", &"C10", &"C11"]},
	{"id": &"KN2", "layer": 2, "opens": [&"V7", &"V8", &"V9", &"V10", &"U7", &"U8"]},
	{"id": &"KN3", "layer": 3, "opens": []},
]
const GLOWS := 4
const GLOW_SECONDS := 4.0
const GLOW_ENERGY := 3.0

var knots: Array[Knot] = []
var crown := Crown.new()

var _world: World
var _veins: Array[RootLine] = []
var _glows: Array[OmniLight3D] = []
var _next_glow := 0
var _player: Player
var _top := 0.0
## The chamber is awake, so hands leave no more glow.
var _is_awake := false


func _init(world: World) -> void:
	_world = world


func _ready() -> void:
	_top = float(Layout.area(&"root").top)
	for row in KNOTS:
		var knot := Knot.new()
		knot.layer = row.layer
		knot.color = Color(Layout.area(Layout.AREAS[row.layer]).colors[0])
		_world.item(row.id).add_child(knot)
		knot.poured.connect(_on_poured.bind(knot))
		knot.filled.connect(_on_filled.bind(knots.size()))
		knots.append(knot)
	_world.item(&"CROWN").add_child(crown)
	for i in GLOWS:
		var light := OmniLight3D.new()
		light.omni_range = 2.0
		light.light_color = Color("#ffd98a")
		light.light_specular = 0.0
		light.visible = false
		add_child(light)
		_glows.append(light)


func count() -> int:
	return knots.filter(func(knot: Knot) -> bool: return knot.is_full()).size()


func seeds() -> Array[int]:
	var out: Array[int] = []
	for knot in knots:
		out.append(knot.seeds)
	return out


## Everything as a save says, at once. `open` when gate 3 is.
func restore(saved: Array, open: bool, awake: bool, up: bool) -> void:
	_is_awake = awake
	for vein in _veins:
		vein.queue_free()
	_veins.clear()
	for i in knots.size():
		knots[i].set_seeds(int(saved[i]) if i < saved.size() else 0)
		knots[i].is_open = open
		for id: StringName in KNOTS[i].opens:
			var plant := _world.item(id) as Plant
			if knots[i].is_full():
				plant.show_awake()
			else:
				plant.sleep()
	crown.restore(count() == knots.size(), up)
	if awake and not up:
		# Nobody took it yet. It waits, open.
		crown.open(0.0)


## Veins of full knots, once physics knows the root.
func show_veins() -> void:
	for i in knots.size():
		if knots[i].is_full():
			_vein(i).show_lit()


func open_knots() -> void:
	for knot in knots:
		knot.is_open = true


func _on_poured(knot: Knot) -> void:
	if knot.seeds == 1:
		Sounds.play(self, &"tap", knot.global_position, 0.7, 0.0, false)


func _on_filled(number: int) -> void:
	_vein(number).run()
	var note := 0
	for id: StringName in KNOTS[number].opens:
		create_tween().tween_callback((_world.item(id) as Plant).wake.bind(note)).set_delay(0.6 + 0.3 * note)
		note += 1
	if count() == knots.size():
		crown.loosen()
	knot_filled.emit(count())


## A vein from a knot up the root to the crown.
func _vein(number: int) -> RootLine:
	var line := RootLine.new()
	line.color = knots[number].color
	add_child(line)
	line.climb(knots[number].global_position, crown.global_position.y)
	_veins.append(line)
	return line


## Light climbs all veins at once and reaches the crown after this many seconds.
func light_veins(seconds: float) -> void:
	for vein in _veins:
		vein.run(vein.length() / seconds)


func wake() -> void:
	_is_awake = true


func beat() -> void:
	for knot in knots:
		knot.beat()


# --- The glow under the hands ---

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = PlantAbility.find_player(self)
		if _player != null:
			for hand in _player.hands:
				hand.planted.connect(_on_planted)
	for light in _glows:
		if light.visible:
			light.light_energy = move_toward(light.light_energy, 0.0, delta * GLOW_ENERGY / GLOW_SECONDS)
			light.visible = light.light_energy > 0.0


func _on_planted(at: Vector3, normal: Vector3, _speed: float) -> void:
	if _is_awake or at.y > _top:
		return
	var light := _glows[_next_glow]
	_next_glow = (_next_glow + 1) % GLOWS
	light.global_position = at + normal * 0.35
	light.light_energy = GLOW_ENERGY
	light.visible = true
