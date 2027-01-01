extends "res://tests/support/core_test.gd"
## What the players take from one stage to the next.

const PLACE: Vector2i = Vector2i(10, 10) * HALF


func test_everything_is_carried_over() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP, 2, 2)
	_set_player(0, 5, 21300)
	_set_player(1, 1, 700)
	var next: Simulation = _next()
	check_eq(_summary(next), [[5, 21300, 2], [1, 700, 0]], "both players")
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
	simulation.bonuses = [Bonus.new(0, Bonus.Type.SHOVEL, tank.position)]
	wait(1)
	simulation.freeze_left = 30
	simulation.bonuses = [Bonus.new(1, Bonus.Type.STAR, Vector2i(2, 2) * HALF)]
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
	var carried: Array[PlayerProgress] = [PlayerProgress.new(balance.start_lives, 0, 0)]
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
	check_eq(_summary(next), [[2, 100, 0]], "one life less, no stars")
	check(next.players[0].tank != null and next.players[0].respawn_left == 0, "with a new tank at once")


## The tank and the last enemy destroy each other.
func test_life_lost_in_the_last_tick() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	aim_at(tank)
	wait(1)
	check_eq(simulation.state, Simulation.State.WON, "won")
	check_eq(_summary(_next()), [[2, 100, 0]], "the life is lost")
	# Nothing changes after the outcome, so it does not matter when the next stage starts.
	wait(100)
	check_eq(_summary(_next()), [[2, 100, 0]], "later")


func test_star_lost_in_the_last_tick() -> void:
	var tank: Tank = start(PLACE, Direction.UP, 3)
	_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	aim_at(tank)
	wait(1)
	check_eq(simulation.state, Simulation.State.WON, "won")
	check_eq(_summary(_next()), [[3, 100, 2]], "a star less in the next stage")


func test_life_and_star_gained_in_the_last_tick() -> void:
	for type: Bonus.Type in [Bonus.Type.STAR, Bonus.Type.TANK]:
		var tank: Tank = start(PLACE, Direction.UP, 1)
		simulation.players[0].score = 19500
		_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
		simulation.bonuses = [Bonus.new(0, type, tank.position)]
		wait(1)
		check_eq(simulation.state, Simulation.State.WON, "won")
		var expected: Array = [4, 20100, 2] if type == Bonus.Type.STAR else [5, 20100, 1]
		check_eq(_summary(_next()), [expected], "with the bonus and the life for points, type %d" % type)


