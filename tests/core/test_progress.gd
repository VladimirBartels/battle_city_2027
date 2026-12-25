extends "res://tests/support/core_test.gd"
## What the players take from one stage to the next.

const PLACE: Vector2i = Vector2i(10, 10) * HALF


func test_everything_is_carried_over() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP, 2, 2)
	_set_player(0, 5, 21300, true)
	_set_player(1, 1, 700, false)
	var next: Simulation = _next()
	check_eq(_summary(next), [[5, 21300, 2, true], [1, 700, 0, false]], "both players")
	for index: int in 2:
		var tank: Tank = next.players[index].tank
		check_eq(tank.position, stage.player_spawns[index] * HALF, "at the spawn point")
		check_eq([tank.direction, tank.protection_left], [Direction.UP, balance.protection_time], "like any new tank")
		check_eq(next.events[index + 1].stars, tank.stars, "the event knows the stars")
	# The numbers are copies.
	next.players[0].lives = 1
	check_eq(simulation.players[0].lives, 5, "the old battle is not touched")


func test_nothing_else_is_carried_over() -> void:
	put("B", 11, 23, 4, 1)
	var tank: Tank = start(PLACE, Direction.UP, 1)
	simulation.bonus = Bonus.new(0, Bonus.Type.SHOVEL, tank.position)
	wait(1)
	simulation.freeze_left = 30
	simulation.bonus = Bonus.new(1, Bonus.Type.STAR, Vector2i(2, 2) * HALF)
	add_enemy(Vector2i(20, 10) * HALF, Direction.UP)
	shoot()
	var next: Simulation = _next()
	var expected: Simulation = Simulation.new(stage, balance, make_generator())
	expected.players[0].score = 500
	expected.players[0].tank.stars = 1
	expected.events[1].stars = 1
	check_eq(snapshot(next), snapshot(expected), "a battle like any other")


## Without carried progress, and with that of a new player, a battle is the one it always was.
func test_fresh_progress_changes_nothing() -> void:
	balance.enemy_limit = 4
	var carried: Array[PlayerProgress] = [PlayerProgress.new(balance.start_lives, 0, 0, false)]
	var with: Simulation = Simulation.new(stage, balance, make_generator(), 1, carried)
	var without: Simulation = Simulation.new(stage, balance, make_generator())
	for tick: int in 200:
		check_eq(snapshot(with), snapshot(without), "tick %d" % tick)
		var commands: Dictionary[int, TankCommand] = {0: TankCommand.new(tick / 20 % 4, tick % 7 == 0)}
		with.tick(commands)
		without.tick(commands)


func test_victory_while_waiting_for_a_tank() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	aim_at(tank)
	wait(1)
	_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	wait(1)
	check(simulation.state == Simulation.State.WON and simulation.players[0].tank == null, "won without a tank")
	var next: Simulation = _next()
	check_eq(_summary(next), [[2, 100, 0, false]], "one life less, no stars")
	check(next.players[0].tank != null and next.players[0].respawn_left == 0, "with a new tank at once")


## The tank and the last enemy destroy each other.
func test_life_lost_in_the_last_tick() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	aim_at(tank)
	wait(1)
	check_eq(simulation.state, Simulation.State.WON, "won")
	check_eq(_summary(_next()), [[2, 100, 0, false]], "the life is lost")
	# Nothing changes after the outcome, so it does not matter when the next stage starts.
	wait(100)
	check_eq(_summary(_next()), [[2, 100, 0, false]], "later")


func test_star_lost_in_the_last_tick() -> void:
	var tank: Tank = start(PLACE, Direction.UP, 3)
	_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	aim_at(tank)
	wait(1)
	check_eq(simulation.state, Simulation.State.WON, "won")
	check_eq(_summary(_next()), [[3, 100, 2, false]], "a star less in the next stage")


func test_life_and_star_gained_in_the_last_tick() -> void:
	for type: Bonus.Type in [Bonus.Type.STAR, Bonus.Type.TANK]:
		var tank: Tank = start(PLACE, Direction.UP, 1)
		simulation.players[0].score = 19500
		_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
		simulation.bonus = Bonus.new(0, type, tank.position)
		wait(1)
		check_eq(simulation.state, Simulation.State.WON, "won")
		var expected: Array = [4, 20100, 2, true] if type == Bonus.Type.STAR else [5, 20100, 1, true]
		check_eq(_summary(_next()), [expected], "with the bonus and the life for points, type %d" % type)


## The last life is lost, and the last enemy brings the extra one.
func test_extra_life_saves_in_the_last_tick() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	_set_player(0, 1, 19900, false)
	_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	aim_at(tank)
	wait(1)
	check_eq(simulation.state, Simulation.State.WON, "won")
	check_eq(_summary(_next()), [[1, 20000, 0, true]], "goes on with that life")


func test_extra_life_once_per_game() -> void:
	start(PLACE, Direction.UP)
	_set_player(0, 4, 20000, true)
	simulation = _next()
	_shoot_at(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	wait(1)
	check_eq(_summary(simulation), [[4, 20100, 0, true]], "not again")
	# Whoever has not had it gets it in a later stage.
	start(PLACE, Direction.UP)
	_set_player(0, 3, 19900, false)
	simulation = _next()
	_shoot_at(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	wait(1)
	check_eq(_summary(simulation), [[4, 20000, 0, true]], "with the points of two stages")


func test_player_without_lives_stays_out() -> void:
	start(PLACE, Direction.UP, 0, 2)
	simulation.players[1].lives = 1
	aim_at(simulation.players[1].tank)
	wait(1)
	simulation = _next()
	wait(balance.respawn_delay * 2)
	check(simulation.players[1].tank == null and simulation.players[1].lives == 0, "no tank")
	check_eq([simulation.tanks.size(), simulation.state], [1, Simulation.State.PLAYING], "the other one plays")


func _next() -> Simulation:
	return Simulation.new(stage, balance, make_generator(), simulation.players.size(), simulation.progress())


func _summary(source: Simulation) -> Array:
	return source.progress().map(func(progress: PlayerProgress) -> Array:
		return [progress.lives, progress.score, progress.stars, progress.has_extra_life])


func _set_player(index: int, lives: int, score: int, has_extra_life: bool) -> void:
	var player: Player = simulation.players[index]
	player.lives = lives
	player.score = score
	player.has_extra_life = has_extra_life


## The first player destroys `enemy` in the next tick, and no other is left.
func _be_last(enemy: Tank) -> void:
	send_no_more()
	_shoot_at(enemy)


func _shoot_at(enemy: Tank) -> void:
	aim_at(enemy)
	simulation.bullets.back().player = simulation.players[0]
