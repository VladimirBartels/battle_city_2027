extends "res://tests/support/core_test.gd"


func test_start_events() -> void:
	simulation = Simulation.new(stage, balance, make_generator(), 2)
	check_eq(events_of(GameEvent.Type.STAGE_STARTED).size(), 1, "stage started")
	check_eq(events_of(GameEvent.Type.TANK_SPAWNED).size(), 2, "two players spawned")


func test_own_bullet_destroys_base_and_stops_game() -> void:
	var tank: Tank = start(Vector2i(8, 24) * HALF, Direction.RIGHT)
	for tick: int in 100:
		if simulation.state == Simulation.State.GAME_OVER:
			break
		shoot()
	check_eq(simulation.field.base_alive, false, "base destroyed")
	check_eq(simulation.state, Simulation.State.GAME_OVER, "defeat")
	var types: Array = simulation.events.map(func(event: GameEvent) -> int: return event.type)
	check_eq(
		types, [GameEvent.Type.BULLET_HIT, GameEvent.Type.BASE_DESTROYED, GameEvent.Type.GAME_OVER], "defeat events"
	)
	var position: Vector2i = tank.position
	drive(Direction.UP, 10, true)
	check_eq(tank.position, position, "tank no longer moves")
	check_eq(simulation.bullets.size(), 0, "and does not fire")
	check_eq(simulation.events.size(), 0, "no events")


func test_enemy_bullet_destroys_base() -> void:
	start(Vector2i(0, 0), Direction.UP)
	add_enemy(Vector2i(12, 20) * HALF, Direction.DOWN)
	shoot([1])
	wait_for_hits()
	check_eq(simulation.state, Simulation.State.GAME_OVER, "defeat")


func test_same_commands_give_same_result() -> void:
	var real_stage: Stage = load("res://game/data/stages/stage_01.tres")
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.seed = 2027
	var first: Simulation = Simulation.new(real_stage, balance, make_generator(), 2)
	var second: Simulation = Simulation.new(real_stage, balance, make_generator(), 2)
	var origin: Array = snapshot(first)
	var directions: Array[int] = [Direction.UP, Direction.UP]
	for tick: int in 1500:
		var commands: Dictionary[int, TankCommand] = {}
		for id: int in 2:
			if generator.randi_range(0, 20) == 0:
				directions[id] = generator.randi_range(Direction.NONE, Direction.LEFT)
			commands[id] = TankCommand.new(directions[id], generator.randi_range(0, 3) == 0)
		first.tick(commands)
		second.tick(commands)
		if snapshot(first) != snapshot(second):
			check(false, "mismatch in tick %d" % tick)
			return
		for tank: Tank in first.tanks:
			if not first.field.is_free(tank.position):
				check(false, "tank %d is inside a wall in tick %d" % [tank.id, tick])
				return
		if first.tanks[0].rect().intersects(first.tanks[1].rect()):
			check(false, "tanks overlap in tick %d" % tick)
			return
	check(snapshot(first) != origin, "something happened during the run")
	check_eq(snapshot(Simulation.new(real_stage, balance, make_generator(), 2)), origin, "a new game starts from the initial state")


func test_enemy_balance_file() -> void:
	var data: Balance = load("res://game/data/balance.tres")
	check_eq(data.enemies.size(), Stage.ENEMY_SYMBOLS.length(), "values for every type")
	var basic: EnemyStats = data.enemies[Tank.EnemyType.BASIC]
	var fast: EnemyStats = data.enemies[Tank.EnemyType.FAST]
	var rapid_fire: EnemyStats = data.enemies[Tank.EnemyType.RAPID_FIRE]
	var armored: EnemyStats = data.enemies[Tank.EnemyType.ARMORED]
	check(fast.speed > basic.speed, "fast is faster")
	check(rapid_fire.bullet_speed > basic.bullet_speed, "rapid-fire has a faster bullet")
	check_eq(armored.hits, 4, "armored takes 4 hits")
	# Speed, bullet speed, hits: everything a type is not known for is as in the basic one.
	check_eq([fast.bullet_speed, fast.hits], [basic.bullet_speed, 1], "the rest of fast")
	check_eq([rapid_fire.speed, rapid_fire.hits], [basic.speed, 1], "the rest of rapid-fire")
	check_eq([armored.speed, armored.bullet_speed], [basic.speed, basic.bullet_speed], "the rest of armored")
	for stats: EnemyStats in data.enemies:
		check(stats.bullet_speed >= stats.speed * 2, "bullet is clearly faster than the tank")
		check_eq([stats.bullet_limit, stats.brick_depth], [1, 1], "one bullet, one layer of brick")
	check_eq([data.start_lives, data.enemy_limit, data.enemy_limit_per_ally], [3, 4, 2], "lives and enemies at once")
	check_eq([data.ally_stop_time, data.comeback_lives], [60, 1], "stopped by an ally for a second, one life after a comeback")
	check(data.respawn_delay > 0 and data.protection_time > 0 and data.enemy_interval > 0, "times are set")
	var behavior: EnemyBehavior = data.enemy_behavior
	for weight: int in [
		behavior.toward_base_weight, behavior.other_weight, behavior.back_weight, behavior.breakable_weight,
	]:
		check(weight > 0, "no way out is ever ruled out")
	check(behavior.toward_base_weight > behavior.other_weight, "the base attracts")
	check(behavior.turn_chance > 0 and behavior.turn_chance < 100, "turns now and then")


