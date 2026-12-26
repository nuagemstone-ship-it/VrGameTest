class_name PlantKind
extends Resource
## Everything that makes one crop different from another. The game's own are in PlantKinds.

const PLANT_SHADER := preload("res://shaders/plant.gdshader")
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")

@export var id: StringName = &"mushroom"
## A .glb whose first mesh is one closed shape with vertex colours. Its origin is the root:
## the plant stands on it, or hangs from it.
@export var model: PackedScene
## Used when there is no model. Leave both empty for a stand-in mushroom.
@export var mesh: Mesh
@export var inside_color := Color(1.0, 0.72, 0.45)
@export var rind_color := Color(1.0, 0.95, 0.85)
## What its seeds look like round the wrist.
@export var seed_color := Color(1.0, 0.5, 0.35)
## Shine of the whole surface. Parts marked in the model glow anyway.
@export_range(0.0, 3.0) var glow := 0.0
## Cave layer it sleeps with, or -1. See WakeWave.
@export_range(-1, 30) var sleeps := -1
## How small it is while it sleeps.
@export var asleep_size := 0.35
## One cut piece is one seed, up to this many per plant until it has grown back.
@export var most_seeds := 6
@export var regrow_seconds := 40.0
## Cuts nearer to the root than this leave a stump this long, so there is always something to regrow from.
@export var stump_height := 0.06
## Slowest stroke that cuts it. Slower ones ring and bounce off.
@export var min_speed := 0.0
## Flies to the hand however long the piece is.
@export var always_flies := false
## Grows back evenly along its length instead of popping up at the end.
@export var steady := false
## Its juice makes the blade shine.
@export var lights_blade := false
@export var bed_scale := 1.5
@export var density := 350.0

var data: SliceMesh
var material: ShaderMaterial
var shape: ConcavePolygonShape3D
var bounds: AABB
## 1 if it stands on its root, -1 if it hangs from it.
var up := 1.0


## True if a stroke is too slow for this plant: it rings and the blade bounces off.
func blunts(velocity: Vector3, swing: int, knife: Knife) -> bool:
	if velocity.length() >= min_speed or knife == null:
		return false
	knife.bounce_off(swing)
	return true


## Reads the model once. Plants and pieces of this kind share the result.
func prepare() -> void:
	if data != null:
		return
	if model != null:
		var scene := model.instantiate()
		for child: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			mesh = child.mesh
			break
		scene.free()
	if mesh == null:
		mesh = Placeholder.mushroom()
	data = SliceMesh.from_mesh(mesh)
	data.root_at_origin()
	bounds = data.aabb()
	up = signf(bounds.get_center().y)
	material = ShaderMaterial.new()
	material.shader = PLANT_SHADER
	material.set_shader_parameter(&"inside_color", inside_color)
	material.set_shader_parameter(&"rind_color", rind_color)
	material.set_shader_parameter(&"glow", glow)
	material.set_shader_parameter(&"sleeps", sleeps)
	var line := ShaderMaterial.new()
	line.shader = OUTLINE_SHADER
	material.next_pass = line
	# The plant shader reads the inside marker, so the whole plant is drawn from the same data as its pieces.
	mesh = data.to_mesh(material)
	shape = ConcavePolygonShape3D.new()
	shape.set_faces(data.faces())