## The last life is lost, and the last enemy brings the extra one.
func test_extra_life_saves_in_the_last_tick() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	_set_player(0, 1, 19900)
	_be_last(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	aim_at(tank)
	wait(1)
	check_eq(simulation.state, Simulation.State.WON, "won")
	check_eq(_summary(_next()), [[1, 20000, 0]], "goes on with that life")


func test_lives_for_points_over_the_whole_game() -> void:
	start(PLACE, Direction.UP)
	_set_player(0, 4, 20000)
	simulation = _next()
	_shoot_at(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	wait(1)
	check_eq(_summary(simulation), [[4, 20100, 0]], "not again")
	# The next limit counts, whichever stage it is reached in.
	start(PLACE, Direction.UP)
	_set_player(0, 3, 19900)
	simulation = _next()
	_shoot_at(add_enemy(Vector2i(20, 10) * HALF, Direction.UP))
	wait(1)
	check_eq(_summary(simulation), [[4, 20000, 0]], "with the points of two stages")


## Out during the stage or in its very last tick, first or second player: one life, no stars, the rest is kept.
func test_player_who_is_out_comes_back() -> void:
	balance.comeback_lives = 2
	for index: int in 2:
		for in_last_tick: bool in [false, true]:
			var title: String = "player %d, in the last tick: %s" % [index + 1, in_last_tick]
			start(PLACE, Direction.UP, 0, 2)
			_set_player(index, 1, 20700)
			_set_player(1 - index, 4, 300)
			simulation.players[1 - index].tank.stars = 2
			aim_at(simulation.players[index].tank)
			if not in_last_tick:
				wait(balance.respawn_delay * 2)
				check(simulation.players[index].tank == null, "out for the rest of the stage: " + title)
				check_eq(simulation.state, Simulation.State.PLAYING, "the other one goes on: " + title)
			send_no_more()
			wait(1)
			check_eq([simulation.state, simulation.players[index].lives], [Simulation.State.WON, 0], "won, and out: " + title)
			simulation = _next()
			var expected: Array = [[2, 20700, 0], [4, 300, 2]]
			if index == 1:
				expected.reverse()
			check_eq(_summary(simulation), expected, "lives from the balance: " + title)
			var tank: Tank = simulation.players[index].tank
			check(tank != null and tank.position == stage.player_spawns[index] * HALF, "with a tank at once: " + title)
			# A life for points is not given a second time.
			simulation.bonuses = [Bonus.new(0, Bonus.Type.HELMET, tank.position)]
			wait(1)
			check_eq(simulation.players[index].lives, 2, "no life for points: " + title)


## Lives of 0 in the list keep a player out, whoever made the list.
func test_no_lives_in_the_list() -> void:
	var carried: Array[PlayerProgress] = [PlayerProgress.new(3, 0, 0), PlayerProgress.new(0, 0, 0)]
	simulation = Simulation.new(stage, balance, make_generator(), 2, carried)
	wait(balance.respawn_delay * 2)
	check_eq([simulation.players[1].tank == null, simulation.tanks.size(), simulation.state], [true, 1, Simulation.State.PLAYING], "no tank")


## By either cause, with fewer and with more lives than at the start of a game, and several times in a row.
func test_fresh_tanks_after_a_lost_base() -> void:
	balance.base_lives = 3
	for start_lives: int in [5, 3, 2]:
		balance.start_lives = start_lives
		var carried: Array[PlayerProgress] = [PlayerProgress.new(1, 1300, 0), PlayerProgress.new(start_lives + 4, 19900, 3)]
		simulation = Simulation.new(stage, balance, make_generator(), 2, carried)
		for all_out: bool in [true, false]:
			_set_player(0, 1, 5000)
			_set_player(1, start_lives + 2, 30000)
			simulation.players[1].tank.stars = 0 if all_out else 2
			aim_at(simulation.players[0].tank)
			if all_out:
				simulation.players[1].lives = 1
				aim_at(simulation.players[1].tank)
			else:
				add_bullet(Tank.Team.ENEMY, Vector2i(12, 25) * HALF, Direction.RIGHT)
			for player: Player in simulation.players:
				player.tank.protection_left = 0
			wait(1)
			var title: String = "%d lives, all out: %s" % [start_lives, all_out]
			check_eq([simulation.state, simulation.are_all_out()], [Simulation.State.BASE_LOST, all_out], "lost: " + title)
			simulation = Simulation.new(stage, balance, make_generator(), 2, simulation.progress_again(), simulation.base_lives)
			check_eq(_summary(simulation), [[start_lives, 1300, 0], [start_lives, 19900, 0]], "as on stage 1, but for the score: " + title)
			check_eq(simulation.tanks.size(), 2, "both have a tank: " + title)
		check_eq(simulation.base_lives, 1, "two lives of the base")
		# The life for these points went with them, so it is given again.
		simulation.bonuses = [Bonus.new(0, Bonus.Type.HELMET, simulation.players[1].tank.position)]
		wait(1)
		check_eq([simulation.players[1].score, simulation.players[1].lives], [20400, start_lives + 1], "a life for points")


func _next() -> Simulation:
	return Simulation.new(stage, balance, make_generator(), simulation.players.size(), simulation.progress())


func _summary(source: Simulation) -> Array:
	return source.progress().map(func(progress: PlayerProgress) -> Array:
		return [progress.lives, progress.score, progress.stars])


func _set_player(index: int, lives: int, score: int) -> void:
	var player: Player = simulation.players[index]
	player.lives = lives
	player.score = score


## The first player destroys `enemy` in the next tick, and no other is left.
func _be_last(enemy: Tank) -> void:
	send_no_more()
	_shoot_at(enemy)


func _shoot_at(enemy: Tank) -> void:
	aim_at(enemy)
	simulation.bullets.back().player = simulation.players[0]
