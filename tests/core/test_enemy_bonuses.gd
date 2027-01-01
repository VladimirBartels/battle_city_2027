extends "res://tests/support/core_test.gd"
## Bonuses taken by enemies.

const PLACE: Vector2i = Vector2i(10, 10) * HALF
const FAR_PLACE: Vector2i = Vector2i(20, 4) * HALF
const BotSource: GDScript = preload("res://tests/support/bot_source.gd")


func test_enemy_takes_a_bonus_without_points() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(PLACE - Vector2i(TILE, 0), Direction.RIGHT)
	_put_bonus(Bonus.Type.HELMET, PLACE)
	wait(3)
	check(not simulation.bonuses.is_empty(), "side by side is not a touch")
	simulation.tick({enemy.id: TankCommand.new(Direction.RIGHT)})
	check(simulation.bonuses.is_empty(), "gone for the players")
	var taken: Array[GameEvent] = events_of(GameEvent.Type.BONUS_TAKEN)
	check_eq(taken.size(), 1, "one event")
	check_eq([taken[0].team, taken[0].tank_id, taken[0].points], [Tank.Team.ENEMY, enemy.id, 0], "who took it")
	check_eq([taken[0].bonus.type, taken[0].position], [Bonus.Type.HELMET, PLACE + Vector2i.ONE * HALF], "what and where")
	check_eq(simulation.players[0].score, 0, "no points")
	check_eq(simulation.players[0].tank.protection_left, 0, "no effect for the player")


func test_player_comes_first_in_a_tie() -> void:
	for type: Bonus.Type in Bonus.Type.values():
		start(PLACE - Vector2i(TILE, 0), Direction.RIGHT)
		var enemy: Tank = add_enemy(PLACE + Vector2i(TILE, 0), Direction.LEFT)
		_put_bonus(type, PLACE)
		simulation.tick({0: TankCommand.new(Direction.RIGHT), enemy.id: TankCommand.new(Direction.LEFT)})
		check_eq(events_of(GameEvent.Type.BONUS_TAKEN).size(), 1, "taken once")
		check_eq(events_of(GameEvent.Type.BONUS_TAKEN)[0].team, Tank.Team.PLAYER, "by the player, type %d" % type)
		check_eq([simulation.players_freeze_left, simulation.open_wall_left, enemy.stars], [0, 0, 0], "nothing for the enemy")


func test_frozen_enemy_takes_nothing() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	add_enemy(PLACE, Direction.UP)
	simulation.freeze_left = 10
	_put_bonus(Bonus.Type.STAR, PLACE)
	wait(9)
	check(not simulation.bonuses.is_empty(), "the bonus stays")
	wait(2)
	check(simulation.bonuses.is_empty(), "until the clock is over")


## The first in the list gets it, and only once.
func test_two_enemies_at_one_bonus() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var first: Tank = add_enemy(PLACE - Vector2i(HALF, 0), Direction.UP)
	var second: Tank = add_enemy(PLACE + Vector2i(HALF, 0), Direction.UP)
	_put_bonus(Bonus.Type.STAR, PLACE)
	wait(1)
	check_eq([first.stars, second.stars], [1, 0], "stars")


func test_enemy_takes_all_bonuses_it_touches() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(PLACE, Direction.UP)
	simulation.bonuses = [
		Bonus.new(0, Bonus.Type.STAR, PLACE - Vector2i(HALF, 0)), Bonus.new(1, Bonus.Type.HELMET, PLACE + Vector2i(HALF + 1, 0)),
	]
	wait(1)
	check(simulation.bonuses.is_empty(), "both are gone")
	check_eq([enemy.stars, enemy.protection_left], [1, balance.enemy_helmet_time], "both effects")
	var taken: Array[GameEvent] = events_of(GameEvent.Type.BONUS_TAKEN)
	check_eq(taken.map(func(event: GameEvent) -> int: return event.bonus.id), [0, 1], "an event for each")
	check(taken.all(func(event: GameEvent) -> bool: return event.tank_id == enemy.id and event.points == 0), "by the enemy, without points")
	check_eq(simulation.players[0].score, 0, "no points")


