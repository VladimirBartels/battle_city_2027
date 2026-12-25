class_name RouteMap
extends RefCounted
## Ways of a tank over the field in half-tile steps, from everywhere to the cheapest of several goals.
## A place is the top left half tile of a tank, given as an index. The search is spread over several ticks,
## and until it is finished the result of the one before stays valid.

## Cost of one step on free ground.
const STEP: int = 10
const FAR: int = 1 << 30
const NO_GOAL: int = -1
## Places per row, with a border of closed places around the field.
const WIDTH: int = Stage.SIZE + 1
const COUNT: int = WIDTH * WIDTH
## By `Direction`.
const STEPS: Array[int] = [-WIDTH, 1, WIDTH, -1]

enum Ground { FREE, BRICK, STEEL, CLOSED }

## Highest price of the ground and highest extra price of a place. A step costs less than the number of levels.
const _MAX_PRICE: int = 127
const _LEVELS: int = 256

## Half tiles where the tank must not go.
var _forbidden: Dictionary[Vector2i, bool] = {}
## The field as it was at the last update.
var _cells: PackedByteArray = []
## `Ground` by half tile and by place.
var _half_tiles: PackedByteArray = []
var _places: PackedByteArray = []
## Extra price of every place in all searches, see `set_border`.
var _border: PackedInt32Array = []
## Half tiles that stop a bullet.
var _covers: PackedByteArray = []

# The finished search.
var _costs: PackedInt32Array = []
var _goals: PackedInt32Array = []
var _extra: PackedInt32Array = []
var _prices: Array[int] = [STEP, STEP, 0, 0]
# The running search. Entries of a level are valid only while the cost of the place is that level.
var _new_costs: PackedInt32Array = []
var _new_goals: PackedInt32Array = []
var _new_extra: PackedInt32Array = []
var _new_prices: Array[int] = [STEP, STEP, 0, 0]
# Places before this one are closed.
var _limit: int = 0
var _levels: Array[Array] = []
var _open_count: int = 0
var _level: int = 0
var _start: int = 0
# [cost, place, goal]
var _seeds: Array[Array] = []
var _next_seed: int = 0


func _init(field: Field, forbidden: Array[Vector2i]) -> void:
	for place: Vector2i in forbidden:
		_forbidden[place] = true
	for level: int in _LEVELS:
		_levels.append([])
	_half_tiles.resize(Stage.SIZE * Stage.SIZE)
	_covers.resize(Stage.SIZE * Stage.SIZE)
	_places.resize(COUNT)
	_places.fill(Ground.CLOSED)
	_costs.resize(COUNT)
	_costs.fill(FAR)
	_goals.resize(COUNT)
	_goals.fill(NO_GOAL)
	_extra.resize(COUNT)
	_border.resize(COUNT)
	_cells = field.cells.duplicate()
	for row: int in Stage.SIZE:
		for column: int in Stage.SIZE:
			_read_half_tile(column, row)
	for row: int in Stage.SIZE - 1:
		for column: int in Stage.SIZE - 1:
			_read_place(column, row)


static func to_index(place: Vector2i) -> int:
	return (place.y + 1) * WIDTH + place.x + 1


static func to_place(index: int) -> Vector2i:
	return Vector2i(index % WIDTH - 1, index / WIDTH - 1)


## The place nearest to a tank at `position`.
static func nearest(position: Vector2i) -> Vector2i:
	return (position + Vector2i.ONE * (Field.HALF_TILE / 2)) / Field.HALF_TILE


static func is_inside(place: Vector2i) -> bool:
	return place.x >= 0 and place.y >= 0 and place.x < Stage.SIZE - 1 and place.y < Stage.SIZE - 1


