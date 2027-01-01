extends "res://tests/support/core_test.gd"
## Arrival of enemies, lives and the outcome.


func test_enemies_arrive_in_order_at_points_in_turn() -> void:
	stage.enemies = "BFRABFRABFRABFRABFRA"
	_open_battle()
	var arrived: Array[int] = []
	var ticks: Array[int] = []
	var places: Array[Vector2i] = []
	for tick: int in 20 * balance.enemy_interval:
		wait(1)
		for enemy: Tank in _enemies():
			arrived.append(enemy.enemy_type)
			places.append(enemy.position)
			ticks.append(tick)
			check_eq(enemy.direction, Direction.DOWN, "looks at the base")
			check_eq(events_of(GameEvent.Type.TANK_SPAWNED).size(), 1, "arrival event")
			# Clears the place without victory checks for damage.
			simulation.tanks.erase(enemy)
	check_eq(arrived.size(), 20, "all have arrived")
	for index: int in arrived.size():
		check_eq(arrived[index], index % 4, "type of enemy %d" % index)
		check_eq(places[index], stage.enemy_spawns[index % 3] * HALF, "point of enemy %d" % index)
		check_eq(ticks[index], index * balance.enemy_interval, "arrival tick of enemy %d" % index)


func test_no_more_than_limit_on_field() -> void:
	_open_battle()
	var step: int = balance.enemy_interval
	for index: int in 4:
		wait(1 if index == 0 else step)
		check_eq(_enemies().size(), index + 1, "enemies on the field")
		_enemies()[index].position = Vector2i(index * 4, 10) * HALF
	wait(step * 3)
	check_eq(_enemies().size(), 4, "the fifth waits")
	check_eq(simulation.enemies_left(), 20, "nobody destroyed yet")
	aim_at(_enemies()[0])
	wait(1)
	check_eq(_enemies().size(), 4, "it takes the freed place in the same tick: the interval is long over")
	check_eq(simulation.enemies_left(), 19, "one less to destroy")
	aim_at(_enemies()[0])
	wait(step - 1)
	check_eq(_enemies().size(), 3, "the next one keeps the interval")
	wait(1)
	check_eq(_enemies().size(), 4, "and then arrives")


func test_occupied_point_is_skipped() -> void:
	var tank: Tank = _open_battle()
	# Touches the first point by one unit.
	tank.position = Vector2i(TILE - 1, 0)
	wait(1)
	check_eq(_enemies()[0].position, stage.enemy_spawns[1] * HALF, "the next free point")
	tank.position = Vector2i(TILE, 0)
	_enemies()[0].position = Vector2i(10, 10) * HALF
	wait(balance.enemy_interval)
	check_eq(_enemies()[1].position, stage.enemy_spawns[2] * HALF, "the turn continues from the used point")
	wait(balance.enemy_interval)
	check_eq(_enemies()[2].position, stage.enemy_spawns[0] * HALF, "a tank side by side does not block a point")


func test_enemy_waits_when_all_points_are_occupied() -> void:
	balance.enemy_limit = 10
	start(Vector2i(0, 24) * HALF, Direction.UP)
	for spawn: Vector2i in stage.enemy_spawns:
		add_enemy(spawn * HALF, Direction.DOWN)
	wait(100)
	check_eq(_enemies().size(), 3, "nobody arrives")
	_enemies()[2].position = Vector2i(10, 10) * HALF
	wait(1)
	check_eq(_enemies().size(), 4, "arrives as soon as a point is free")
	check_eq(_enemies()[3].position, stage.enemy_spawns[2] * HALF, "at that point")


func test_player_loses_life_and_returns() -> void:
	var tank: Tank = start(Vector2i(4, 10) * HALF, Direction.LEFT)
	var player: Player = simulation.players[0]
	check_eq(player.lives, 3, "lives at the start, the tank in play included")
	aim_at(tank)
	wait(1)
	check_eq(player.lives, 2, "a life is lost")
	check(player.tank == null and simulation.tanks.is_empty(), "no tank")
	wait(balance.respawn_delay - 1)
	check(player.tank == null, "still waiting")
	wait(1)
	check(player.tank != null, "back after the delay")
	check_eq(events_of(GameEvent.Type.TANK_SPAWNED).size(), 1, "event")
	check_eq(player.tank.position, stage.player_spawns[0] * HALF, "at the own spawn point")
	check_eq(player.tank.direction, Direction.UP, "looks up")
	check_eq(player.tank.stars, 0, "no stars")
	check_eq(player.tank.protection_left, balance.protection_time, "protected")
	check(player.tank.id != tank.id, "a different tank")
	check_eq(player.lives, 2, "returning costs nothing")