## The player gets the one both touch, the enemy keeps the one that only it touches, whatever their order.
func test_player_and_enemy_at_two_bonuses() -> void:
	for swapped: bool in [false, true]:
		var tank: Tank = start(PLACE - Vector2i(TILE, 0), Direction.UP)
		var enemy: Tank = add_enemy(PLACE + Vector2i(HALF, 0), Direction.UP)
		simulation.bonuses = [
			Bonus.new(0, Bonus.Type.STAR, PLACE - Vector2i(HALF, 0)), Bonus.new(1, Bonus.Type.STAR, PLACE + Vector2i(TILE, 0)),
		]
		enemy.position.x -= 1
		if swapped:
			simulation.bonuses.reverse()
		wait(1)
		check_eq([tank.stars, enemy.stars], [1, 1], "one each, swapped %s" % swapped)
		check_eq(simulation.players[0].score, 500, "points for one, swapped %s" % swapped)


## What a player takes works before an enemy gets anything, whatever the order of the bonuses.
func test_player_takes_grenade_or_clock_before_the_enemy() -> void:
	for type: Bonus.Type in [Bonus.Type.GRENADE, Bonus.Type.CLOCK, Bonus.Type.SHOVEL]:
		for swapped: bool in [false, true]:
			var tank: Tank = start(Vector2i(4, 20) * HALF, Direction.UP)
			var enemies: Array[Tank] = [add_enemy(FAR_PLACE, Direction.UP), add_enemy(PLACE, Direction.UP)]
			simulation.bonuses = [Bonus.new(0, type, tank.position), Bonus.new(1, Bonus.Type.STAR, PLACE)]
			if swapped:
				simulation.bonuses.reverse()
			wait(1)
			var title: String = "type %d, swapped %s" % [type, swapped]
			var gets_it: bool = type == Bonus.Type.SHOVEL
			check_eq(simulation.bonuses.is_empty(), gets_it, "the bonus of the enemy: " + title)
			check_eq(enemies[1].stars, int(gets_it), "star: " + title)
			check_eq(events_of(GameEvent.Type.BONUS_TAKEN).size(), 2 if gets_it else 1, "events: " + title)


## The grenade of an enemy comes after the player has taken what it touches, and changes the list of tanks meanwhile.
func test_grenade_of_an_enemy_and_other_bonuses_in_one_tick() -> void:
	for swapped: bool in [false, true]:
		start(Vector2i(4, 20) * HALF, Direction.UP, 0, 2)
		var enemies: Array[Tank] = [add_enemy(PLACE, Direction.UP), add_enemy(FAR_PLACE, Direction.UP)]
		simulation.bonuses = [
			Bonus.new(0, Bonus.Type.GRENADE, PLACE), Bonus.new(1, Bonus.Type.STAR, FAR_PLACE),
			Bonus.new(2, Bonus.Type.STAR, simulation.players[1].tank.position),
		]
		if swapped:
			simulation.bonuses.reverse()
		wait(1)
		check(simulation.bonuses.is_empty(), "all are taken, swapped %s" % swapped)
		check(simulation.players[0].tank == null, "the first player is hit, swapped %s" % swapped)
		check(simulation.players[1].tank != null and simulation.players[1].tank.stars == 0, "the star has saved the second, swapped %s" % swapped)
		check_eq([enemies[0].stars, enemies[1].stars], [0, 1], "no enemy is left out, swapped %s" % swapped)


## A tank destroyed by a bullet before takes none of them.
func test_destroyed_player_takes_nothing() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	simulation.bonuses = [
		Bonus.new(0, Bonus.Type.HELMET, PLACE - Vector2i(HALF, 0)), Bonus.new(1, Bonus.Type.STAR, PLACE + Vector2i(HALF + 1, 0)),
	]
	aim_at(tank)
	wait(1)
	check_eq([simulation.bonuses.size(), simulation.players[0].score], [2, 0], "both stay")