## Takes over what bullets and bonuses have changed.
func update(field: Field) -> void:
	if field.cells == _cells:
		return
	var changed: Dictionary[Vector2i, bool] = {}
	for row: int in Field.GRID:
		var first: int = row * Field.GRID
		if field.cells.slice(first, first + Field.GRID) == _cells.slice(first, first + Field.GRID):
			continue
		for column: int in Field.GRID:
			if field.cells[first + column] != _cells[first + column]:
				changed[Vector2i(column >> 1, row >> 1)] = true
	_cells = field.cells.duplicate()
	var touched: Dictionary[Vector2i, bool] = {}
	for half_tile: Vector2i in changed:
		_read_half_tile(half_tile.x, half_tile.y)
		for offset: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.UP, -Vector2i.ONE]:
			if is_inside(half_tile + offset):
				touched[half_tile + offset] = true
	for place: Vector2i in touched:
		_read_place(place.x, place.y)


func ground(place: Vector2i) -> Ground:
	return _places[to_index(place)] as Ground


## Whether a bullet can fly over all four half tiles of the place.
func is_open_for_bullets(place: Vector2i) -> bool:
	var first: int = place.y * Stage.SIZE + place.x
	return _covers[first] + _covers[first + 1] + _covers[first + Stage.SIZE] + _covers[first + Stage.SIZE + 1] == 0


## Makes every place above `row` more expensive, for all searches to come.
func set_border(row: int, price: int) -> void:
	_border.fill(0)
	for index: int in to_index(Vector2i(0, row)):
		_border[index] = mini(price, _MAX_PRICE)


## Begins a new search. A price of 0 closes the ground. No way leads over places above `first_row`.
func begin(start: Vector2i, brick_price: int, steel_price: int, first_row: int = 0) -> void:
	_limit = to_index(Vector2i(-1, first_row))
	_start = to_index(start)
	_new_prices = [STEP, mini(brick_price, _MAX_PRICE), mini(steel_price, _MAX_PRICE), 0]
	_new_costs.resize(COUNT)
	_new_costs.fill(FAR)
	_new_goals.resize(COUNT)
	_new_goals.fill(NO_GOAL)
	_new_extra = _border.duplicate()
	_seeds.clear()
	_next_seed = 0
	for level: Array in _levels:
		level.clear()
	_open_count = 0
	_level = 0


## Makes the places expensive where a tank would touch `area`, given in tile units.
func add_price(area: Rect2i, price: int) -> void:
	var from: Vector2i = (area.position - Vector2i.ONE * Field.TILE) / Field.HALF_TILE
	var to: Vector2i = (area.end - Vector2i.ONE) / Field.HALF_TILE
	for row: int in range(maxi(0, from.y), mini(Stage.SIZE - 2, to.y) + 1):
		for column: int in range(maxi(0, from.x), mini(Stage.SIZE - 2, to.x) + 1):
			var place: Vector2i = Vector2i(column, row)
			if Rect2i(place * Field.HALF_TILE, Vector2i.ONE * Field.TILE).intersects(area):
				var index: int = to_index(place)
				_new_extra[index] = mini(_new_extra[index] + price, _MAX_PRICE)


## A place worth driving to. The lower the cost, the longer a way to it may be.
func add_goal(place: Vector2i, cost: int, goal: int) -> void:
	if is_inside(place) and to_index(place) >= _limit and _new_prices[_places[to_index(place)]] > 0:
		_seeds.append([maxi(0, cost), to_index(place), goal])


