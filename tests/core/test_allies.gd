extends "res://tests/support/core_test.gd"
## Several players in one battle: what they do to each other, and what depends on their number.

const PLACE: Vector2i = Vector2i(10, 10) * HALF
const FAR_PLACE: Vector2i = Vector2i(2, 4) * HALF


func test_bullet_of_an_ally_stops_for_set_time() -> void:
	for index: int in 2:
		var tank: Tank = _start_two(index, 2)
		var place: Vector2i = tank.position
		_hit_by_ally(tank)
		var hits: Array[GameEvent] = events_of(GameEvent.Type.BULLET_HIT)
		check_eq([hits.size(), hits[0].surface, simulation.bullets.size()], [1, GameEvent.Surface.TANK, 0], "the bullet stops")
		var stops: Array[GameEvent] = events_of(GameEvent.Type.TANK_STOPPED)
		check_eq(stops.size(), 1, "one event")
		check_eq([stops[0].tank_id, stops[0].team, stops[0].stars, stops[0].position], [tank.id, Tank.Team.PLAYER, 2, tank.center()], "about the tank")
		check_eq(events_of(GameEvent.Type.TANK_HIT).size() + events_of(GameEvent.Type.TANK_DESTROYED).size(), 0, "no damage")
		check_eq([tank.stars, simulation.players[index].lives, simulation.players[1 - index].score], [2, 3, 0], "no star, no life, no points")
		check_eq(simulation.players[1 - index].tank.stopped_left, 0, "the one who fired is not stopped")
		for tick: int in balance.ally_stop_time:
			check(tank.stopped_left > 0, "stopped before tick %d" % tick)
			_command(tank, Direction.LEFT, true)
			check_eq([tank.position, tank.direction, simulation.bullets.size()], [place, Direction.UP, 0], "tick %d of player %d" % [tick, index])
		check_eq(tank.stopped_left, 0, "over")
		_command(tank, Direction.LEFT, true)
		check_eq([tank.position, tank.direction, simulation.bullets.size()], [place + Vector2i(-SPEED, 0), Direction.LEFT, 1], "drives and shoots again")


func test_taking_a_life_of_the_partner() -> void:
	var fire: TankCommand = TankCommand.new(Direction.NONE, true)
	for index: int in 2:
		var tank: Tank = _start_two(index, 3)
		var player: Player = simulation.players[index]
		var partner: Player = simulation.players[1 - index]
		var id: int = Simulation.waiting_id(index)
		player.lives = 1
		tank.stars = 0
		tank.protection_left = 0
		aim_at(tank)
		simulation.tick({tank.id: fire})
		check_eq([player.lives, player.tank], [0, null], "out while shooting")
		simulation.tick({id: fire})
		check_eq([player.lives, partner.lives], [0, 3], "fire held since then takes nothing")
		wait(1)
		partner.lives = 1
		simulation.tick({id: fire})
		check_eq([player.lives, partner.lives], [0, 1], "the last life stays")
		wait(1)
		partner.lives = 2
		check(not simulation.can_take_life(index), "not at once")
		simulation.tick({id: fire})
		check_eq([player.lives, partner.lives], [0, 2], "too early, by somebody who is still shooting")
		check_eq(events_of(GameEvent.Type.LIFE_TAKEN), [], "no event without a life")
		wait(balance.take_life_delay)
		check(simulation.can_take_life(index) and not simulation.can_take_life(1 - index), "possible now")
		simulation.tick({id: fire})
		check_eq([player.lives, partner.lives, player.tank], [1, 1, null], "taken")
		var taken: Array[GameEvent] = events_of(GameEvent.Type.LIFE_TAKEN)
		check_eq(taken.map(func(event: GameEvent) -> Vector2i: return event.position), [player.spawn + Vector2i.ONE * HALF], "one event, where the tank will appear")
		simulation.tick({id: fire})
		check_eq(events_of(GameEvent.Type.LIFE_TAKEN), [], "only once")
		wait(balance.respawn_delay - 2)
		check(player.tank == null, "the usual delay")
		wait(1)
		check(player.tank != null and player.tank.stars == 0, "back without stars")