func test_new_bonus_keeps_away_from_enemies() -> void:
	# Two corridors. Enemies fill all of the first but its end.
	put("S", 0, 4, 26, 18)
	put(".", 2, 4, 2, 18)
	for attempt: int in 40:
		simulation = Simulation.new(stage, balance, make_generator(attempt))
		var others: Array[Tank] = []
		for index: int in 6:
			others.append(add_enemy(Vector2i(index * 4, 0) * HALF, Direction.UP))
		var carrier: Tank = add_enemy(Vector2i(2, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
		carrier.is_flashing = true
		aim_at(carrier)
		wait(1)
		var spawned: Array[GameEvent] = events_of(GameEvent.Type.BONUS_SPAWNED)
		check_eq(spawned.size(), 1, "a bonus")
		for enemy: Tank in others + [carrier]:
			check(not enemy.rect().intersects(spawned[0].bonus.rect()), "no enemy is there, attempt %d" % attempt)


func test_no_bonus_without_a_free_place() -> void:
	# The player's place is the only one, and an enemy stands on it.
	put("S", 0, 0, 26, 24)
	put("S", 0, 24, 8, 2)
	put("S", 10, 24, 2, 2)
	put("S", 14, 24, 12, 2)
	start(Vector2i(0, 0), Direction.UP)
	var carrier: Tank = add_enemy(Vector2i(8, 24) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	carrier.is_flashing = true
	aim_at(carrier)
	wait(1)
	check(simulation.bonuses.is_empty() and events_of(GameEvent.Type.BONUS_SPAWNED).is_empty(), "nothing appears")


func test_star_steps() -> void:
	# Speed, limit, depth and steel after every star.
	var steps: Array[Array] = [[FAST, 1, 1, false], [FAST, 2, 1, false], [FAST, 2, 2, true], [FAST, 2, 2, true]]
	for type: Tank.EnemyType in [Tank.EnemyType.BASIC, Tank.EnemyType.FAST, Tank.EnemyType.RAPID_FIRE, Tank.EnemyType.ARMORED]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(Vector2i(2, 10) * HALF, Direction.RIGHT, type)
		var origin: int = 1 if type == Tank.EnemyType.RAPID_FIRE else 0
		check_eq([enemy.stars, enemy.is_improved], [origin, false], "on arrival, type %d" % type)
		_check_shots(enemy, [balance.enemies[type].bullet_speed, 1, 1, false], "without a star, type %d" % type)
		for count: int in range(1, 5 - origin):
			_give(Bonus.Type.STAR, enemy)
			var stars: int = mini(origin + count, Tank.MAX_STARS)
			check_eq([enemy.stars, enemy.is_improved, enemy.hits_left], [stars, true, balance.enemies[type].hits], "step, type %d" % type)
			_check_shots(enemy, steps[stars - 1], "%d stars, type %d" % [stars, type])
		check_eq(enemy.speed, balance.enemies[type].speed, "the tank is as fast as before")


## The table of the players must not make an enemy worse than its type.
func test_star_never_weakens() -> void:
	var stats: EnemyStats = balance.enemies[Tank.EnemyType.RAPID_FIRE]
	stats.bullet_speed = FAST + 10
	stats.bullet_limit = 3
	stats.brick_depth = 3
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(2, 10) * HALF, Direction.RIGHT, Tank.EnemyType.RAPID_FIRE)
	_give(Bonus.Type.STAR, enemy)
	_check_shots(enemy, [FAST + 10, 3, 3, false], "its own values are better")


## A rank is no armor, and points are the same.
func test_improved_enemy_dies_as_before() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(PLACE, Direction.UP)
	for count: int in 3:
		_give(Bonus.Type.STAR, enemy)
	_shoot_at(enemy)
	wait(1)
	check(not simulation.tanks.has(enemy), "one hit is enough")
	check_eq(simulation.players[0].score, 100, "usual points")


## Also the steel of the players' shovel. The base falls only to a second bullet.
func test_improved_enemy_pierces_steel_wall() -> void:
	_put_wall()
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(12, 18) * HALF, Direction.DOWN)
	for count: int in 3:
		_give(Bonus.Type.STAR, enemy)
	_give(Bonus.Type.SHOVEL, simulation.players[0].tank)
	shoot([enemy.id])
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.STEEL], "stops at the wall")
	check_eq(cells(22, 46, 8, 2), PackedStringArray(["SS....SS", "SS....SS"]), "two half tiles are gone")
	check(simulation.field.base_alive, "the base stands")
	var second: Simulation = simulation
	wait(simulation.steel_wall_left)
	check_eq(cells(22, 46, 8, 2), PackedStringArray(["BBBBBBBB", "BBBBBBBB"]), "intact brick when the time is up")
	shoot([enemy.id])
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.BRICK], "brick")
	check_eq(cells(22, 46, 8, 2), PackedStringArray(["BB....BB", "BB....BB"]), "both layers at once, like a player with 3 stars")
	shoot([enemy.id])
	wait_for_hits()
	check(not second.field.base_alive and second.state == Simulation.State.GAME_OVER, "then the base falls")


