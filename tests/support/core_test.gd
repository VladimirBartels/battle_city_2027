extends "res://tests/support/base_test.gd"
## Base of the simulation tests: an empty stage on which a test puts terrain, and tank control.
## Balance numbers are set here, so the tests do not depend on tuning in game/data.

const TILE: int = Field.TILE
const HALF: int = Field.HALF_TILE
const CELL: int = Field.CELL
## The base is in column 12, rows 24 and 25. Players are at (8, 24) and (16, 24), in half tiles.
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
	result.enemies = "B".repeat(Stage.ENEMY_COUNT)
	fill(result, "E", Rect2i(12, 24, 2, 2))
	return result


static func make_generator(generator_seed: int = 1) -> RandomNumberGenerator:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.seed = generator_seed
	return generator


## Fills a rectangle given in half tiles.
static func fill(target: Stage, symbol: String, area: Rect2i) -> void:
	for row: int in range(area.position.y, area.end.y):
		for column: int in range(area.position.x, area.end.x):
			target.rows[row][column] = symbol


func put(symbol: String, column: int, row: int, width: int = 1, height: int = 1) -> void:
	fill(stage, symbol, Rect2i(column, row, width, height))


## Creates a simulation and puts the first player at `position` (tile units), without protection.
func start(position: Vector2i, direction: int, stars: int = 0, player_count: int = 1) -> Tank:
	simulation = Simulation.new(stage, balance, make_generator(), player_count)
	var tank: Tank = simulation.tanks[0]
	tank.position = position
	tank.direction = direction
	tank.stars = stars
	for player: Player in simulation.players:
		player.tank.protection_left = 0
	return tank


func add_enemy(position: Vector2i, direction: int, type: Tank.EnemyType = Tank.EnemyType.BASIC) -> Tank:
	return simulation.add_enemy(type, position, direction)


## A fast bullet whose tank is no longer on the field. `position` is its tip.
func add_bullet(team: Tank.Team, position: Vector2i, direction: int) -> void:
	var bullet: Bullet = Bullet.new()
	bullet.id = 1000 + simulation.bullets.size()
	bullet.owner_id = -1
	bullet.team = team
	bullet.position = position
	bullet.direction = direction
	bullet.speed = FAST
	bullet.brick_depth = 1
	simulation.bullets.append(bullet)


## A bullet of the other team that hits the tank from its left in the next tick.
func aim_at(tank: Tank) -> void:
	var team: Tank.Team = Tank.Team.ENEMY if tank.team == Tank.Team.PLAYER else Tank.Team.PLAYER
	add_bullet(team, tank.center() - Vector2i(HALF, 0), Direction.RIGHT)


## Those on the field are the last enemies.
func send_no_more() -> void:
	(simulation.get("_waiting") as Array).clear()


func wait(ticks: int) -> void:
	for tick: int in ticks:
		simulation.tick({})


## The same command to the first tank `ticks` times.
func drive(direction: int, ticks: int = 1, fire: bool = false) -> void:
	for tick: int in ticks:
		simulation.tick({0: TankCommand.new(direction, fire)})


## Tanks with these ids fire in one tick while standing still.
func shoot(ids: Array[int] = [0]) -> void:
	var commands: Dictionary[int, TankCommand] = {}
	for id: int in ids:
		commands[id] = TankCommand.new(Direction.NONE, true)
	simulation.tick(commands)


## Waits until all bullets are gone and returns all hits, including those of the current tick.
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


## A rectangle of the field in cells: one symbol per cell, rows from top to bottom.
func cells(column: int, row: int, width: int, height: int) -> PackedStringArray:
	var result: PackedStringArray = []
	for y: int in range(row, row + height):
		var line: String = ""
		for x: int in range(column, column + width):
			line += Stage.SYMBOLS[simulation.field.terrain_at(x, y)]
		result.append(line)
	return result


## Full state for comparing two runs.
static func snapshot(source: Simulation) -> Array:
	var result: Array = [source.state, source.field.cells.duplicate(), source.field.base_alive, source.enemies_left()]
	for player: Player in source.players:
		result.append([player.lives, player.respawn_left, player.score])
	result.append([source.freeze_left, source.steel_wall_left, source.players_freeze_left, source.open_wall_left])
	for list: String in ["_waiting", "_destroyed", "_flashing"]:
		result.append((source.get(list) as Array).duplicate())
	result.append(source.bonuses.size())
	for bonus: Bonus in source.bonuses:
		result.append([bonus.id, bonus.type, bonus.position, bonus.time_left])
	for tank: Tank in source.tanks:
		result.append([tank.id, tank.position, tank.direction, tank.stars, tank.is_driving, tank.slide_left, tank.is_improved])
		result.append([tank.team, tank.enemy_type, tank.hits_left, tank.protection_left])
		result.append([tank.is_flashing, tank.shot_pause_left, tank.order_index, tank.stopped_left])
	for bullet: Bullet in source.bullets:
		result.append([bullet.id, bullet.owner_id, bullet.position, bullet.direction, bullet.speed])
	for event: GameEvent in source.events:
		result.append([event.type, event.position, event.tank_id, event.surface, event.points])
		result.append([event.team, event.enemy_type, event.stars, event.hit_tank_ids, event.hit_protection])
		result.append(event.bonus.type if event.bonus != null else -1)
	return result


static func _make_balance() -> Balance:
	var result: Balance = Balance.new()
	result.player_speed = SPEED
	result.slide_distance = TILE
	result.start_lives = 3
	result.base_lives = 1
	result.respawn_delay = 20
	result.take_life_delay = 300
	result.protection_time = 10
	result.ally_stop_time = 12
	result.comeback_lives = 1
	result.bonus_points = 500
	result.extra_life_score = 20000
	result.flashing_enemies = [4, 11, 18]
	result.bonus_weights = [1, 1, 1, 1, 1, 1]
	result.old_bonus_time = 20
	result.clock_time = 40
	result.shovel_time = 50
	result.helmet_time = 30
	result.players_clock_time = 25
	result.open_wall_time = 35
	result.enemy_helmet_time = 15
	result.shot_pause = 6
	# Speed, bullet speed, hits, points.
	for values: Array in [[SPEED, SLOW, 1, 100], [SPEED * 2, SLOW, 1, 200], [SPEED, FAST, 1, 300], [SPEED, SLOW, 4, 400]]:
		var stats: EnemyStats = EnemyStats.new()
		stats.speed = values[0]
		stats.bullet_speed = values[1]
		stats.bullet_limit = 1
		stats.brick_depth = 1
		stats.hits = values[2]
		stats.points = values[3]
		result.enemies.append(stats)
	result.enemies[Tank.EnemyType.RAPID_FIRE].stars = 1
	# No enemies arrive by themselves, a test that needs them raises the limit.
	result.enemy_limit = 0
	result.enemy_interval = 30
	result.bullet_speed = [SLOW, FAST, FAST, FAST]
	result.bullet_limit = [1, 1, 2, 2]
	result.brick_depth = [1, 1, 1, 2]
	result.pierces_steel = [false, false, false, true]
	return result