## By their own tanks and commands, not by bullets of the test.
func test_real_shots() -> void:
	var first: Tank = start(PLACE, Direction.RIGHT, 0, 2)
	var second: Tank = simulation.players[1].tank
	second.position = PLACE + Vector2i(6 * TILE, 0)
	second.direction = Direction.LEFT
	shoot([first.id, second.id])
	# Head-on: they fly through each other.
	var stopped: Array[int] = []
	for tick: int in 100:
		wait(1)
		for event: GameEvent in simulation.events:
			if event.type == GameEvent.Type.BULLET_HIT:
				check_eq(event.surface, GameEvent.Surface.TANK, "not each other")
			elif event.type == GameEvent.Type.TANK_STOPPED:
				stopped.append(event.tank_id)
	stopped.sort()
	check_eq(stopped, [first.id, second.id], "both arrive")


func test_protection_helps() -> void:
	var tank: Tank = _start_two(0)
	tank.protection_left = 2
	for tick: int in 2:
		_hit_by_ally(tank)
		check(events_of(GameEvent.Type.BULLET_HIT)[0].hit_protection, "the bullet stops at the protection")
		check_eq([tank.stopped_left, events_of(GameEvent.Type.TANK_STOPPED).size()], [0, 0], "not stopped in tick %d" % tick)
	_hit_by_ally(tank)
	check(tank.stopped_left > 0, "without protection stopped")


func test_not_stopped_anew_before_the_time_is_over() -> void:
	var tank: Tank = _start_two(0)
	var place: Vector2i = tank.position
	_hit_by_ally(tank)
	for tick: int in balance.ally_stop_time:
		_add_ally_bullet(tank)
		_command(tank, Direction.UP)
		check_eq(events_of(GameEvent.Type.BULLET_HIT).size(), 1, "the bullet stops as well")
		check_eq(events_of(GameEvent.Type.TANK_STOPPED).size(), 0, "nothing new in tick %d" % tick)
	check_eq([tank.stopped_left, tank.position], [0, place], "over at the same time as without them")
	_add_ally_bullet(tank)
	_command(tank, Direction.UP)
	check(tank.position != place and tank.stopped_left > 0, "a tick of freedom, then the next stop")


func test_enemies_harm_a_stopped_tank() -> void:
	var tank: Tank = _start_two(0, 1)
	_hit_by_ally(tank)
	aim_at(tank)
	wait(1)
	check_eq([tank.stars, tank.stopped_left > 0], [0, true], "a star less, still stopped")
	aim_at(tank)
	wait(1)
	check(simulation.players[0].tank == null, "destroyed")
	wait(balance.respawn_delay)
	check_eq(simulation.players[0].tank.stopped_left, 0, "the new tank is free")


## Bullets of both sides in one tick, in either order.
func test_hit_and_stop_in_one_tick() -> void:
	for stars: int in [0, 1]:
		var results: Array[Array] = []
		for ally_first: bool in [true, false]:
			var tank: Tank = _start_two(0, stars)
			if ally_first:
				_add_ally_bullet(tank)
			# From the other side: bullets of enemies that meet it on the way would destroy it.
			add_bullet(Tank.Team.ENEMY, tank.center() + Vector2i(HALF, 0), Direction.LEFT)
			if not ally_first:
				_add_ally_bullet(tank)
			wait(1)
			results.append([tank.stars, tank.stopped_left, simulation.players[0].lives, events_of(GameEvent.Type.TANK_STOPPED).size()])
		check_eq(results[0], results[1], "the order does not matter, %d stars" % stars)
		check_eq(results[0], [0, balance.ally_stop_time, 3, 1] if stars == 1 else [0, 0, 2, 0], "damage and stop, %d stars" % stars)


## A bullet that outlived its tank meets the next tank of the same player.
func test_own_bullet_does_not_stop() -> void:
	for count: int in [1, 2]:
		var tank: Tank = start(PLACE, Direction.UP, 0, count)
		add_bullet(Tank.Team.PLAYER, tank.center() - Vector2i(HALF, 0), Direction.RIGHT)
		simulation.bullets[0].player = simulation.players[0]
		wait(1)
		check_eq([simulation.bullets.size(), tank.stopped_left, events_of(GameEvent.Type.TANK_STOPPED).size()], [0, 0, 0], "%d players" % count)


func test_enemies_do_not_stop_each_other() -> void:
	start(FAR_PLACE, Direction.UP, 0, 2)
	var enemy: Tank = add_enemy(PLACE, Direction.UP)
	add_bullet(Tank.Team.ENEMY, enemy.center() - Vector2i(HALF, 0), Direction.RIGHT)
	wait(1)
	check_eq([simulation.bullets.size(), enemy.stopped_left, events_of(GameEvent.Type.TANK_STOPPED).size()], [0, 0, 0], "only the bullet stops")