## Goes on with the search over at most `limit` places. Returns true when it is finished.
func search(limit: int) -> bool:
	if _next_seed == 0:
		# The whole entry is compared, so the order does not depend on the sorting method.
		_seeds.sort()
	var left: int = limit
	while left > 0:
		if _open_count == 0:
			if _next_seed == _seeds.size():
				return _finish()
			_level = _seeds[_next_seed][0]
		if _new_costs[_start] + 2 * STEP < _level:
			# Everything on the way from here is known.
			return _finish()
		while _next_seed < _seeds.size() and _seeds[_next_seed][0] <= _level:
			var seed_index: int = _seeds[_next_seed][1]
			if _level < _new_costs[seed_index]:
				_new_costs[seed_index] = _level
				_new_goals[seed_index] = _seeds[_next_seed][2]
				_levels[_level % _LEVELS].append(seed_index)
				_open_count += 1
			_next_seed += 1
		var level: Array = _levels[_level % _LEVELS]
		while left > 0 and not level.is_empty():
			var index: int = level.pop_back()
			_open_count -= 1
			if _new_costs[index] != _level:
				continue
			left -= 1
			# What it costs to come here from a neighbor.
			var cost: int = _level + _new_prices[_places[index]] + _new_extra[index]
			for step: int in STEPS:
				var other: int = index + step
				if cost < _new_costs[other] and other >= _limit and _new_prices[_places[other]] > 0:
					_new_costs[other] = cost
					_new_goals[other] = _new_goals[index]
					_levels[cost % _LEVELS].append(other)
					_open_count += 1
		if level.is_empty():
			_level += 1
	return false


## Every place that can be reached from here without going above `first_row`, by index. Brick can be shot away.
func region(start: Vector2i, opens_steel: bool, first_row: int) -> Dictionary[int, bool]:
	var limit: int = to_index(Vector2i(-1, first_row))
	var hardest: int = Ground.STEEL if opens_steel else Ground.BRICK
	var result: Dictionary[int, bool] = {to_index(start): true}
	var open: Array[int] = [to_index(start)]
	while not open.is_empty():
		var index: int = open.pop_back()
		for step: int in STEPS:
			var other: int = index + step
			if other >= limit and _places[other] <= hardest and not result.has(other):
				result[other] = true
				open.append(other)
	return result


## Cost of the way from here to a goal, or FAR.
func cost_from(place: Vector2i) -> int:
	return _costs[to_index(place)] if is_inside(place) else FAR


## The same for a tank next to this place, which has to enter it first.
func cost_through(place: Vector2i) -> int:
	if not is_inside(place):
		return FAR
	var index: int = to_index(place)
	var price: int = _prices[_places[index]]
	return _costs[index] + price + _extra[index] if _costs[index] < FAR and price > 0 else FAR


func goal_from(place: Vector2i) -> int:
	return _goals[to_index(place)] if is_inside(place) else NO_GOAL


## Forgets the finished search.
func clear() -> void:
	_costs.fill(FAR)
	_goals.fill(NO_GOAL)


func _finish() -> bool:
	var costs: PackedInt32Array = _costs
	var goals: PackedInt32Array = _goals
	_costs = _new_costs
	_goals = _new_goals
	_new_costs = costs
	_new_goals = goals
	var extra: PackedInt32Array = _extra
	_extra = _new_extra
	_new_extra = extra
	_prices = _new_prices
	return true


func _read_half_tile(column: int, row: int) -> void:
	var found: Ground = Ground.FREE
	var covers: bool = false
	var first: int = row * 2 * Field.GRID + column * 2
	for cell: int in [first, first + 1, first + Field.GRID, first + Field.GRID + 1]:
		match _cells[cell]:
			Field.Terrain.BRICK:
				found = maxi(found, Ground.BRICK) as Ground
				covers = true
			Field.Terrain.STEEL:
				found = maxi(found, Ground.STEEL) as Ground
				covers = true
			Field.Terrain.WATER:
				found = Ground.CLOSED
			Field.Terrain.BASE:
				found = Ground.CLOSED
				covers = true
	if _forbidden.has(Vector2i(column, row)):
		found = Ground.CLOSED
	_half_tiles[row * Stage.SIZE + column] = found
	_covers[row * Stage.SIZE + column] = int(covers)


func _read_place(column: int, row: int) -> void:
	var first: int = row * Stage.SIZE + column
	_places[to_index(Vector2i(column, row))] = maxi(
		maxi(_half_tiles[first], _half_tiles[first + 1]),
		maxi(_half_tiles[first + Stage.SIZE], _half_tiles[first + Stage.SIZE + 1])
	)