func test_grenade_is_one_hit_for_every_player() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP, 2, 2)
	var enemy: Tank = add_enemy(PLACE, Direction.UP)
	var other: Tank = add_enemy(FAR_PLACE, Direction.UP)
	_give(Bonus.Type.GRENADE, enemy)
	check_eq([simulation.players[0].tank.stars, simulation.players[0].lives], [1, 3], "a star less")
	check(simulation.players[1].tank == null and simulation.players[1].lives == 2, "without stars destroyed")
	check_eq([events_of(GameEvent.Type.TANK_HIT).size(), events_of(GameEvent.Type.TANK_DESTROYED).size()], [1, 1], "events")
	check(simulation.tanks.has(enemy) and simulation.tanks.has(other), "enemies are not harmed")
	# The second one is waiting for a tank now.
	simulation.players[0].tank.protection_left = 5
	_give(Bonus.Type.GRENADE, enemy)
	check_eq([simulation.players[0].tank.stars, simulation.players[1].lives], [1, 2], "protected, and not on the field")
	wait(balance.respawn_delay)
	check(simulation.players[1].tank != null, "returns as usual")


func test_grenade_takes_the_last_life() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	simulation.players[0].lives = 1
	_give(Bonus.Type.GRENADE, add_enemy(PLACE, Direction.UP))
	check_eq(simulation.state, Simulation.State.GAME_OVER, "defeat")


## A hit and the grenade in one tick count as two.
func test_grenade_and_bullet_in_one_tick() -> void:
	var tank: Tank = start(Vector2i(4, 20) * HALF, Direction.UP, 2)
	aim_at(tank)
	_give(Bonus.Type.GRENADE, add_enemy(PLACE, Direction.UP))
	check_eq([tank.stars, simulation.players[0].lives], [0, 3], "two stars less")


func test_clock_stops_players_for_set_time() -> void:
	var tank: Tank = start(PLACE, Direction.UP, 0, 2)
	var second: Tank = simulation.players[1].tank
	var enemy: Tank = add_enemy(FAR_PLACE, Direction.RIGHT)
	var commands: Dictionary[int, TankCommand] = {
		0: TankCommand.new(Direction.UP, true), second.id: TankCommand.new(Direction.UP),
		enemy.id: TankCommand.new(Direction.DOWN),
	}
	_put_bonus(Bonus.Type.CLOCK, enemy.position)
	simulation.tick(commands)
	var place: Vector2i = tank.position
	check_eq(place, PLACE - Vector2i(0, SPEED), "still moves in the tick of the pickup")
	check_eq(simulation.bullets.size(), 1, "and shoots")
	var tip: Vector2i = simulation.bullets[0].position
	simulation.tick(commands)
	check_eq(simulation.bullets[0].position, tip - Vector2i(0, SLOW), "a bullet in flight keeps going")
	simulation.bullets.clear()
	var enemy_place: Vector2i = enemy.position
	commands[0].direction = Direction.LEFT
	for tick: int in balance.players_clock_time - 1:
		check(simulation.is_frozen(tank) and simulation.is_frozen(second) and not simulation.is_frozen(enemy), "players only, tick %d" % tick)
		simulation.tick(commands)
		check_eq([tank.position, tank.direction], [place, Direction.UP], "neither moves nor turns")
		check(simulation.bullets.is_empty(), "does not shoot")
	check(enemy.position != enemy_place, "the enemy drives on")
	check(not simulation.is_frozen(tank), "the time is up")
	simulation.tick(commands)
	check_eq(tank.direction, Direction.LEFT, "held keys count again")
	check_eq(simulation.bullets.size(), 1, "and the shot")