## Exactly as with the clock of the enemies: the slide waits and goes on afterwards.
func test_stop_during_a_slide() -> void:
	put("I", 0, 0, 26, 20)
	var places: Array[Array] = []
	for by_clock: bool in [false, true]:
		var tank: Tank = _start_two(0)
		_command(tank, Direction.UP)
		wait(3)
		check(tank.slide_left > 0, "it slides")
		if by_clock:
			wait(1)
			simulation.players_freeze_left = balance.ally_stop_time
		else:
			_hit_by_ally(tank)
		var before: Vector2i = tank.position
		var left: int = tank.slide_left
		wait(balance.ally_stop_time)
		check_eq([tank.position, tank.slide_left], [before, left], "the slide waits, by a clock: %s" % by_clock)
		wait(1)
		check(tank.position != before, "and goes on, by a clock: %s" % by_clock)
		wait(100)
		places.append([tank.position, tank.slide_left])
	check_eq(places[0], places[1], "the same end")


## Both times run side by side, the longer one decides.
func test_stop_and_clock() -> void:
	for clock: int in [balance.ally_stop_time - 5, balance.ally_stop_time + 5]:
		var tank: Tank = _start_two(0)
		var other: Tank = simulation.players[1].tank
		_hit_by_ally(tank)
		simulation.players_freeze_left = clock
		check(simulation.is_frozen(other) and simulation.is_held(other), "the clock stops both")
		var free_after: Dictionary[int, int] = {}
		for tick: int in 40:
			var before: Array[Vector2i] = [tank.position, other.position]
			simulation.tick({tank.id: TankCommand.new(Direction.UP), other.id: TankCommand.new(Direction.UP)})
			for index: int in 2:
				if [tank, other][index].position != before[index] and not free_after.has(index):
					free_after[index] = tick
		check_eq(free_after[0], maxi(clock, balance.ally_stop_time), "the stopped one with a clock of %d" % clock)
		check_eq(free_after[1], clock, "the other one with a clock of %d" % clock)


## A helmet taken while the tank stands still does not free it.
func test_helmet_after_the_stop() -> void:
	var tank: Tank = _start_two(0)
	_hit_by_ally(tank)
	simulation.bonuses = [Bonus.new(0, Bonus.Type.HELMET, tank.position)]
	wait(1)
	check_eq([tank.protection_left, tank.stopped_left], [balance.helmet_time, balance.ally_stop_time - 1], "taken by touch, but the stop goes on")


func test_three_players() -> void:
	stage.player_spawns.append(Vector2i(20, 24))
	balance.enemy_limit = 4
	balance.enemy_limit_per_ally = 2
	start(PLACE, Direction.UP, 0, 3)
	check_eq(simulation.enemy_limit(), 8, "enemies")
	for index: int in 3:
		var tank: Tank = simulation.players[index].tank
		add_bullet(Tank.Team.PLAYER, tank.center() - Vector2i(HALF, 0), Direction.RIGHT)
		simulation.bullets[0].player = simulation.players[(index + 1) % 3]
		wait(1)
		check_eq([tank.stopped_left, events_of(GameEvent.Type.TANK_STOPPED).size()], [balance.ally_stop_time, 1], "player %d" % index)
	for index: int in 3:
		check_eq(simulation.state, Simulation.State.PLAYING, "%d players are out" % index)
		simulation.players[index].lives = 1
		aim_at(simulation.players[index].tank)
		wait(1)
	check_eq(simulation.state, Simulation.State.GAME_OVER, "all are out")


## In a real stage with the real numbers, until nobody else may arrive.
func test_enemy_limit_by_number_of_players() -> void:
	balance = load("res://game/data/balance.tres")
	for case: Array in [[1, 4], [2, 6]]:
		start(PLACE, Direction.UP, 0, case[0])
		_bring_enemies()
		check_eq(_count_enemies(), case[1], "%d players" % case[0])


func test_enemy_limit_stays_when_one_is_out() -> void:
	balance.enemy_limit = 4
	balance.enemy_limit_per_ally = 2
	for index: int in 2:
		start(PLACE, Direction.UP, 0, 2)
		simulation.players[index].lives = 1
		aim_at(simulation.players[index].tank)
		wait(1)
		check_eq(simulation.players[index].lives, 0, "out")
		_bring_enemies()
		check_eq(_count_enemies(), 6, "player %d is out" % (index + 1))


