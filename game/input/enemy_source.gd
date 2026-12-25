class_name EnemySource
extends CommandSource
## The computer driving one enemy: goes straight, turns when blocked and now and then at half-tile borders,
## prefers the way to the base, shoots at random intervals.

const NOT_HOLDING: int = -1

var _tank: Tank
var _simulation: Simulation
var _behavior: EnemyBehavior
var _generator: RandomNumberGenerator
var _shot_left: int
## Ticks to keep shooting at the obstacle ahead.
var _hold_left: int = NOT_HOLDING
## Half tile along the movement direction in the previous tick.
var _last_half_tile: int


func _init(tank: Tank, simulation: Simulation, behavior: EnemyBehavior, generator: RandomNumberGenerator) -> void:
	_tank = tank
	_simulation = simulation
	_behavior = behavior
	_generator = generator
	_shot_left = _random_shot_interval()
	_last_half_tile = _half_tile()


func next_command() -> TankCommand:
	var direction: int = _next_direction()
	_shot_left -= 1
	var fire: bool = _shot_left == 0
	if fire:
		_shot_left = _random_shot_interval()
	return TankCommand.new(direction, fire)


## What it remembers from tick to tick, see `Simulation.state_numbers`.
func state_numbers() -> PackedInt64Array:
	return [_shot_left, _hold_left, _last_half_tile]


func _next_direction() -> int:
	var half_tile: int = _half_tile()
	var crossed_border: bool = half_tile != _last_half_tile
	_last_half_tile = half_tile
	if _free_distance(_tank.position, _tank.direction) > 0:
		_hold_left = NOT_HOLDING
		if not crossed_border or _generator.randi_range(1, 100) > _behavior.turn_chance:
			return _tank.direction
	elif _is_target_ahead(_tank.position, _tank.direction):
		if _hold_left == NOT_HOLDING:
			_hold_left = _generator.randi_range(_behavior.min_hold_time, _behavior.max_hold_time)
		if _hold_left > 0:
			_hold_left -= 1
			return _tank.direction
	_hold_left = NOT_HOLDING
	return _choose_direction()


# Every direction with a way out gets a weight above zero, so sooner or later it is chosen.
func _choose_direction() -> int:
	var weights: Array[int] = []
	var total: int = 0
	for direction: int in Direction.VECTORS.size():
		weights.append(_weigh(direction))
		total += weights[direction]
	if total == 0:
		# Locked in by steel, water or other tanks: wait.
		return _tank.direction
	var pick: int = _generator.randi_range(1, total)
	for direction: int in weights.size():
		pick -= weights[direction]
		if pick <= 0:
			if direction != _tank.direction:
				# The turn changes the axis, so the old number would look like a crossed border.
				_last_half_tile = _half_tile(direction)
			return direction
	return _tank.direction


func _weigh(direction: int) -> int:
	var place: Vector2i = TankMotion.turned_position(_tank, direction, _simulation.field, _simulation.tanks)
	var distance: int = _free_distance(place, direction)
	if distance == 0:
		return _behavior.breakable_weight if _is_target_ahead(place, direction) else 0
	if distance < Field.CELL:
		# Just a gap: turning there would only make the tank twitch.
		return 1
	if direction == (_tank.direction + 2) % 4:
		return _behavior.back_weight
	var forward: Vector2i = Direction.VECTORS[direction]
	var offset: Vector2i = _simulation.field.base_position - _tank.position
	if offset.x * forward.x + offset.y * forward.y >= Field.HALF_TILE:
		return _behavior.toward_base_weight
	return _behavior.other_weight


func _free_distance(place: Vector2i, direction: int) -> int:
	return TankMotion.free_distance(_tank, place, direction, Field.CELL, _simulation.field, _simulation.tanks)


# Whether a shot from this place makes sense: brick, the base or a player's tank right in front.
func _is_target_ahead(place: Vector2i, direction: int) -> bool:
	var next: Rect2i = Rect2i(place + Direction.VECTORS[direction], Vector2i.ONE * Field.TILE)
	for other: Tank in _simulation.tanks:
		if other != _tank and other.rect().intersects(next):
			return other.team != _tank.team
	return _simulation.field.is_breakable_ahead(place, direction)


func _half_tile(direction: int = _tank.direction) -> int:
	return (_tank.position.x if Direction.is_horizontal(direction) else _tank.position.y) / Field.HALF_TILE


func _random_shot_interval() -> int:
	return _generator.randi_range(_behavior.min_shot_interval, _behavior.max_shot_interval)
