@tool
class_name PlaygroundBlock
extends StaticBody3D
## A solid toon box for the movement playground. It builds its own mesh and shape from `size`.

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

## Blocks of the same colour share a material.
static var _paints := {}

@export var size := Vector3.ONE:
	set(value):
		size = value
		if is_node_ready():
			_build()
@export var color := Color(0.62, 0.66, 0.78):
	set(value):
		color = value
		if is_node_ready():
			_build()

var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_shape = CollisionShape3D.new()
	add_child(_mesh)
	add_child(_shape)
	_build()


func _build() -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh.mesh = box
	_mesh.material_override = _paint(color)
	var solid := BoxShape3D.new()
	solid.size = size
	_shape.shape = solid


static func _paint(c: Color) -> ShaderMaterial:
	if not _paints.has(c):
		var line := ShaderMaterial.new()
		line.shader = OUTLINE
		line.set_shader_parameter("thickness", 0.012)
		var paint := ShaderMaterial.new()
		paint.shader = TOON
		paint.set_shader_parameter("albedo", c)
		paint.set_shader_parameter("grid", 0.5)
		paint.next_pass = line
		_paints[c] = paint
	return _paints[c]