func test_clock_and_slide() -> void:
	put("I", 0, 0, 26, 24)
	var tank: Tank = start(PLACE, Direction.RIGHT)
	var enemy: Tank = add_enemy(FAR_PLACE, Direction.UP)
	drive(Direction.RIGHT)
	_put_bonus(Bonus.Type.CLOCK, enemy.position)
	wait(1)
	var place: Vector2i = tank.position
	var left: int = tank.slide_left
	check(left > 0, "was sliding")
	wait(balance.players_clock_time)
	check_eq([tank.position, tank.slide_left], [place, left], "stands still")
	wait(1)
	check_eq(tank.position.x, place.x + SPEED, "goes on like a frozen enemy")


## The time of the protection and the wait for a new tank go on.
func test_clock_protection_and_respawn() -> void:
	start(PLACE, Direction.UP, 0, 2)
	balance.players_clock_time = 100
	simulation.players[0].tank.protection_left = 10
	aim_at(simulation.players[1].tank)
	_give(Bonus.Type.CLOCK, add_enemy(FAR_PLACE, Direction.UP))
	wait(balance.respawn_delay)
	check_eq(simulation.players[0].tank.protection_left, 0, "protection is over")
	aim_at(simulation.players[0].tank)
	wait(1)
	check(simulation.players[0].tank == null, "a frozen tank can be hit")
	var second: Tank = simulation.players[1].tank
	check(second != null and simulation.is_frozen(second), "a new tank stands still as well")


func test_two_clocks_do_not_touch_each_other() -> void:
	start(PLACE, Direction.UP)
	var enemy: Tank = add_enemy(FAR_PLACE, Direction.UP)
	_give(Bonus.Type.CLOCK, enemy)
	_give(Bonus.Type.CLOCK, simulation.players[0].tank)
	check_eq(
		[simulation.players_freeze_left, simulation.freeze_left], [balance.players_clock_time - 1, balance.clock_time], "both run"
	)
	_put_bonus(Bonus.Type.CLOCK, enemy.position)
	wait(5)
	check_eq(simulation.players_freeze_left, balance.players_clock_time - 6, "not started anew by a frozen enemy")


func test_shovel_opens_the_wall_for_set_time() -> void:
	for with_steel: bool in [false, true]:
		stage = make_stage()
		_put_wall()
		start(PLACE, Direction.UP)
		var enemy: Tank = add_enemy(FAR_PLACE, Direction.UP)
		if with_steel:
			_give(Bonus.Type.SHOVEL, simulation.players[0].tank)
			check_eq(_wall(), "S".repeat(32), "steel")
		simulation.field.remove_brick(47 * Field.GRID + 28)
		_give(Bonus.Type.SHOVEL, enemy)
		check_eq(_wall(), ".".repeat(32), "no wall, steel before: %s" % with_steel)
		check(simulation.field.base_alive, "the base stands")
		check_eq([simulation.steel_wall_left, simulation.open_wall_left], [0, balance.open_wall_time], "only one is running")
		wait(balance.open_wall_time - 1)
		check_eq(_wall(), ".".repeat(32), "until the last tick")
		wait(1)
		check_eq(_wall(), "B".repeat(32), "intact brick again")
		wait(balance.shovel_time + 10)
		check_eq(_wall(), "B".repeat(32), "for good")


func test_players_shovel_ends_the_open_wall() -> void:
	_put_wall()
	start(PLACE, Direction.UP)
	_give(Bonus.Type.SHOVEL, add_enemy(FAR_PLACE, Direction.UP))
	_give(Bonus.Type.SHOVEL, simulation.players[0].tank)
	check_eq(_wall(), "S".repeat(32), "steel at once")
	wait(balance.open_wall_time)
	check_eq(_wall(), "S".repeat(32), "the time of the other shovel does not matter any more")
	wait(balance.shovel_time - balance.open_wall_time)
	check_eq(_wall(), "B".repeat(32), "brick at the end")


