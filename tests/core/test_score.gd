extends "res://tests/support/core_test.gd"
## Points and the extra life.

const PLACE: Vector2i = Vector2i(10, 10) * HALF


func test_points_by_type() -> void:
	for type: int in 4:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(PLACE, Direction.UP, type as Tank.EnemyType)
		for hit: int in balance.enemies[type].hits:
			check_eq(simulation.players[0].score, 0, "no points before the last hit, type %d" % type)
			_shoot_at(enemy, simulation.players[0])
			wait(1)
		var points: int = 100 * (type + 1)
		check_eq(simulation.players[0].score, points, "points, type %d" % type)
		check_eq(events_of(GameEvent.Type.TANK_DESTROYED)[0].points, points, "points in the event, type %d" % type)


func test_real_shot_counts_for_its_player() -> void:
	for index: int in 2:
		start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
		var shooter: Tank = simulation.players[index].tank
		shooter.position = Vector2i(4, 10) * HALF
		shooter.direction = Direction.RIGHT
		add_enemy(PLACE, Direction.UP)
		shoot([shooter.id])
		wait_for_hits()
		check_eq(simulation.players[index].score, 100, "points of player %d" % index)
		check_eq(simulation.players[1 - index].score, 0, "nothing for the other")


func test_last_hit_gets_the_points() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
	var enemy: Tank = add_enemy(PLACE, Direction.UP, Tank.EnemyType.ARMORED)
	for index: int in [0, 0, 0, 1]:
		_shoot_at(enemy, simulation.players[index])
		wait(1)
	check_eq([simulation.players[0].score, simulation.players[1].score], [0, 400], "the second destroyed it")


func test_two_bullets_in_one_tick_pay_once() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
	var enemy: Tank = add_enemy(PLACE, Direction.UP)
	_shoot_at(enemy, simulation.players[1])
	_shoot_at(enemy, simulation.players[0])
	wait(1)
	check_eq([simulation.players[0].score, simulation.players[1].score], [0, 100], "the earlier bullet counts")


func test_bullet_of_destroyed_tank_still_pays() -> void:
	var tank: Tank = start(Vector2i(2, 10) * HALF, Direction.RIGHT)
	add_enemy(Vector2i(20, 10) * HALF, Direction.UP)
	shoot()
	aim_at(tank)
	wait(1)
	check(simulation.players[0].tank == null, "the shooter is gone")
	wait_for_hits()
	check_eq(simulation.players[0].score, 100, "the player gets the points")


func test_losses_of_players_pay_nothing() -> void:
	start(PLACE, Direction.UP, 0, 2)
	aim_at(simulation.players[0].tank)
	wait(1)
	check_eq(events_of(GameEvent.Type.TANK_DESTROYED)[0].points, 0, "no points in the event")
	check_eq([simulation.players[0].score, simulation.players[1].score], [0, 0], "nobody gets points")


func test_extra_life_once() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
	var player: Player = simulation.players[0]
	player.score = 19800
	_shoot_at(add_enemy(PLACE, Direction.UP), player)
	wait(1)
	check_eq([player.score, player.lives], [19900, 3], "not yet")
	_shoot_at(add_enemy(PLACE, Direction.UP), player)
	wait(1)
	check_eq([player.score, player.lives], [20000, 4], "exactly at the limit")
	check_eq(events_of(GameEvent.Type.LIFE_GAINED).size(), 1, "event")
	for score: int in [20000, 39900, 40000]:
		player.score = score
		_shoot_at(add_enemy(PLACE, Direction.UP), player)
		wait(1)
	check_eq(player.lives, 4, "only once")
	var second: Player = simulation.players[1]
	check_eq(second.lives, 3, "nothing for the other player")
	second.score = 19700
	simulation.bonus = Bonus.new(0, Bonus.Type.TANK, second.tank.position)
	wait(1)
	check_eq([second.score, second.lives], [20200, 5], "jumps over the limit with a bonus that is a life itself")
	check_eq(events_of(GameEvent.Type.LIFE_GAINED).size(), 2, "two events")


func test_extra_life_in_the_tick_of_the_last_death() -> void:
	for enemy_first: bool in [true, false]:
		start(Vector2i(4, 20) * HALF, Direction.UP)
		var player: Player = simulation.players[0]
		player.score = 19900
		player.lives = 1
		var enemy: Tank = add_enemy(PLACE, Direction.UP)
		if not enemy_first:
			aim_at(player.tank)
		_shoot_at(enemy, player)
		if enemy_first:
			aim_at(player.tank)
		wait(1)
		check_eq([player.lives, simulation.state], [1, Simulation.State.PLAYING], "goes on, enemy first %s" % enemy_first)
		wait(balance.respawn_delay)
		check(player.tank != null, "returns")


func _shoot_at(enemy: Tank, player: Player) -> void:
	aim_at(enemy)
	simulation.bullets.back().player = player
