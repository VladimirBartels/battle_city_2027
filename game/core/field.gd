class_name Field
extends RefCounted
## Field with a quarter-tile grid. Coordinates are integers: tile = 256 units, cell = 64.
##
## Tank and bullet paths are checked by layers: a layer is a row of cells across the movement direction.

enum Terrain { EMPTY, BRICK, STEEL, WATER, FOREST, ICE, BASE }

const TILE: int = 256
const HALF_TILE: int = 128
const CELL: int = 64
## Cells per side of the field.
const GRID: int = Stage.SIZE * 2
const SIZE: int = GRID * CELL

## `Terrain` of every cell, row by row.
var cells: PackedByteArray = []
var base_alive: bool = true
## Top left corner of the base.
var base_position: Vector2i


func _init(stage: Stage) -> void:
	cells.resize(GRID * GRID)
	for row: int in GRID:
		for column: int in GRID:
			# The symbol order in Stage.SYMBOLS matches Terrain.
			cells[row * GRID + column] = Stage.SYMBOLS.find(stage.rows[row >> 1][column >> 1])
	base_position = stage.find_base() * HALF_TILE


func terrain_at(column: int, row: int) -> Terrain:
	return cells[row * GRID + column] as Terrain


## Whether a tank with its top left corner at `position` fits there. Other tanks are ignored.
## With `through_brick`, brick does not count as an obstacle.
func is_free(position: Vector2i, through_brick: bool = false) -> bool:
	if position.x < 0 or position.y < 0 or position.x > SIZE - TILE or position.y > SIZE - TILE:
		return false
	for row: int in range(position.y / CELL, (position.y + TILE - 1) / CELL + 1):
		for column: int in range(position.x / CELL, (position.x + TILE - 1) / CELL + 1):
			var terrain: Terrain = terrain_at(column, row)
			if _blocks_tank(terrain) and not (through_brick and terrain == Terrain.BRICK):
				return false
	return true


## The edge of ice counts as ice: the center of a snapped tank always lies where half tiles meet.
func is_ice(point: Vector2i) -> bool:
	for row: int in [(point.y - 1) / CELL, point.y / CELL]:
		for column: int in [(point.x - 1) / CELL, point.x / CELL]:
			if terrain_at(column, row) == Terrain.ICE:
				return true
	return false


## How much of `distance` a tank can drive if only terrain and the field border block it.
func free_distance(position: Vector2i, direction: int, distance: int) -> int:
	var horizontal: bool = Direction.is_horizontal(direction)
	var side: int = position.y if horizontal else position.x
	var edge: int = position.x if horizontal else position.y
	if Direction.is_forward(direction):
		edge += TILE
	var layer: int = first_layer(edge, direction)
	while layer_distance(edge, layer, direction) < distance:
		if not has_layer(layer):
			return layer_distance(edge, layer, direction)
		for lane: int in range(side / CELL, (side + TILE - 1) / CELL + 1):
			if _blocks_tank(cells[layer_cell(layer, lane, direction)] as Terrain):
				return layer_distance(edge, layer, direction)
		layer += 1 if Direction.is_forward(direction) else -1
	return distance


## Whether a bullet can help a tank that stands right before an obstacle: only brick or the base is in its way.
func is_breakable_ahead(position: Vector2i, direction: int) -> bool:
	var horizontal: bool = Direction.is_horizontal(direction)
	var side: int = position.y if horizontal else position.x
	var edge: int = position.x if horizontal else position.y
	if Direction.is_forward(direction):
		edge += TILE
	var layer: int = first_layer(edge, direction)
	if not has_layer(layer):
		return false
	var found: bool = false
	for lane: int in range(side / CELL, (side + TILE - 1) / CELL + 1):
		var terrain: Terrain = cells[layer_cell(layer, lane, direction)] as Terrain
		if terrain == Terrain.STEEL or terrain == Terrain.WATER:
			return false
		found = found or terrain == Terrain.BRICK or terrain == Terrain.BASE
	return found


## Layer that the edge `edge` enters when moving in `direction`.
static func first_layer(edge: int, direction: int) -> int:
	return edge / CELL if Direction.is_forward(direction) else (edge + CELL - 1) / CELL - 1


## Distance from the edge to the near side of the layer, 0 if the edge is already inside.
static func layer_distance(edge: int, layer: int, direction: int) -> int:
	return maxi(0, layer * CELL - edge if Direction.is_forward(direction) else edge - (layer + 1) * CELL)


static func has_layer(layer: int) -> bool:
	return layer >= 0 and layer < GRID


## Index in `cells` by layer number and the cell's place in the layer.
static func layer_cell(layer: int, lane: int, direction: int) -> int:
	return lane * GRID + layer if Direction.is_horizontal(direction) else layer * GRID + lane


func remove_brick(cell: int) -> void:
	if cells[cell] == Terrain.BRICK:
		cells[cell] = Terrain.EMPTY


## Steel is removed by whole half tiles.
func remove_steel(cell: int) -> void:
	for index: int in half_tile_cells(Vector2i(cell % GRID, cell / GRID) / 2):
		if cells[index] == Terrain.STEEL:
			cells[index] = Terrain.EMPTY


## Fills a whole half tile, whatever was there. `place` is in half tiles.
func fill(place: Vector2i, terrain: Terrain) -> void:
	for index: int in half_tile_cells(place):
		cells[index] = terrain


## Indices in `cells` of the four cells of a half tile.
static func half_tile_cells(place: Vector2i) -> PackedInt32Array:
	var first: int = place.y * 2 * GRID + place.x * 2
	return [first, first + 1, first + GRID, first + GRID + 1]


static func _blocks_tank(terrain: Terrain) -> bool:
	return terrain == Terrain.BRICK or terrain == Terrain.STEEL or terrain == Terrain.WATER or terrain == Terrain.BASE
