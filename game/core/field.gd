class_name Field
extends RefCounted
## Поле с шагом в четверть клетки. Координаты целые: клетка = 256 долей, ячейка = 64.
##
## Путь танка и снаряда проверяется слоями: слой это ряд ячеек поперёк направления движения.

enum Terrain { EMPTY, BRICK, STEEL, WATER, FOREST, ICE, BASE }

const TILE: int = 256
const HALF_TILE: int = 128
const CELL: int = 64
## Ячеек по стороне поля.
const GRID: int = Stage.SIZE * 2
const SIZE: int = GRID * CELL

## `Terrain` каждой ячейки, строка за строкой.
var cells: PackedByteArray = []
var base_alive: bool = true
## Левый верхний угол базы.
var base_position: Vector2i


func _init(stage: Stage) -> void:
	cells.resize(GRID * GRID)
	for row: int in GRID:
		for column: int in GRID:
			# Порядок символов в Stage.SYMBOLS совпадает с Terrain.
			cells[row * GRID + column] = Stage.SYMBOLS.find(stage.rows[row >> 1][column >> 1])
	base_position = stage.find_base() * HALF_TILE


func terrain_at(column: int, row: int) -> Terrain:
	return cells[row * GRID + column] as Terrain


## Свободно ли место танка с левым верхним углом в `position`. Другие танки не учитываются.
func is_free(position: Vector2i) -> bool:
	if position.x < 0 or position.y < 0 or position.x > SIZE - TILE or position.y > SIZE - TILE:
		return false
	for row: int in range(position.y / CELL, (position.y + TILE - 1) / CELL + 1):
		for column: int in range(position.x / CELL, (position.x + TILE - 1) / CELL + 1):
			if _blocks_tank(terrain_at(column, row)):
				return false
	return true


## Граница льда считается льдом: центр выровненного танка всегда лежит на стыке полуклеток.
func is_ice(point: Vector2i) -> bool:
	for row: int in [(point.y - 1) / CELL, point.y / CELL]:
		for column: int in [(point.x - 1) / CELL, point.x / CELL]:
			if terrain_at(column, row) == Terrain.ICE:
				return true
	return false


## Сколько из `distance` может проехать танк, если мешает только местность и край поля.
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


## Слой, в который войдёт кромка `edge` при движении в направлении `direction`.
static func first_layer(edge: int, direction: int) -> int:
	return edge / CELL if Direction.is_forward(direction) else (edge + CELL - 1) / CELL - 1


## Расстояние от кромки до ближней границы слоя, 0 если кромка уже внутри.
static func layer_distance(edge: int, layer: int, direction: int) -> int:
	return maxi(0, layer * CELL - edge if Direction.is_forward(direction) else edge - (layer + 1) * CELL)


static func has_layer(layer: int) -> bool:
	return layer >= 0 and layer < GRID


## Индекс в `cells` по номеру слоя и месту ячейки в нём.
static func layer_cell(layer: int, lane: int, direction: int) -> int:
	return lane * GRID + layer if Direction.is_horizontal(direction) else layer * GRID + lane


func remove_brick(cell: int) -> void:
	if cells[cell] == Terrain.BRICK:
		cells[cell] = Terrain.EMPTY


## Сталь убирается целой полуклеткой.
func remove_steel(cell: int) -> void:
	var column: int = cell % GRID & ~1
	var row: int = cell / GRID & ~1
	for index: int in [row * GRID + column, row * GRID + column + 1, (row + 1) * GRID + column, (row + 1) * GRID + column + 1]:
		if cells[index] == Terrain.STEEL:
			cells[index] = Terrain.EMPTY


static func _blocks_tank(terrain: Terrain) -> bool:
	return terrain == Terrain.BRICK or terrain == Terrain.STEEL or terrain == Terrain.WATER or terrain == Terrain.BASE
