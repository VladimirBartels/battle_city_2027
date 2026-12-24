extends "res://tests/support/core_test.gd"


func test_start_events() -> void:
	simulation = Simulation.new(stage, balance, 2)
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
	var first: Simulation = Simulation.new(real_stage, balance, 2)
	var second: Simulation = Simulation.new(real_stage, balance, 2)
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
	check_eq(snapshot(Simulation.new(real_stage, balance, 2)), origin, "a new game starts from the initial state")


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