## Tanks of both sides may stand where the wall was. A bullet there stops at the new wall.
func test_wall_returns_around_tanks_and_bullets() -> void:
	_put_wall()
	var tank: Tank = start(PLACE, Direction.UP)
	var enemy: Tank = add_enemy(FAR_PLACE, Direction.UP)
	_give(Bonus.Type.SHOVEL, enemy)
	tank.position = Vector2i(10, 22) * HALF
	enemy.position = Vector2i(14, 24) * HALF
	wait(balance.open_wall_time - 1)
	# In the middle of the wall above the base, one tick from it.
	add_bullet(Tank.Team.ENEMY, Vector2i(13 * HALF, 23 * HALF + 10), Direction.DOWN)
	simulation.bullets[0].speed = SLOW
	wait(1)
	check_eq(cells(22, 46, 8, 6), PackedStringArray([
		"..BBBBBB", "..BBBBBB", "BBEEEE..", "BBEEEE..", "BBEEEE..", "BBEEEE..",
	]), "skipped under both tanks")
	check(simulation.field.is_free(tank.position) and simulation.field.is_free(enemy.position), "nobody is stuck")
	wait_for_hits()
	check(simulation.field.base_alive, "the wall stops the bullet")


func test_open_wall_lets_a_bullet_through() -> void:
	_put_wall()
	start(PLACE, Direction.UP)
	_give(Bonus.Type.SHOVEL, add_enemy(FAR_PLACE, Direction.UP))
	add_bullet(Tank.Team.ENEMY, Vector2i(13, 21) * HALF, Direction.DOWN)
	wait_for_hits()
	check(not simulation.field.base_alive, "one bullet is enough")


func test_shovel_leaves_other_terrain_alone() -> void:
	_put_wall()
	put("W", 11, 23)
	put("S", 12, 23)
	start(PLACE, Direction.UP)
	_give(Bonus.Type.SHOVEL, add_enemy(FAR_PLACE, Direction.UP))
	check_eq(cells(22, 46, 8, 1), PackedStringArray(["WWSS...."]), "water and steel of the map stay")


func test_helmet_protects_the_enemy_for_set_time() -> void:
	for last_tick: bool in [true, false]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(PLACE, Direction.UP)
		enemy.is_flashing = true
		_give(Bonus.Type.HELMET, enemy)
		wait(balance.enemy_helmet_time - (1 if last_tick else 0))
		aim_at(enemy)
		wait(1)
		check_eq(simulation.tanks.has(enemy), last_tick, "alive, last tick of the helmet: %s" % last_tick)
		check_eq(simulation.bonuses.is_empty(), last_tick, "a harmless hit brings no bonus: %s" % last_tick)


## "Cannot be harmed" also holds against the grenade.
func test_helmet_and_the_grenade_of_a_player() -> void:
	var tank: Tank = start(Vector2i(0, 20) * HALF, Direction.UP)
	var guarded: Tank = add_enemy(PLACE, Direction.UP)
	var usual: Tank = add_enemy(FAR_PLACE, Direction.UP)
	_give(Bonus.Type.HELMET, guarded)
	_give(Bonus.Type.GRENADE, tank)
	check(simulation.tanks.has(guarded) and not simulation.tanks.has(usual), "only the other one is destroyed")


func test_tank_brings_back_the_last_destroyed() -> void:
	stage.enemies = "BFRA".repeat(5)
	_open_battle()
	var enemies: Array[Tank] = _bring(4)
	enemies[2].stars = 3
	enemies[2].is_improved = true
	_kill(enemies[0])
	_kill(enemies[2])
	check_eq(_gone(), [0, 2], "two are gone")
	balance.enemy_limit = 0
	_give(Bonus.Type.TANK, enemies[1])
	check_eq(_gone(), [0], "the last one is back")
	check_eq(simulation.enemies_left(), 19, "one more to destroy")
	check_eq(simulation.remaining_order().count(2), 1, "once in the list")
	check_eq(simulation.players[0].lives, 3, "no life for anybody")
	_give(Bonus.Type.TANK, enemies[1])
	check_eq([_gone(), simulation.enemies_left()], [[], 20], "then the one before")
	_give(Bonus.Type.TANK, enemies[1])
	check_eq([_gone(), simulation.enemies_left()], [[], 20], "nobody is left to come back")
	for enemy: Tank in [enemies[1], enemies[3]]:
		_kill(enemy)
	balance.enemy_limit = 1
	var order: Array[int] = []
	for count: int in 18:
		var enemy: Tank = _bring(1)[0]
		order.append(enemy.order_index)
		check_eq(enemy.enemy_type, enemy.order_index % 4, "its own type")
		if enemy.order_index == 2:
			check_eq([enemy.stars, enemy.is_improved], [1, false], "without its rank")
		_kill(enemy)
	check_eq(order, range(4, 20) + [2, 0], "after all others, in the order of their return")
	check_eq(simulation.state, Simulation.State.WON, "then the stage is won")


