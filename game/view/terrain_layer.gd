class_name TerrainLayer
extends Node3D
## All items of one terrain kind. Each mesh of the source scene is drawn by one MultiMesh.

var _multimeshes: Array[MultiMesh] = []
## Transform of every item, separately for each of `_multimeshes`.
var _transforms: Array[Array] = []
## Instance index by place on the field, hidden items as well.
var _indices: Dictionary[Vector2i, int] = {}
var _visible: Dictionary[Vector2i, bool] = {}


## `places`: item coordinates in steps of `step` meters. Empty `colors`: no tints.
## `spare_places`: more places where items can be shown later, hidden at first.
func _init(
	scene: PackedScene, places: Array[Vector2i], step: float, colors: PackedColorArray = [],
	spare_places: Array[Vector2i] = []
) -> void:
	# Terrain does not move, so it needs no motion smoothing.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for place: Vector2i in places + spare_places:
		if not _indices.has(place):
			_indices[place] = _indices.size()
			_visible[place] = true
	var source: Node3D = scene.instantiate()
	_add_meshes(source, Transform3D.IDENTITY, _indices.keys(), step, colors)
	source.free()
	for place: Vector2i in spare_places:
		if not places.has(place):
			remove(place)


## Whether the item at this place is visible.
func has(place: Vector2i) -> bool:
	return _visible.has(place)


## Hides the item at this place, if there is one.
func remove(place: Vector2i) -> void:
	if _visible.erase(place):
		for multimesh: MultiMesh in _multimeshes:
			multimesh.set_instance_transform(_indices[place], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## Shows the item at this place again. The place must be among those given at creation.
func restore(place: Vector2i) -> void:
	if not _visible.has(place):
		_visible[place] = true
		for index: int in _multimeshes.size():
			_multimeshes[index].set_instance_transform(_indices[place], _transforms[index][_indices[place]])


func _add_meshes(
	node: Node3D, parent: Transform3D, places: Array[Vector2i], step: float, colors: PackedColorArray
) -> void:
	var local: Transform3D = parent * node.transform
	var source: MeshInstance3D = node as MeshInstance3D
	if source != null and source.mesh != null:
		var multimesh: MultiMesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = not colors.is_empty()
		multimesh.mesh = source.mesh
		multimesh.instance_count = places.size()
		var transforms: Array[Transform3D] = []
		for index: int in places.size():
			var place: Vector2i = places[index]
			var origin: Vector3 = Vector3(place.x + 0.5, 0.0, place.y + 0.5) * step
			transforms.append(Transform3D(Basis.IDENTITY, origin) * local)
			multimesh.set_instance_transform(index, transforms[index])
			if not colors.is_empty():
				multimesh.set_instance_color(index, colors[(place.x * 7 + place.y * 5) % colors.size()])
		_multimeshes.append(multimesh)
		_transforms.append(transforms)
		var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = source.material_override
		instance.cast_shadow = source.cast_shadow
		add_child(instance)
	for child: Node in node.get_children():
		if child is Node3D:
			_add_meshes(child as Node3D, local, places, step, colors)
