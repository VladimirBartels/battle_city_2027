class_name TerrainLayer
extends ModelBatch
## All items of one terrain kind.

## Transform of every item, hidden ones as well.
var _transforms: Array[Transform3D] = []
## Index of the item by place on the field.
var _indices: Dictionary[Vector2i, int] = {}
var _visible: Dictionary[Vector2i, bool] = {}


## `places`: item coordinates in steps of `step` meters. Empty `colors`: no tints.
## `spare_places`: more places where items can be shown later, hidden at first.
func _init(
	scene: PackedScene, places: Array[Vector2i], step: float, colors: PackedColorArray = [],
	spare_places: Array[Vector2i] = []
) -> void:
	var tints: PackedColorArray = []
	for place: Vector2i in places + spare_places:
		if not _indices.has(place):
			_indices[place] = _indices.size()
			_visible[place] = true
			_transforms.append(Transform3D(Basis.IDENTITY, Vector3(place.x + 0.5, 0.0, place.y + 0.5) * step))
			if not colors.is_empty():
				tints.append(colors[(place.x * 7 + place.y * 5) % colors.size()])
	super(scene, _transforms, tints)
	for place: Vector2i in spare_places:
		if not places.has(place):
			remove(place)


## Whether the item at this place is visible.
func has(place: Vector2i) -> bool:
	return _visible.has(place)


## Hides the item at this place, if there is one.
func remove(place: Vector2i) -> void:
	if _visible.erase(place):
		hide_copy(_indices[place])


## Shows the item at this place again. The place must be among those given at creation.
func restore(place: Vector2i) -> void:
	if not _visible.has(place):
		_visible[place] = true
		place_copy(_indices[place], _transforms[_indices[place]])
