class_name ToonLook
extends RefCounted
## Gives a model without materials the shared toon paint and outline.

static var _paint: ShaderMaterial


static func paint() -> ShaderMaterial:
	if _paint == null:
		var line := ShaderMaterial.new()
		line.shader = preload("res://shaders/outline.gdshader")
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/toon.gdshader")
		_paint.next_pass = line
	return _paint


static func apply(node: Node3D, with := paint()) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = with
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = with