func test_balance_file() -> void:
	var data: Balance = load("res://game/data/balance.tres")
	for values: Array in [Array(data.bullet_speed), Array(data.bullet_limit), Array(data.brick_depth), data.pierces_steel]:
		check_eq(values.size(), Tank.MAX_STARS + 1, "a value for every star level")
	check(data.player_speed > 0 and data.slide_distance > 0, "speed and slide distance are set")
	check(data.bullet_speed[0] >= data.player_speed * 2, "slow bullet is clearly faster than a tank")
	check(data.bullet_speed[1] > data.bullet_speed[0], "first star speeds up the bullet")
	check_eq(data.bullet_limit, PackedInt32Array([1, 1, 2, 2]), "bullet limit")
	check_eq(data.brick_depth, PackedInt32Array([1, 1, 1, 2]), "strip depth")
	check_eq(data.pierces_steel, [false, false, false, true] as Array[bool], "steel piercing")


func test_event_describes_its_tank() -> void:
	balance.enemy_limit = 1
	stage.enemies = "F".repeat(Stage.ENEMY_COUNT)
	var player: Tank = start(Vector2i(8, 24) * HALF, Direction.UP, 2)
	_check_tank(GameEvent.Type.TANK_SPAWNED, player.id, Tank.Team.PLAYER, Tank.EnemyType.NONE, 0)
	shoot()
	_check_tank(GameEvent.Type.SHOT_FIRED, player.id, Tank.Team.PLAYER, Tank.EnemyType.NONE, 2)
	var fast: Tank = simulation.tanks[1]
	_check_tank(GameEvent.Type.TANK_SPAWNED, fast.id, Tank.Team.ENEMY, Tank.EnemyType.FAST, 0)
	shoot([fast.id])
	_check_tank(GameEvent.Type.SHOT_FIRED, fast.id, Tank.Team.ENEMY, Tank.EnemyType.FAST, 0)
	aim_at(fast)
	wait(1)
	_check_tank(GameEvent.Type.TANK_DESTROYED, fast.id, Tank.Team.ENEMY, Tank.EnemyType.FAST, 0)
	balance.enemy_limit = 0
	var armored: Tank = add_enemy(Vector2i(16, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	aim_at(armored)
	wait(1)
	_check_tank(GameEvent.Type.TANK_HIT, armored.id, Tank.Team.ENEMY, Tank.EnemyType.ARMORED, 0)
	for left: int in [1, 0]:
		aim_at(player)
		wait(1)
		_check_tank(GameEvent.Type.TANK_HIT, player.id, Tank.Team.PLAYER, Tank.EnemyType.NONE, left)
	aim_at(player)
	wait(1)
	_check_tank(GameEvent.Type.TANK_DESTROYED, player.id, Tank.Team.PLAYER, Tank.EnemyType.NONE, 0)


## The shot was fired before the star was taken.
func test_event_keeps_stars_of_its_moment() -> void:
	var player: Tank = start(Vector2i(8, 24) * HALF, Direction.UP)
	simulation.bonuses = [Bonus.new(0, Bonus.Type.STAR, player.position)]
	shoot()
	check_eq(player.stars, 1, "the star is taken")
	_check_tank(GameEvent.Type.SHOT_FIRED, player.id, Tank.Team.PLAYER, Tank.EnemyType.NONE, 0)


func _check_tank(type: GameEvent.Type, id: int, team: Tank.Team, enemy_type: Tank.EnemyType, stars: int) -> void:
	var events: Array[GameEvent] = events_of(type)
	check_eq(events.size(), 1, "events of type %d" % type)
	for event: GameEvent in events:
		check_eq([event.tank_id, event.team, event.enemy_type, event.stars], [id, team, enemy_type, stars], "type %d" % type)