func test_same_enemy_comes_back_twice() -> void:
	_open_battle()
	var enemies: Array[Tank] = _bring(2)
	send_no_more()
	for round_number: int in 2:
		var target: Tank = enemies[0] if round_number == 0 else simulation.tanks[-1]
		var before: int = simulation.players[0].score
		_shoot_at(target)
		wait(1)
		check_eq(simulation.players[0].score, before + 100, "points every time")
		_give(Bonus.Type.TANK, enemies[1])
		_bring(1)
		check_eq(simulation.tanks[-1].order_index, 0, "the same one again")
		check(simulation.tanks[-1] != target, "in a new tank")
		check_eq(simulation.remaining_order().size(), 2, "nobody twice in the list")


func test_flashing_enemy_comes_back_without_flashing() -> void:
	balance.flashing_enemies = [1, 3]
	_open_battle()
	var enemies: Array[Tank] = _bring(2)
	check(enemies[0].is_flashing and not enemies[1].is_flashing, "the first one flashes")
	simulation.tanks.erase(enemies[0])
	simulation.get("_destroyed").append(0)
	_give(Bonus.Type.TANK, enemies[1])
	var left: Array = simulation.get("_waiting")
	left.assign([0, 2])
	# It must not limit the time of a bonus either.
	_put_bonus(Bonus.Type.STAR, FAR_PLACE)
	var again: Tank = _bring(1)[0]
	check(again.order_index == 0 and not again.is_flashing and simulation.bonuses[0].time_left == 0, "not a second time")
	check(_bring(1)[0].is_flashing and simulation.bonuses[0].time_left > 0, "the third one as usual")


func test_return_after_a_grenade() -> void:
	_open_battle()
	_bring(4)
	balance.enemy_limit = 0
	_give(Bonus.Type.GRENADE, simulation.players[0].tank)
	check_eq(_gone(), [0, 1, 2, 3], "four are gone")
	var extra: Tank = add_enemy(FAR_PLACE, Direction.UP)
	_give(Bonus.Type.TANK, extra)
	check_eq(_gone(), [0, 1, 2], "the last of them is back")
	# An enemy outside of the order has nothing to come back to.
	_kill(extra)
	_give(Bonus.Type.TANK, add_enemy(FAR_PLACE, Direction.UP))
	check_eq(_gone(), [0, 1], "the next one, not the extra enemy")


## The last enemy alive takes the bonus: the battle goes on until its companion is destroyed again.
func test_last_enemy_calls_for_help() -> void:
	_open_battle()
	var enemies: Array[Tank] = _bring(2)
	send_no_more()
	_kill(enemies[0])
	balance.enemy_limit = 0
	_give(Bonus.Type.TANK, enemies[1])
	_kill(enemies[1])
	check_eq([simulation.enemies_left(), simulation.state], [1, Simulation.State.PLAYING], "one is still to come")
	balance.enemy_limit = 4
	_kill(_bring(1)[0])
	check_eq(simulation.state, Simulation.State.WON, "now it is over")


func test_tank_without_a_destroyed_enemy() -> void:
	_open_battle()
	var enemy: Tank = _bring(1)[0]
	_give(Bonus.Type.TANK, enemy)
	check(simulation.bonuses.is_empty(), "the bonus is gone")
	check_eq([_gone(), simulation.enemies_left()], [[], 20], "nothing happens")


