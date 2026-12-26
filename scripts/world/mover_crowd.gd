class_name MoverCrowd
extends MultiMeshInstance3D
## Draws many Movers with the same model at once, because every draw call counts on the headset.

var _movers: Array[Mover] = []
var _model: Transform3D


## `model_place`: where the model sits inside each Mover.
func draw(movers: Array[Mover], mesh: Mesh, material: Material, model_place := Transform3D.IDENTITY) -> void:
	_movers = movers
	_model = model_place
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = movers.size()
	material_override = material
	for i in movers.size():
		movers[i].changed.connect(_place.bind(i))


func _ready() -> void:
	for i in _movers.size():
		_place(i)


func _place(i: int) -> void:
	if is_inside_tree() and _movers[i].is_inside_tree():
		multimesh.set_instance_transform(i, global_transform.affine_inverse() * _movers[i].global_transform * _model)
		multimesh.set_instance_color(i, _movers[i].tint)
