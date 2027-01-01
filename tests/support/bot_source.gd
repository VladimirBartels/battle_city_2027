extends CommandSource
## A simple player for full battles without chance: takes the nearest bonus it can reach, otherwise drives to the nearest enemy,
## shoots at enemies in line and at brick in the way, spares the base and its wall.

const THINK_INTERVAL: int = 8
const FAR: int = 1000000

## Without this the bot does not look for bonuses, but still takes one it happens to touch.
var wants_bonuses: bool = true

var _simulation: Simulation
var _index: int
var _wall: Rect2i
var _left: int = 0
var _goal: Vector2i
# Steps to the goal by half tile.
var _steps: PackedInt32Array = []


func _init(simulation: Simulation, index: int = 0) -> void:
	_simulation = simulation
	_index = index
	_wall = Rect2i(simulation.field.base_position, Vector2i.ONE * Field.TILE).grow(Field.HALF_TILE)


func next_command() -> TankCommand:
	var tank: Tank = _simulation.players[_index].tank
	if tank == null:
		_left = 0
		return TankCommand.new()
	for direction: int in [tank.direction, 0, 1, 2, 3]:
		if _sees_enemy(tank, direction):
			return TankCommand.new(direction if direction != tank.direction else Direction.NONE, true)
	_left -= 1
	if _left <= 0:
		_left = THINK_INTERVAL
		_choose_goal(tank)
	var place: Vector2i = _place_of(tank.position)
	var best: int = Direction.NONE
	var best_steps: int = _steps_from(place)
	for direction: int in 4:
		var steps: int = _steps_from(place + Direction.VECTORS[direction])
		if steps < best_steps:
			best = direction
			best_steps = steps
	if best == Direction.NONE:
		return TankCommand.new()
	return TankCommand.new(best, _simulation.field.is_breakable_ahead(tank.position, best) and not _aims_at_base(tank, best))


func _choose_goal(tank: Tank) -> void:
	if wants_bonuses and _choose_bonus(tank):
		return
	var nearest: int = FAR
	_goal = tank.position
	for other: Tank in _simulation.tanks:
		var offset: Vector2i = (other.position - tank.position).abs()
		if other.team == Tank.Team.ENEMY and offset.x + offset.y < nearest:
			nearest = offset.x + offset.y
			_goal = other.position
	_measure(_place_of(_goal))


## Returns whether there is one. Behind water it must not keep the bot from the others.
func _choose_bonus(tank: Tank) -> bool:
	# By name: the same bot also plays versions of the game without bonuses.
	var bonuses: Variant = _simulation.get("bonuses")
	if bonuses == null:
		return false
	# The distance, then the place, so that the order does not depend on the sorting method.
	var choices: Array[Array] = []
	for bonus: RefCounted in bonuses:
		var position: Vector2i = bonus.get("position")
		var offset: Vector2i = (position - tank.position).abs()
		choices.append([offset.x + offset.y, position])
	choices.sort()
	for choice: Array in choices:
		_goal = choice[1]
		_measure(_place_of(_goal))
		if _steps_from(_place_of(tank.position)) < FAR:
			return true
	return false


static func _place_of(position: Vector2i) -> Vector2i:
	return Vector2i((Vector2(position) / Field.HALF_TILE).round())


func _measure(goal: Vector2i) -> void:
	_steps.resize(Stage.SIZE * Stage.SIZE)
	_steps.fill(FAR)
	var queue: Array[Vector2i] = [goal]
	_steps[goal.y * Stage.SIZE + goal.x] = 0
	var next: int = 0
	while next < queue.size():
		var place: Vector2i = queue[next]
		next += 1
		for direction: Vector2i in Direction.VECTORS:
			var other: Vector2i = place + direction
			# In this order: most half tiles are met several times, and `_is_open` is the slow part.
			if _steps_from(other) == FAR and _is_open(other):
				_steps[other.y * Stage.SIZE + other.x] = _steps_from(place) + 1
				queue.append(other)


func _steps_from(place: Vector2i) -> int:
	return _steps[place.y * Stage.SIZE + place.x] if Rect2i(0, 0, Stage.SIZE, Stage.SIZE).has_point(place) else FAR


func _is_open(place: Vector2i) -> bool:
	if not Rect2i(0, 0, Stage.SIZE - 1, Stage.SIZE - 1).has_point(place):
		return false
	if _wall.intersects(Rect2i(place * Field.HALF_TILE, Vector2i.ONE * Field.TILE)):
		return false
	for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		var cell: Vector2i = (place + corner) * 2
		if _simulation.field.terrain_at(cell.x, cell.y) in [Field.Terrain.STEEL, Field.Terrain.WATER]:
			return false
	return true


func _sees_enemy(tank: Tank, direction: int) -> bool:
	var line: Rect2i = _line(tank, direction)
	for other: Tank in _simulation.tanks:
		if other.team == Tank.Team.ENEMY and other.rect().intersects(line):
			var between: Rect2i = line.intersection(Rect2i(tank.position, Vector2i.ONE).merge(other.rect()))
			return not between.intersects(_wall) and not _has_steel(between)
	return false


func _aims_at_base(tank: Tank, direction: int) -> bool:
	return _line(tank, direction).intersects(_wall)


## What a bullet passes on its way to the border.
func _line(tank: Tank, direction: int) -> Rect2i:
	var end: Vector2i = tank.center() + Direction.VECTORS[direction] * Field.SIZE
	var center: Vector2i = tank.center()
	var line: Rect2i = Rect2i(center.min(end), (end - center).abs()).grow(Field.CELL)
	return line.intersection(Rect2i(0, 0, Field.SIZE, Field.SIZE))


func _has_steel(area: Rect2i) -> bool:
	for row: int in range(area.position.y / Field.CELL, (area.end.y - 1) / Field.CELL + 1):
		for column: int in range(area.position.x / Field.CELL, (area.end.x - 1) / Field.CELL + 1):
			if _simulation.field.terrain_at(column, row) == Field.Terrain.STEEL:
				return true
	return false