## Real battles with many bonuses under the tanks of enemies: they end, repeat, and the lists stay in order.
func test_full_battles() -> void:
	balance = load("res://game/data/balance.tres")
	for number: int in [1, 10]:
		stage = load("res://game/data/stages/stage_%02d.tres" % number)
		var results: Array[Array] = []
		var taken: Dictionary[int, bool] = {}
		for run: int in 2:
			simulation = Simulation.new(stage, balance, make_generator(3))
			var commands: BattleCommands = BattleCommands.new(
				simulation, [BotSource.new(simulation)] as Array[CommandSource], balance.enemy_behavior, make_generator(2)
			)
			simulation.players[0].lives = 1000
			var ticks: int = 0
			while simulation.state == Simulation.State.PLAYING and ticks < 30000:
				ticks += 1
				var enemies: Array[Tank] = _enemies()
				if ticks % 300 == 0 and ticks < 9000 and not enemies.is_empty():
					var type: Bonus.Type = (ticks / 300 % Bonus.Type.size()) as Bonus.Type
					simulation.bonuses.append(Bonus.new(1000 + ticks, type, enemies[0].position))
				simulation.tick(commands.next_commands())
				for event: GameEvent in events_of(GameEvent.Type.BONUS_TAKEN):
					if event.team == Tank.Team.ENEMY:
						taken[event.bonus.type] = true
				var remaining: Array[int] = simulation.remaining_order()
				var destroyed: Array = simulation.get("_destroyed")
				if remaining.size() + destroyed.size() != Stage.ENEMY_COUNT or remaining.any(destroyed.has):
					check(false, "every enemy is in one list, tick %d" % ticks)
					return
			check(simulation.state != Simulation.State.PLAYING, "stage %d ends" % number)
			results.append(snapshot(simulation) + [ticks])
		check_eq(results[0], results[1], "the same battle again, stage %d" % number)
		check_eq(taken.size(), Bonus.Type.size(), "every bonus was taken by an enemy, stage %d" % number)


## Speed of a bullet, bullets in flight at once, depth, steel.
func _check_shots(enemy: Tank, expected: Array, title: String) -> void:
	simulation.bullets.clear()
	enemy.shot_pause_left = 0
	for attempt: int in 4:
		shoot([enemy.id])
		if attempt == 0:
			var bullet: Bullet = simulation.bullets[0]
			check_eq([bullet.speed, bullet.brick_depth, bullet.pierces_steel], [expected[0], expected[2], expected[3]], title)
		for bullet: Bullet in simulation.bullets:
			bullet.position = enemy.muzzle()
		enemy.shot_pause_left = 0
	check_eq(simulation.bullets.size(), expected[1], "bullets at once: " + title)
	simulation.bullets.clear()


## A tank takes a bonus in this tick.
func _give(type: Bonus.Type, tank: Tank) -> void:
	_put_bonus(type, tank.position)
	wait(1)


## The only one on the field.
func _put_bonus(type: Bonus.Type, position: Vector2i) -> void:
	simulation.bonuses = [Bonus.new(1000, type, position)]


func _shoot_at(enemy: Tank) -> void:
	aim_at(enemy)
	simulation.bullets.back().player = simulation.players[0]


func _kill(enemy: Tank) -> void:
	enemy.hits_left = 1
	aim_at(enemy)
	wait(1)
	check(not simulation.tanks.has(enemy), "destroyed")


func _open_battle() -> void:
	balance.enemy_limit = 4
	balance.enemy_interval = 5
	start(Vector2i(0, 20) * HALF, Direction.UP)


## Waits for the next enemies and moves them away from the points.
func _bring(count: int) -> Array[Tank]:
	var result: Array[Tank] = []
	while result.size() < count:
		var known: Array[Tank] = simulation.tanks.duplicate()
		wait(1)
		for tank: Tank in simulation.tanks:
			if tank.team == Tank.Team.ENEMY and not known.has(tank):
				result.append(tank)
				var column: int = 0
				while TankMotion.is_taken(Vector2i(column, 14) * HALF, simulation.tanks):
					column += 4
				tank.position = Vector2i(column, 14) * HALF
	return result


## Indices of the destroyed enemies.
func _gone() -> Array:
	var remaining: Array[int] = simulation.remaining_order()
	return range(Stage.ENEMY_COUNT).filter(func(index: int) -> bool: return not remaining.has(index))


func _put_wall() -> void:
	put("B", 11, 23, 4, 3)
	put("E", 12, 24, 2, 2)


## The cells around the base, 32 of them.
func _wall() -> String:
	return "".join(cells(22, 46, 8, 6)).replace("E", "")


func _enemies() -> Array[Tank]:
	return simulation.tanks.filter(func(tank: Tank) -> bool: return tank.team == Tank.Team.ENEMY)
