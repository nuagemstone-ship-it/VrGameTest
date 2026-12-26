class_name PlantKind
extends Resource
## Everything that makes one crop different from another. Save one .tres per crop.

const PLANT_SHADER := preload("res://shaders/plant.gdshader")
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")

@export var id: StringName = &"mushroom"
## A .glb whose first mesh is one closed shape with vertex colours. Its origin is the root.
@export var model: PackedScene
## Used when there is no model. Leave both empty for a stand-in mushroom.
@export var mesh: Mesh
@export var inside_color := Color(1.0, 0.72, 0.45)
@export var rind_color := Color(1.0, 0.95, 0.85)
@export_range(0.0, 3.0) var glow := 0.0
## Cave layer it sleeps with, or -1. See WakeWave.
@export_range(-1, 30) var sleeps := -1
## Cuts lower than this leave a stump this tall, so there is always something to regrow from.
@export var stump_height := 0.05
@export var regrow_seconds := 25.0
## From a seed in a bed.
@export var grow_seconds := 60.0
## Seeds a spot in a bed needs before it sprouts.
@export var seeds_needed := 2
## Seeds one full plant gives, however many pieces it is cut into. Cutting off half is enough for all of them.
@export var value := 3
@export var density := 350.0

var data: SliceMesh
var material: ShaderMaterial
var shape: ConcavePolygonShape3D
var bounds: AABB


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
	data.root_at_base()
	bounds = data.aabb()
	material = ShaderMaterial.new()
	material.shader = PLANT_SHADER
	material.set_shader_parameter(&"inside_color", inside_color)
	material.set_shader_parameter(&"rind_color", rind_color)
	material.set_shader_parameter(&"glow", glow)
	material.set_shader_parameter(&"sleeps", sleeps)
	var line := ShaderMaterial.new()
	line.shader = OUTLINE_SHADER
	material.next_pass = line
	shape = ConcavePolygonShape3D.new()
	shape.set_faces(data.faces())
