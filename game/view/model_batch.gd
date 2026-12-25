class_name ModelBatch
extends Node3D
## Many copies of one scene, each at its own place. Every mesh of the scene is drawn by one MultiMesh.

const NOWHERE: Transform3D = Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var _multimeshes: Array[MultiMesh] = []
## Transform of each mesh within the scene.
var _mesh_transforms: Array[Transform3D] = []


## `colors`: a tint for every copy, or empty.
func _init(scene: PackedScene, transforms: Array[Transform3D], colors: PackedColorArray = []) -> void:
	# The copies do not move like tanks, so they need no motion smoothing.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var source: Node3D = scene.instantiate()
	_add_meshes(source, Transform3D.IDENTITY, transforms.size(), colors)
	source.free()
	for index: int in transforms.size():
		place_copy(index, transforms[index])


func place_copy(index: int, place: Transform3D) -> void:
	for mesh: int in _multimeshes.size():
		_multimeshes[mesh].set_instance_transform(index, place * _mesh_transforms[mesh])


func hide_copy(index: int) -> void:
	for multimesh: MultiMesh in _multimeshes:
		multimesh.set_instance_transform(index, NOWHERE)


func _add_meshes(node: Node3D, parent: Transform3D, count: int, colors: PackedColorArray) -> void:
	var local: Transform3D = parent * node.transform
	var source: MeshInstance3D = node as MeshInstance3D
	if source != null and source.mesh != null:
		var multimesh: MultiMesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = not colors.is_empty()
		multimesh.mesh = source.mesh
		multimesh.instance_count = count
		for index: int in colors.size():
			multimesh.set_instance_color(index, colors[index])
		_multimeshes.append(multimesh)
		_mesh_transforms.append(local)
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = source.material_override
		instance.cast_shadow = source.cast_shadow
		add_child(instance)
	for child: Node in node.get_children():
		if child is Node3D:
			_add_meshes(child as Node3D, local, count, colors)