func test_both_hit_the_same_flashing_enemy() -> void:
	for swapped: bool in [false, true]:
		start(FAR_PLACE, Direction.UP, 0, 2)
		var enemy: Tank = add_enemy(PLACE, Direction.UP)
		enemy.is_flashing = true
		for index: int in 2:
			aim_at(enemy)
			simulation.bullets.back().player = simulation.players[1 - index if swapped else index]
		wait(1)
		check_eq(events_of(GameEvent.Type.BONUS_SPAWNED).size(), 1, "one bonus")
		check_eq(simulation.players[0].score + simulation.players[1].score, 100, "paid once")
		check_eq(simulation.players[1 if swapped else 0].score, 100, "to the one whose bullet comes first")


func test_both_out_in_one_tick() -> void:
	for with_last_enemy: bool in [false, true]:
		start(PLACE, Direction.UP, 0, 2)
		if with_last_enemy:
			send_no_more()
		for player: Player in simulation.players:
			player.lives = 1
			aim_at(player.tank)
		wait(1)
		check_eq(events_of(GameEvent.Type.TANK_DESTROYED).size(), 2, "both are destroyed")
		check_eq(simulation.state, Simulation.State.GAME_OVER, "defeat, also with the last enemy gone: %s" % with_last_enemy)


func test_grenade_of_an_enemy_and_two_last_lives() -> void:
	for is_protected: bool in [false, true]:
		start(PLACE, Direction.UP, 0, 2)
		for player: Player in simulation.players:
			player.lives = 1
		simulation.players[1].tank.protection_left = 5 if is_protected else 0
		var enemy: Tank = add_enemy(FAR_PLACE, Direction.UP)
		simulation.bonuses = [Bonus.new(0, Bonus.Type.GRENADE, enemy.position)]
		wait(1)
		check_eq([simulation.players[0].lives, simulation.players[1].lives], [0, 1 if is_protected else 0], "lives")
		check_eq(simulation.state, Simulation.State.PLAYING if is_protected else Simulation.State.GAME_OVER, "one goes on alone, protected: %s" % is_protected)


## Clock, shovel and grenade of one player help both.
func test_shared_bonuses() -> void:
	put("B", 11, 23, 4, 1)
	start(PLACE, Direction.UP, 0, 2)
	var second: Tank = simulation.players[1].tank
	var enemy: Tank = add_enemy(FAR_PLACE, Direction.UP)
	for type: Bonus.Type in [Bonus.Type.CLOCK, Bonus.Type.SHOVEL, Bonus.Type.GRENADE]:
		simulation.bonuses = [Bonus.new(0, type, second.position)]
		wait(1)
	check(simulation.freeze_left > 0 and simulation.steel_wall_left > 0, "clock and shovel")
	check(not simulation.tanks.has(enemy), "grenade")
	check_eq([simulation.players[0].score, simulation.players[1].score], [0, 1500], "points for the one who took them")


func test_extra_life_for_each() -> void:
	start(PLACE, Direction.UP, 0, 2)
	for index: int in 2:
		var player: Player = simulation.players[index]
		player.score = balance.extra_life_score - balance.bonus_points
		simulation.bonuses = [Bonus.new(0, Bonus.Type.STAR, player.tank.position)]
		wait(1)
		check_eq(player.lives, 4, "player %d" % (index + 1))
	check_eq(simulation.players[0].lives, 4, "once each")


## The first player stands at PLACE, the second one at the spawn point. Returns the tank of `index`.
func _start_two(index: int, stars: int = 0) -> Tank:
	start(PLACE, Direction.UP, 0, 2)
	var tank: Tank = simulation.players[index].tank
	tank.stars = stars
	return tank


func _add_ally_bullet(tank: Tank) -> void:
	add_bullet(Tank.Team.PLAYER, tank.center() - Vector2i(HALF, 0), Direction.RIGHT)
	simulation.bullets.back().player = simulation.players[1 - simulation.player_index(tank)]


func _hit_by_ally(tank: Tank) -> void:
	_add_ally_bullet(tank)
	wait(1)


func _command(tank: Tank, direction: int, fire: bool = false) -> void:
	simulation.tick({tank.id: TankCommand.new(direction, fire)})


## As many as may come. They stand still without commands, so their spawn points have to be cleared.
func _bring_enemies() -> void:
	for round_number: int in 8:
		for tank: Tank in simulation.tanks:
			if tank.team == Tank.Team.ENEMY:
				tank.position.y = 4 * TILE
		wait(balance.enemy_interval)


func _count_enemies() -> int:
	return simulation.tanks.filter(func(tank: Tank) -> bool: return tank.team == Tank.Team.ENEMY).size()