func test_player_waits_for_free_spawn_point() -> void:
	var tank: Tank = start(Vector2i(4, 10) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(stage.player_spawns[0] * HALF + Vector2i(TILE - 1, 0), Direction.UP)
	aim_at(tank)
	wait(balance.respawn_delay * 3)
	check(simulation.players[0].tank == null, "the point is occupied")
	enemy.position.x += 1
	wait(1)
	check(simulation.players[0].tank != null, "appears as soon as it is free")


func test_last_life() -> void:
	start(Vector2i(4, 10) * HALF, Direction.UP)
	for life: int in 3:
		check_eq(simulation.state, Simulation.State.PLAYING, "still playing with life %d" % life)
		simulation.players[0].tank.protection_left = 0
		aim_at(simulation.players[0].tank)
		wait(1)
		if life < 2:
			wait(balance.respawn_delay)
	check_eq(simulation.players[0].lives, 0, "no lives")
	check_eq(simulation.state, Simulation.State.GAME_OVER, "defeat at once")
	check_eq(events_of(GameEvent.Type.GAME_OVER).size(), 1, "event")
	check(not simulation.field.base_alive, "nobody defends the base")
	wait(balance.respawn_delay * 2)
	check(simulation.tanks.is_empty(), "nobody returns")


func test_two_players_have_separate_lives() -> void:
	start(Vector2i(4, 10) * HALF, Direction.UP, 0, 2)
	var second: Tank = simulation.players[1].tank
	simulation.players[0].lives = 1
	aim_at(simulation.players[0].tank)
	wait(balance.respawn_delay + 1)
	check_eq(simulation.state, Simulation.State.PLAYING, "the second player keeps fighting")
	check(simulation.players[0].tank == null, "the first does not return")
	check_eq(simulation.players[1].lives, 3, "lives of the second")
	aim_at(second)
	wait(balance.respawn_delay + 1)
	check_eq(simulation.players[1].lives, 2, "the second lost a life")
	check_eq(simulation.players[1].tank.position, stage.player_spawns[1] * HALF, "the second returns to the own point")
	simulation.players[1].lives = 1
	simulation.players[1].tank.protection_left = 0
	aim_at(simulation.players[1].tank)
	wait(1)
	check_eq(simulation.state, Simulation.State.GAME_OVER, "everyone is out")


func test_victory_after_all_enemies() -> void:
	balance.enemy_interval = 1
	_open_battle()
	for destroyed: int in 20:
		check_eq(simulation.enemies_left(), 20 - destroyed, "enemies left")
		check_eq(simulation.state, Simulation.State.PLAYING, "not over yet")
		while _enemies().is_empty():
			wait(1)
		aim_at(_enemies()[0])
		wait(1)
	check_eq(simulation.enemies_left(), 0, "nobody left")
	check_eq(simulation.state, Simulation.State.WON, "victory")
	check_eq(events_of(GameEvent.Type.STAGE_WON).size(), 1, "victory event")
	check_eq(events_of(GameEvent.Type.GAME_OVER).size(), 0, "no defeat event")


func test_battle_goes_on_after_the_last_enemy() -> void:
	balance.victory_delay = 30
	for what: String in ["nothing", "base", "player"]:
		aim_at(_open_last_enemy())
		simulation.players[0].lives = 1
		wait(1)
		check_eq([simulation.enemies_left(), simulation.state], [0, Simulation.State.PLAYING], "destroyed")
		var before: Vector2i = simulation.players[0].tank.position
		drive(Direction.UP, 28)
		check(simulation.players[0].tank.position != before, "the player still drives")
		if what == "nothing":
			wait(1)
			check_eq(simulation.state, Simulation.State.PLAYING, "just before the end")
		elif what == "base":
			_aim_at_base()
		else:
			aim_at(simulation.players[0].tank)
		wait(1)
		check_eq(simulation.state, Simulation.State.WON if what == "nothing" else Simulation.State.GAME_OVER, what)


## The last player who goes takes the base along, and it costs one life however many reasons there are.
func test_nobody_is_left_to_defend_the_base() -> void:
	balance.victory_delay = 30
	for lives: int in [3, 2, 1]:
		for base_is_hit: bool in [false, true]:
			for when: String in ["with an enemy", "with the last enemy", "after the last enemy"]:
				balance.base_lives = lives
				var enemy: Tank = _open_last_enemy()
				if when != "with an enemy":
					aim_at(enemy)
				if when == "after the last enemy":
					wait(10)
				simulation.players[0].lives = 1
				aim_at(simulation.players[0].tank)
				if base_is_hit:
					_aim_at_base()
				wait(1)
				var title: String = "%s, base hit %s, %d lives of the base" % [when, base_is_hit, lives]
				var is_over: bool = lives == 1
				check_eq(simulation.state, Simulation.State.GAME_OVER if is_over else Simulation.State.BASE_LOST, title)
				check_eq([simulation.are_all_out(), simulation.field.base_alive, simulation.base_lives], [true, false, lives - 1], "one life: " + title)
				check_eq(_count_ends(), [1, 0 if is_over else 1, 1 if is_over else 0, 0], "events: " + title)
				check_eq(events_of(GameEvent.Type.BASE_DESTROYED)[0].position, Vector2i(13, 25) * HALF, "place: " + title)
				wait(balance.victory_delay * 2)
				check_eq([simulation.base_lives, _count_ends()], [lives - 1, [0, 0, 0, 0]], "nothing more: " + title)


func test_one_of_two_who_is_out_costs_nothing() -> void:
	balance.base_lives = 3
	for index: int in 2:
		start(Vector2i(4, 10) * HALF, Direction.UP, 0, 2)
		simulation.players[index].lives = 1
		aim_at(simulation.players[index].tank)
		wait(1)
		check_eq([simulation.players[index].lives, simulation.are_all_out()], [0, false], "player %d is out" % (index + 1))
		check_eq(_count_ends(), [0, 0, 0, 0], "no event")
		wait(balance.respawn_delay * 2)
		check_eq([simulation.state, simulation.field.base_alive, simulation.base_lives], [Simulation.State.PLAYING, true, 3], "the other one defends the base")


func test_base_with_lives_left() -> void:
	balance.base_lives = 2
	for lives: int in [2, 1]:
		_open_last_enemy()
		simulation.players[0].lives = lives
		_aim_at_base()
		aim_at(simulation.players[0].tank)
		wait(1)
		check_eq(simulation.base_lives, 1, "a life less")
		check_eq(simulation.state, Simulation.State.BASE_LOST, "player with %d" % lives)
		check_eq(events_of(GameEvent.Type.STAGE_LOST).size(), 1, "event")


func test_nothing_changes_after_outcome() -> void:
	for victory: bool in [true, false]:
		var enemy: Tank = _open_last_enemy()
		add_bullet(Tank.Team.ENEMY, Vector2i(5, 5) * TILE, Direction.RIGHT)
		aim_at(enemy)
		if not victory:
			_aim_at_base()
		wait(1)
		check_eq(simulation.state, Simulation.State.WON if victory else Simulation.State.GAME_OVER, "outcome")
		check_eq(simulation.bullets.size(), 1, "a bullet is in the air")
		var before: Array = snapshot(simulation)
		drive(Direction.UP, balance.respawn_delay * 2, true)
		check_eq(simulation.events.size(), 0, "no events")
		# The last items of the first snapshot are the events of the final tick.
		var after: Array = snapshot(simulation)
		check_eq(after, before.slice(0, after.size()), "nothing changed")


func test_defeat_beats_victory_in_one_tick() -> void:
	# Base falls, last tank of the player dies, in every combination, in both orders of bullets.
	for base_falls: bool in [false, true]:
		for player_dies: bool in [false, true]:
			for enemy_first: bool in [false, true]:
				var enemy: Tank = _open_last_enemy()
				simulation.players[0].lives = 1
				if enemy_first:
					aim_at(enemy)
				if base_falls:
					_aim_at_base()
				if player_dies:
					aim_at(simulation.players[0].tank)
				if not enemy_first:
					aim_at(enemy)
				wait(1)
				var defeat: bool = base_falls or player_dies
				var title: String = "base %s, player %s, enemy first %s" % [base_falls, player_dies, enemy_first]
				check_eq(simulation.enemies_left(), 0, "the last enemy is destroyed: " + title)
				check_eq(simulation.state, Simulation.State.GAME_OVER if defeat else Simulation.State.WON, title)
				check_eq(events_of(GameEvent.Type.GAME_OVER).size(), 1 if defeat else 0, "defeat event: " + title)
				check_eq(events_of(GameEvent.Type.STAGE_WON).size(), 0 if defeat else 1, "victory event: " + title)


func test_last_enemy_and_not_last_life_is_victory() -> void:
	var enemy: Tank = _open_last_enemy()
	aim_at(enemy)
	aim_at(simulation.players[0].tank)
	wait(1)
	check_eq(simulation.state, Simulation.State.WON, "a player waiting to return still wins")


## Enemies arrive by the rules. The player is out of the way of all points.
func _open_battle() -> Tank:
	balance.enemy_limit = 4
	return start(Vector2i(0, 24) * HALF, Direction.UP)


## A battle where 19 enemies are gone and the last one is on the field.
func _open_last_enemy() -> Tank:
	balance.enemy_limit = 1
	balance.enemy_interval = 1
	# An enemy that arrives on a bonus would take it.
	balance.flashing_enemies = []
	start(Vector2i(0, 20) * HALF, Direction.UP)
	while simulation.enemies_left() > 1:
		wait(1)
		aim_at(_enemies()[0])
		wait(1)
	while _enemies().is_empty():
		wait(1)
	return _enemies()[0]


func _aim_at_base() -> void:
	add_bullet(Tank.Team.ENEMY, Vector2i(12 * HALF, 25 * HALF), Direction.RIGHT)


## Events of the last tick about the end.
func _count_ends() -> Array:
	return [GameEvent.Type.BASE_DESTROYED, GameEvent.Type.STAGE_LOST, GameEvent.Type.GAME_OVER, GameEvent.Type.STAGE_WON].map(
		func(type: GameEvent.Type) -> int: return events_of(type).size())


func _enemies() -> Array[Tank]:
	return simulation.tanks.filter(func(tank: Tank) -> bool: return tank.team == Tank.Team.ENEMY)
