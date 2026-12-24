extends "res://tests/support/base_test.gd"
## Основа тестов симуляции: пустая карта, на которую тест ставит местность, и управление танками.
## Числа баланса заданы здесь, поэтому тесты не зависят от подбора в game/data.

const TILE: int = Field.TILE
const HALF: int = Field.HALF_TILE
const CELL: int = Field.CELL
## База стоит в столбце 12, строках 24 и 25. Игроки в (8, 24) и (16, 24), в полуклетках.
const SPEED: int = 12
const SLOW: int = 32
const FAST: int = 64

var balance: Balance = _make_balance()
var stage: Stage = make_stage()
var simulation: Simulation


static func make_stage() -> Stage:
	var result: Stage = Stage.new()
	for row: int in Stage.SIZE:
		result.rows.append(".".repeat(Stage.SIZE))
	result.enemy_spawns = [Vector2i(0, 0), Vector2i(12, 0), Vector2i(24, 0)]
	result.player_spawns = [Vector2i(8, 24), Vector2i(16, 24)]
	fill(result, "E", Rect2i(12, 24, 2, 2))
	return result


## Заполняет прямоугольник в полуклетках.
static func fill(target: Stage, symbol: String, area: Rect2i) -> void:
	for row: int in range(area.position.y, area.end.y):
		for column: int in range(area.position.x, area.end.x):
			target.rows[row][column] = symbol


func put(symbol: String, column: int, row: int, width: int = 1, height: int = 1) -> void:
	fill(stage, symbol, Rect2i(column, row, width, height))


## Создаёт симуляцию и ставит первого игрока в `position` (доли клетки).
func start(position: Vector2i, direction: int, stars: int = 0, player_count: int = 1) -> Tank:
	simulation = Simulation.new(stage, balance, player_count)
	var tank: Tank = simulation.tanks[0]
	tank.position = position
	tank.direction = direction
	tank.stars = stars
	return tank


func add_enemy(position: Vector2i, direction: int, stars: int = 0) -> Tank:
	var tank: Tank = simulation.add_tank(Tank.Team.ENEMY, position, direction, SPEED)
	tank.stars = stars
	return tank


## Одна и та же команда первому танку `ticks` раз.
func drive(direction: int, ticks: int = 1, fire: bool = false) -> void:
	for tick: int in ticks:
		simulation.tick({0: TankCommand.new(direction, fire)})


## Танки с этими номерами стреляют в одном тике, стоя на месте.
func shoot(ids: Array[int] = [0]) -> void:
	var commands: Dictionary[int, TankCommand] = {}
	for id: int in ids:
		commands[id] = TankCommand.new(Direction.NONE, true)
	simulation.tick(commands)


## Ждёт, пока все снаряды исчезнут, и возвращает все попадания, включая попадания текущего тика.
func wait_for_hits() -> Array[GameEvent]:
	var hits: Array[GameEvent] = events_of(GameEvent.Type.BULLET_HIT)
	for tick: int in 1000:
		if simulation.bullets.is_empty():
			break
		simulation.tick({})
		hits.append_array(events_of(GameEvent.Type.BULLET_HIT))
	return hits


func events_of(type: GameEvent.Type) -> Array[GameEvent]:
	return simulation.events.filter(func(event: GameEvent) -> bool: return event.type == type)


func surfaces(hits: Array[GameEvent]) -> Array:
	return hits.map(func(event: GameEvent) -> int: return event.surface)


## Прямоугольник поля в ячейках: символ на ячейку, строки сверху вниз.
func cells(column: int, row: int, width: int, height: int) -> PackedStringArray:
	var result: PackedStringArray = []
	for y: int in range(row, row + height):
		var line: String = ""
		for x: int in range(column, column + width):
			line += Stage.SYMBOLS[simulation.field.terrain_at(x, y)]
		result.append(line)
	return result


## Полное состояние для сравнения двух прогонов.
static func snapshot(source: Simulation) -> Array:
	var result: Array = [source.state, source.field.cells.duplicate(), source.field.base_alive]
	for tank: Tank in source.tanks:
		result.append([tank.id, tank.position, tank.direction, tank.stars, tank.is_driving, tank.slide_left])
	for bullet: Bullet in source.bullets:
		result.append([bullet.id, bullet.owner_id, bullet.position, bullet.direction, bullet.speed])
	for event: GameEvent in source.events:
		result.append([event.type, event.position, event.tank_id, event.surface])
	return result


static func _make_balance() -> Balance:
	var result: Balance = Balance.new()
	result.player_speed = SPEED
	result.slide_distance = TILE
	result.bullet_speed = [SLOW, FAST, FAST, FAST]
	result.bullet_limit = [1, 1, 2, 2]
	result.brick_depth = [1, 1, 1, 2]
	result.pierces_steel = [false, false, false, true]
	return result
