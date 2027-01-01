class_name Bonus
extends RefCounted
## Bonus on the field. Position is the top left corner in tile units, the size is one tile.

enum Type { STAR, GRENADE, CLOCK, SHOVEL, TANK, HELMET }

var id: int
var type: Type
var position: Vector2i
## For how many more ticks it can be taken. 0 for no limit, as long as no flashing enemy has arrived after it.
var time_left: int = 0


func _init(p_id: int, p_type: Type, p_position: Vector2i) -> void:
	id = p_id
	type = p_type
	position = p_position


func center() -> Vector2i:
	return position + Vector2i.ONE * Field.HALF_TILE


func rect() -> Rect2i:
	return Rect2i(position, Vector2i.ONE * Field.TILE)


## `weights` by `Type`. One draw of `generator`.
static func draw_type(weights: PackedInt32Array, generator: RandomNumberGenerator) -> Type:
	var total: int = 0
	for weight: int in weights:
		total += weight
	var left: int = generator.randi_range(0, total - 1)
	var type: int = 0
	while left >= weights[type]:
		left -= weights[type]
		type += 1
	return type as Type


## Places at half-tile steps where a tank fits and which can be reached from one of `starts`. Brick does not
## block the way, because it can be shot away. Other tanks are ignored. Row by row, whatever the order of `starts`.
static func find_places(field: Field, starts: Array[Vector2i]) -> Array[Vector2i]:
	var reached: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = starts.duplicate()
	while not queue.is_empty():
		var place: Vector2i = queue.pop_back()
		if reached.has(place) or not field.is_free(place, true):
			continue
		reached[place] = true
		for direction: Vector2i in Direction.VECTORS:
			queue.append(place + direction * Field.HALF_TILE)
	var places: Array[Vector2i] = []
	for row: int in Stage.SIZE:
		for column: int in Stage.SIZE:
			var place: Vector2i = Vector2i(column, row) * Field.HALF_TILE
			if reached.has(place) and field.is_free(place):
				places.append(place)
	return places


func state_numbers() -> PackedInt64Array:
	return [id, type, position.x, position.y, time_left]
