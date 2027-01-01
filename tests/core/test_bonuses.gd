extends "res://tests/support/core_test.gd"
## Flashing enemies, where bonuses appear, who takes them and what they do.

const PLACE: Vector2i = Vector2i(10, 10) * HALF
const CARRIER_PLACE: Vector2i = Vector2i(20, 10) * HALF
const REAL_STAGE: String = "res://game/data/stages/stage_01.tres"
const REAL_BALANCE: String = "res://game/data/balance.tres"


func test_enemies_4_11_and_18_flash() -> void:
	for symbol: String in Stage.ENEMY_SYMBOLS:
		stage.enemies = symbol.repeat(Stage.ENEMY_COUNT)
		balance.enemy_limit = 1
		balance.enemy_interval = 1
		start(Vector2i(0, 20) * HALF, Direction.UP)
		var flashing: Array[int] = []
		for number: int in range(1, 21):
			wait(1)
			var enemy: Tank = _enemies()[0]
			if enemy.is_flashing:
				flashing.append(number)
			simulation.tanks.erase(enemy)
		check_eq(flashing, [4, 11, 18] as Array[int], "flashing enemies of type " + symbol)


func test_first_hit_creates_bonus() -> void:
	for type: int in 4:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = _add_flashing(PLACE, type as Tank.EnemyType)
		aim_at(enemy)
		wait(1)
		check(not simulation.bonuses.is_empty(), "bonus after the first hit, type %d" % type)
		check_eq(simulation.tanks.has(enemy), type == Tank.EnemyType.ARMORED, "only the armored tank survives")
		check(not enemy.is_flashing, "stops flashing, type %d" % type)
		var spawned: Array[GameEvent] = events_of(GameEvent.Type.BONUS_SPAWNED)
		check_eq(spawned.size(), 1, "one event, type %d" % type)
		check_eq(spawned[0].position, simulation.bonuses[0].center(), "place in the event")
		if type == Tank.EnemyType.ARMORED:
			var first: Bonus = simulation.bonuses[0]
			for hit: int in 3:
				aim_at(enemy)
				wait(1)
				check_eq(events_of(GameEvent.Type.BONUS_SPAWNED).size(), 0, "no second bonus from the same tank")
			check(not simulation.tanks.has(enemy) and simulation.bonuses.size() == 1, "destroyed, no other bonus")
			check(simulation.bonuses[0] == first, "the bonus is the same")


func test_usual_enemy_and_harmless_hit_bring_nothing() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	aim_at(add_enemy(PLACE, Direction.UP))
	var flashing: Tank = _add_flashing(Vector2i(20, 10) * HALF)
	add_bullet(Tank.Team.ENEMY, flashing.center() - Vector2i(HALF, 0), Direction.RIGHT)
	wait(1)
	check(simulation.bonuses.is_empty(), "no bonus")
	check(flashing.is_flashing, "a bullet of its own side changes nothing")


## After the arrival it can be taken for exactly so many ticks.
func test_old_bonus_stays_for_a_while_after_a_flashing_arrival() -> void:
	for is_shipped: bool in [false, true]:
		if is_shipped:
			balance.old_bonus_time = (load(REAL_BALANCE) as Balance).old_bonus_time
		var old: Bonus = _start_countdown()
		for tick: int in balance.old_bonus_time - 1:
			wait(1)
			check(simulation.bonuses.has(old), "still there after tick %d" % (tick + 1))
		wait(1)
		check(simulation.bonuses.is_empty(), "gone after the last tick")
		check(simulation.events.is_empty(), "without an event")
		simulation.players[0].tank.position = PLACE
		wait(1)
		check_eq(simulation.players[0].score, 0, "nothing to take any more")


func test_old_bonus_is_taken_in_its_first_and_last_tick() -> void:
	for ticks: int in [1, balance.old_bonus_time]:
		for by_player: bool in [true, false]:
			var old: Bonus = _start_countdown()
			wait(ticks - 1)
			var tank: Tank = simulation.players[0].tank if by_player else _enemies()[0]
			tank.position = PLACE
			wait(1)
			var title: String = "tick %d, by the player %s" % [ticks, by_player]
			var taken: Array[GameEvent] = events_of(GameEvent.Type.BONUS_TAKEN)
			check(taken.size() == 1 and taken[0].bonus == old, "taken: " + title)
			check(simulation.bonuses.is_empty(), "gone: " + title)
			check_eq([tank.stars, simulation.players[0].score], [1, 500 if by_player else 0], "effect and points: " + title)


## The flashing enemy is hit one second after its arrival: the old bonus stays for two more seconds, the new one for good.
func test_new_bonus_does_not_change_the_time_of_an_old_one() -> void:
	balance.old_bonus_time = 180
	for attempt: int in 30:
		var old: Bonus = _start_countdown(attempt)
		_enemies()[0].enemy_type = Tank.EnemyType.ARMORED
		_enemies()[0].hits_left = 4
		wait(59)
		aim_at(_enemies()[0])
		wait(1)
		check_eq([simulation.bonuses.size(), old.time_left], [2, 120], "both are there after 60 ticks, attempt %d" % attempt)
		if simulation.bonuses.size() < 2:
			return
		var new: Bonus = simulation.bonuses[1]
		check(simulation.bonuses[0] == old and not old.rect().intersects(new.rect()), "side by side, attempt %d" % attempt)
		wait(119)
		check_eq(simulation.bonuses, [old, new] as Array[Bonus], "after 179 ticks, attempt %d" % attempt)
		if attempt % 2 == 0:
			wait(1)
			check_eq(simulation.bonuses, [new] as Array[Bonus], "the old one is gone after 180 ticks, attempt %d" % attempt)
			wait(600)
			check_eq(simulation.bonuses, [new] as Array[Bonus], "the new one stays, attempt %d" % attempt)
		else:
			simulation.players[0].tank.position = PLACE
			wait(1)
			check_eq(simulation.players[0].tank.stars, 1, "taken in tick 180, attempt %d" % attempt)


## Two flashing enemies are on the field already: no bonus of theirs has a limit until the next one arrives.
func test_two_bonuses_stay_until_the_next_flashing_arrival() -> void:
	balance.enemy_interval = 1
	balance.flashing_enemies = [1]
	start(Vector2i(0, 20) * HALF, Direction.UP)
	_put_bonus(Bonus.Type.STAR, PLACE)
	aim_at(_add_flashing(CARRIER_PLACE, Tank.EnemyType.ARMORED))
	wait(1)
	var both: Array[Bonus] = simulation.bonuses.duplicate()
	check_eq(both.size(), 2, "the old one and a new one")
	wait(1000)
	check_eq(simulation.bonuses, both, "no limit for either")
	balance.enemy_limit = 2
	wait(1)
	check(_enemies()[1].is_flashing, "the next one arrives")
	check_eq(both.map(func(bonus: Bonus) -> int: return bonus.time_left), [balance.old_bonus_time, balance.old_bonus_time], "it counts for both")
	wait(balance.old_bonus_time - 1)
	check_eq(simulation.bonuses, both, "the last tick")
	wait(1)
	check(simulation.bonuses.is_empty(), "both are gone")


## Nor does one that comes in the last tick bring the bonus back.
func test_next_flashing_arrival_does_not_extend_the_time() -> void:
	balance.flashing_enemies = [1, 2]
	for ticks: int in [5, balance.old_bonus_time]:
		var old: Bonus = _start_countdown()
		wait(ticks - 1)
		simulation.tanks.erase(_enemies()[0])
		wait(1)
		check(_enemies()[0].is_flashing, "the next one arrives after %d ticks" % ticks)
		if ticks < balance.old_bonus_time:
			check_eq(old.time_left, balance.old_bonus_time - ticks, "the time goes on")
			wait(balance.old_bonus_time - ticks - 1)
			check(simulation.bonuses.has(old), "the last tick")
			wait(1)
		check(simulation.bonuses.is_empty(), "gone, arrival after %d ticks" % ticks)


func test_bonus_created_in_the_tick_of_the_arrival_has_no_limit() -> void:
	balance.enemy_limit = 1
	balance.enemy_interval = 1
	balance.flashing_enemies = [1, 2]
	start(Vector2i(0, 20) * HALF, Direction.UP)
	wait(1)
	_put_bonus(Bonus.Type.STAR, PLACE)
	var old: Bonus = simulation.bonuses[0]
	# The next enemy comes in the tick in which this one is destroyed.
	aim_at(_enemies()[0])
	wait(1)
	check(_enemies()[0].is_flashing, "a flashing one arrives")
	check_eq(simulation.bonuses.size(), 2, "in the tick of a new bonus")
	var new: Bonus = simulation.bonuses[1]
	check_eq([old.time_left, new.time_left], [balance.old_bonus_time, 0], "only the old one has a limit")
	wait(balance.old_bonus_time * 3)
	check_eq(simulation.bonuses, [new] as Array[Bonus], "the new one stays")


## Ten minutes, with other enemies that arrive.
func test_bonus_has_no_time_limit_without_a_flashing_arrival() -> void:
	balance.enemy_limit = 3
	balance.flashing_enemies = []
	start(Vector2i(0, 24) * HALF, Direction.UP)
	_put_bonus(Bonus.Type.STAR, PLACE)
	var origin: Bonus = simulation.bonuses[0]
	wait(36000)
	check_eq(_enemies().size(), 3, "enemies have arrived")
	check(simulation.bonuses.size() == 1 and simulation.bonuses[0] == origin and origin.time_left == 0, "the bonus is still there")


## Two copies of a battle would notice it at once, not only when the bonus is gone.
func test_time_of_the_bonus_is_in_the_state() -> void:
	var states: Array[PackedInt64Array] = []
	for time: int in [20, 20, 21]:
		balance.old_bonus_time = time
		_start_countdown()
		states.append(simulation.state_numbers())
	check_eq(states[0], states[1], "the same battle")
	check(states[0] != states[2], "another time")


func test_two_flashing_hits_in_one_tick_bring_one_bonus() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	aim_at(_add_flashing(PLACE))
	aim_at(_add_flashing(Vector2i(20, 10) * HALF))
	wait(1)
	check_eq([events_of(GameEvent.Type.BONUS_SPAWNED).size(), simulation.bonuses.size()], [1, 1], "one for both hits")


## In a small room there is hardly any place, so chance alone would put them on top of each other.
func test_new_bonus_never_overlaps_another() -> void:
	put("S", 0, 17, 9, 1)
	put("S", 8, 17, 1, 9)
	stage.player_spawns = [Vector2i(0, 24), Vector2i(16, 24)]
	var full: int = 0
	for attempt: int in 200:
		_start_seeded(attempt, 1)
		# Out of the way: it would take what touches it.
		simulation.players[0].tank.position = Vector2i(24, 0) * HALF
		for hit: int in 20:
			var before: Array[Bonus] = simulation.bonuses.duplicate()
			aim_at(_add_flashing(Vector2i(12, 4) * HALF))
			wait(1)
			check_eq(simulation.bonuses.slice(0, before.size()), before, "all others stay, attempt %d" % attempt)
			if simulation.bonuses.size() > before.size():
				var new: Bonus = simulation.bonuses[-1]
				check(not before.any(func(other: Bonus) -> bool: return other.rect().intersects(new.rect())), "no overlap, attempt %d" % attempt)
				continue
			full += 1
			check(events_of(GameEvent.Type.BONUS_SPAWNED).is_empty(), "no place is left, attempt %d" % attempt)
			break
	check_eq(full, 200, "every room was full at some time")


func test_tank_takes_all_bonuses_it_touches() -> void:
	var tank: Tank = start(PLACE, Direction.UP, 0, 2)
	simulation.bonuses = [
		Bonus.new(7, Bonus.Type.HELMET, PLACE + Vector2i(HALF, 0)),
		Bonus.new(8, Bonus.Type.TANK, PLACE + Vector2i(TILE * 3, 0)),
		Bonus.new(9, Bonus.Type.STAR, PLACE - Vector2i(TILE - 1, 0)),
	]
	wait(1)
	check_eq(simulation.bonuses.map(func(bonus: Bonus) -> int: return bonus.id), [8], "only the far one stays")
	var taken: Array[GameEvent] = events_of(GameEvent.Type.BONUS_TAKEN)
	check_eq(taken.map(func(event: GameEvent) -> int: return event.bonus.id), [7, 9], "an event for each, in their order")
	for event: GameEvent in taken:
		check_eq([event.points, event.tank_id, event.position], [500, tank.id, event.bonus.center()], "points, tank and place")
	check_eq([simulation.players[0].score, tank.stars, tank.protection_left], [1000, 1, balance.helmet_time], "points and effects of both")
	check_eq(simulation.players[1].score, 0, "nothing for the other player")


func test_two_players_at_two_bonuses() -> void:
	# Both touch the second bonus, each of them one more.
	start(PLACE, Direction.UP, 0, 2)
	simulation.players[1].tank.position = PLACE + Vector2i(TILE, 0)
	simulation.bonuses = [
		Bonus.new(0, Bonus.Type.STAR, PLACE + Vector2i(TILE + HALF, 0)),
		Bonus.new(1, Bonus.Type.STAR, PLACE + Vector2i(HALF, 1 - TILE)),
		Bonus.new(2, Bonus.Type.STAR, PLACE - Vector2i(HALF, 0)),
	]
	wait(1)
	check(simulation.bonuses.is_empty(), "all are taken")
	check_eq([simulation.players[0].tank.stars, simulation.players[1].tank.stars], [2, 1], "the first one comes before the second")
	check_eq([simulation.players[0].score, simulation.players[1].score], [1000, 500], "points")


func test_place_is_free_and_reachable() -> void:
	# A room behind steel, a room behind water, one behind brick, and brick itself.
	put("S", 0, 0, 6, 6)
	put(".", 2, 2, 2, 2)
	put("W", 20, 0, 6, 6)
	put(".", 22, 2, 2, 2)
	put("B", 10, 0, 6, 6)
	put(".", 12, 2, 2, 2)
	# A corridor half a tile wide is too narrow for a tank.
	put("S", 0, 10, 26, 1)
	put(".", 7, 10)
	start(Vector2i(8, 24) * HALF, Direction.UP)
	var below: Array[Vector2i] = Bonus.find_places(simulation.field, [Vector2i(8, 24) * HALF])
	check(below.all(func(place: Vector2i) -> bool: return place.y >= 11 * HALF), "the gap is too narrow")
	stage.rows[10][8] = "."
	start(Vector2i(8, 24) * HALF, Direction.UP)
	var places: Array[Vector2i] = Bonus.find_places(simulation.field, [Vector2i(8, 24) * HALF])
	check(places.size() > below.size(), "now there is a way up")
	check(places.has(Vector2i(12, 2) * HALF), "behind brick")
	check(not places.has(Vector2i(2, 2) * HALF), "not behind steel")
	check(not places.has(Vector2i(22, 2) * HALF), "not behind water")
	for place: Vector2i in places:
		check(simulation.field.is_free(place), "a tank fits at %s" % place)
	check_eq(
		Bonus.find_places(simulation.field, [Vector2i(16, 24) * HALF, Vector2i(8, 24) * HALF]), places,
		"the starting points do not change the order"
	)


func test_player_without_lives_reaches_nothing() -> void:
	# A steel wall separates the players.
	put("S", 12, 0, 2, 24)
	for index: int in 2:
		for attempt: int in 20:
			_start_seeded(attempt, 2)
			simulation.players[index].lives = 0
			aim_at(_add_flashing(PLACE))
			wait(1)
			check_eq(simulation.bonuses[0].position.x < 12 * HALF, index == 1, "on the side of the living player")


func test_places_and_types_on_many_seeds() -> void:
	stage = load(REAL_STAGE)
	var counts: Dictionary[int, int] = {}
	var places: Dictionary[Vector2i, bool] = {}
	start(stage.player_spawns[0] * HALF, Direction.UP)
	var allowed: Array[Vector2i] = Bonus.find_places(simulation.field, [stage.player_spawns[0] * HALF])
	for attempt: int in 600:
		simulation = Simulation.new(stage, balance, make_generator(attempt)) if attempt % 50 == 0 else simulation
		aim_at(_add_flashing(stage.enemy_spawns[0] * HALF))
		simulation.players[0].tank.position = Vector2i(24, 0) * HALF
		simulation.bonuses.clear()
		wait(1)
		if simulation.bonuses.is_empty():
			# It appeared right at the player.
			continue
		var bonus: Bonus = simulation.bonuses[0]
		check(allowed.has(bonus.position), "allowed place %s, attempt %d" % [bonus.position, attempt])
		counts[bonus.type] = counts.get(bonus.type, 0) + 1
		places[bonus.position] = true
	check_eq(counts.size(), 6, "all types appear")
	for type: int in counts:
		check(counts[type] > 65 and counts[type] < 135, "type %d appears %d times of 600" % [type, counts[type]])
	check(places.size() > allowed.size() / 2, "all over the field: %d places of %d" % [places.size(), allowed.size()])


func test_shares_of_types_as_shipped() -> void:
	balance.bonus_weights = (load(REAL_BALANCE) as Balance).bonus_weights
	var counts: Array[int] = _count_types(0, 6000)
	# 1250 stars, 950 of the others: a difference of 300. The usual error is about 30.
	for type: int in counts.size():
		var expected: int = 1250 if type == Bonus.Type.STAR else 950
		check(absi(counts[type] - expected) < 100, "type %d appears %d times of 6000, expected %d" % [type, counts[type], expected])


func test_shares_of_types_follow_balance() -> void:
	balance.bonus_weights = [0, 3, 0, 0, 1, 0]
	var counts: Array[int] = _count_types(1, 2000)
	check_eq(counts.map(func(count: int) -> bool: return count > 0), [false, true, false, false, true, false], "only those with a weight")
	check(absi(counts[Bonus.Type.GRENADE] - 1500) < 80, "%d grenades of 2000" % counts[Bonus.Type.GRENADE])
	balance.bonus_weights = [0, 0, 0, 0, 0, 7]
	check_eq(_count_types(2, 50), [0, 0, 0, 0, 0, 50] as Array[int], "the last one alone")


func test_touch_is_enough_and_side_by_side_is_not() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	_put_bonus(Bonus.Type.STAR, PLACE + Vector2i(TILE, 0))
	wait(3)
	check(not simulation.bonuses.is_empty(), "side by side is not a touch")
	tank.position.x += 1
	wait(1)
	check(simulation.bonuses.is_empty(), "one unit is enough")
	var taken: Array[GameEvent] = events_of(GameEvent.Type.BONUS_TAKEN)
	check_eq(taken.size(), 1, "event")
	check_eq([taken[0].points, taken[0].tank_id], [500, tank.id], "points and tank in the event")
	check_eq(taken[0].position, PLACE + Vector2i(TILE + HALF, HALF), "place of the bonus in the event")
	check_eq(simulation.players[0].score, 500, "points")


func test_first_player_in_order_wins_a_tie() -> void:
	for swapped: bool in [false, true]:
		start(PLACE + Vector2i(TILE if swapped else -TILE, 0), Direction.UP, 0, 2)
		simulation.players[1].tank.position = PLACE + Vector2i(-TILE if swapped else TILE, 0)
		_put_bonus(Bonus.Type.STAR, PLACE)
		simulation.tick({
			0: TankCommand.new(Direction.LEFT if swapped else Direction.RIGHT),
			1: TankCommand.new(Direction.RIGHT if swapped else Direction.LEFT),
		})
		check_eq([simulation.players[0].score, simulation.players[1].score], [500, 0], "points, swapped %s" % swapped)
		check_eq([simulation.players[0].tank.stars, simulation.players[1].tank.stars], [1, 0], "star, swapped %s" % swapped)


func test_second_player_takes_bonus_for_itself() -> void:
	start(PLACE, Direction.UP, 0, 2)
	var second: Player = simulation.players[1]
	for type: int in [Bonus.Type.STAR, Bonus.Type.TANK, Bonus.Type.HELMET]:
		_put_bonus(type as Bonus.Type, second.tank.position)
		wait(1)
	check_eq([second.score, second.tank.stars, second.lives], [1500, 1, 4], "points, star and life of the second")
	check_eq(second.tank.protection_left, balance.helmet_time, "helmet of the second")
	var first: Player = simulation.players[0]
	check_eq([first.score, first.tank.stars, first.lives, first.tank.protection_left], [0, 0, 3, 0], "nothing for the first")


func test_star() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	for count: int in range(1, 6):
		_take(Bonus.Type.STAR)
		check_eq(tank.stars, mini(count, 3), "stars after %d" % count)
		check_eq(simulation.players[0].score, 500 * count, "points for every star")


func test_star_and_helmet_on_tank_destroyed_in_same_tick() -> void:
	for type: Bonus.Type in [Bonus.Type.STAR, Bonus.Type.HELMET, Bonus.Type.TANK]:
		var tank: Tank = start(PLACE, Direction.UP)
		_put_bonus(type, PLACE)
		aim_at(tank)
		wait(1)
		check(not simulation.tanks.has(tank), "the hit comes first")
		check(not simulation.bonuses.is_empty(), "a destroyed tank takes nothing")
		check_eq([simulation.players[0].score, simulation.players[0].lives], [0, 2], "no points, no life")


## The hit comes first, so it takes the old star and not the tank.
func test_star_and_hit_in_same_tick() -> void:
	for stars: int in [1, 2, 3]:
		var tank: Tank = start(PLACE, Direction.UP, stars)
		_put_bonus(Bonus.Type.STAR, PLACE)
		aim_at(tank)
		wait(1)
		check(simulation.tanks.has(tank) and simulation.bonuses.is_empty(), "survives and takes the bonus")
		check_eq(tank.stars, stars, "one lost, one gained, %d stars" % stars)


func test_death_right_after_pickup() -> void:
	start(PLACE, Direction.UP)
	_take(Bonus.Type.TANK)
	aim_at(simulation.players[0].tank)
	wait(1)
	check(simulation.players[0].tank == null, "destroyed in the next tick")
	check_eq(simulation.players[0].lives, 3, "the new life stays")
	wait(balance.respawn_delay)
	check_eq(simulation.players[0].score, 500, "the points stay")
	simulation.players[0].tank.position = PLACE
	simulation.players[0].tank.protection_left = 0
	_take(Bonus.Type.CLOCK)
	aim_at(simulation.players[0].tank)
	wait(1)
	check_eq(simulation.freeze_left, balance.clock_time - 1, "the clock outlives the tank")


func test_grenade() -> void:
	start(PLACE, Direction.UP)
	add_enemy(Vector2i(0, 0), Direction.UP)
	add_enemy(Vector2i(20, 0) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	_add_flashing(Vector2i(20, 10) * HALF)
	_take(Bonus.Type.GRENADE)
	check(_enemies().is_empty(), "all enemies are destroyed")
	var destroyed: Array[GameEvent] = events_of(GameEvent.Type.TANK_DESTROYED)
	check_eq(destroyed.size(), 3, "an event for each")
	for event: GameEvent in destroyed:
		check_eq(event.points, 0, "no points")
	check_eq(simulation.players[0].score, 500, "only the bonus counts")
	check(simulation.bonuses.is_empty() and events_of(GameEvent.Type.BONUS_SPAWNED).is_empty(), "no bonus from the flashing one")
	check(simulation.players[0].tank != null, "the player is unharmed")


func test_grenade_spares_other_player_and_new_arrivals() -> void:
	balance.enemy_limit = 1
	balance.enemy_interval = 1
	start(PLACE, Direction.UP, 0, 2)
	wait(1)
	var old: Tank = _enemies()[0]
	_take(Bonus.Type.GRENADE)
	check(simulation.players[1].tank != null, "the second player is unharmed")
	check(not simulation.tanks.has(old), "the old enemy is destroyed")
	check_eq(_enemies().size(), 1, "a new one arrives in the same tick and is not harmed")
	check_eq(simulation.enemies_left(), 19, "one less to destroy")


func test_grenade_on_last_enemies_and_defeat_in_same_tick() -> void:
	for base_falls: bool in [false, true]:
		balance.enemy_limit = 4
		balance.enemy_interval = 1
		start(Vector2i(0, 20) * HALF, Direction.UP)
		while simulation.enemies_left() > 2:
			wait(1)
			if simulation.enemies_left() > 2:
				simulation.tanks.erase(_enemies()[0])
		wait(3)
		check_eq(_enemies().size(), 2, "the last two are on the field")
		if base_falls:
			add_bullet(Tank.Team.ENEMY, Vector2i(12, 25) * HALF, Direction.RIGHT)
		_take(Bonus.Type.GRENADE)
		check_eq(simulation.enemies_left(), 0, "nobody left")
		check_eq(simulation.state, Simulation.State.GAME_OVER if base_falls else Simulation.State.WON, "base falls: %s" % base_falls)
		check_eq(simulation.players[0].score, 500, "the points count in both cases")


func test_last_life_lost_when_other_player_takes_grenade() -> void:
	start(PLACE, Direction.UP, 0, 2)
	simulation.players[1].lives = 1
	aim_at(simulation.players[1].tank)
	add_enemy(Vector2i.ZERO, Direction.UP)
	_take(Bonus.Type.GRENADE)
	check_eq(simulation.players[1].lives, 0, "the second player is out")
	check(_enemies().is_empty(), "the grenade works")
	check_eq(simulation.state, Simulation.State.PLAYING, "the first keeps fighting")


func test_clock_stops_enemies_for_set_time() -> void:
	start(PLACE, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(0, 0), Direction.RIGHT)
	var command: Dictionary[int, TankCommand] = {enemy.id: TankCommand.new(Direction.RIGHT, true)}
	_put_bonus(Bonus.Type.CLOCK, PLACE)
	simulation.tick(command)
	var place: Vector2i = enemy.position
	check_eq(place, Vector2i(SPEED, 0), "still moves in the tick of the pickup")
	check_eq(simulation.bullets.size(), 1, "and shoots")
	var bullet: Bullet = simulation.bullets[0]
	var tip: Vector2i = bullet.position
	simulation.tick(command)
	check_eq(bullet.position, tip + Vector2i(SLOW, 0), "a bullet in flight keeps going")
	simulation.bullets.clear()
	command[enemy.id].direction = Direction.DOWN
	for tick: int in balance.clock_time - 1:
		check(simulation.is_frozen(enemy), "frozen in tick %d" % tick)
		simulation.tick(command)
		check_eq([enemy.position, enemy.direction], [place, Direction.RIGHT], "neither moves nor turns")
		check(simulation.bullets.is_empty(), "does not shoot")
	check(not simulation.is_frozen(enemy), "the time is up")
	simulation.tick(command)
	check_eq(enemy.direction, Direction.DOWN, "obeys again")
	check_eq(simulation.bullets.size(), 1, "shoots again")


func test_clock_stops_slide_but_not_players() -> void:
	put("I", 0, 0, 26, 4)
	var tank: Tank = start(PLACE, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(0, 0), Direction.RIGHT)
	simulation.tick({enemy.id: TankCommand.new(Direction.RIGHT)})
	_take(Bonus.Type.CLOCK)
	check(enemy.slide_left > 0, "the enemy was sliding")
	var place: Vector2i = enemy.position
	drive(Direction.UP, 3)
	check_eq(enemy.position, place, "a frozen enemy does not slide")
	check_eq(tank.position, PLACE + Vector2i(0, -3 * SPEED), "the player drives")
	aim_at(enemy)
	wait(1)
	check(not simulation.tanks.has(enemy), "a frozen enemy can be destroyed")


func test_clock_and_arrivals() -> void:
	balance.enemy_limit = 4
	balance.enemy_interval = 10
	start(PLACE, Direction.UP)
	_put_bonus(Bonus.Type.CLOCK, PLACE)
	wait(1)
	check_eq(_enemies().size(), 1, "arrives in the tick of the pickup")
	for tick: int in 25:
		var commands: Dictionary[int, TankCommand] = {}
		for enemy: Tank in _enemies():
			commands[enemy.id] = TankCommand.new(Direction.DOWN, true)
		simulation.tick(commands)
	check_eq(_enemies().size(), 3, "enemies keep arriving")
	for enemy: Tank in _enemies():
		check(simulation.is_frozen(enemy) and enemy.position.y == 0, "and stand still")
	check(simulation.bullets.is_empty(), "nobody shoots")


func test_frozen_enemies_do_not_use_up_chance() -> void:
	var behavior: EnemyBehavior = (load("res://game/data/balance.tres") as Balance).enemy_behavior
	var paths: Array[Array] = []
	for freeze: bool in [false, true]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(Vector2i(12, 0) * HALF, Direction.DOWN)
		var commands: BattleCommands = BattleCommands.new(simulation, [] as Array[CommandSource], behavior, make_generator(5))
		var path: Array[Vector2i] = []
		for tick: int in 600:
			if freeze and tick == 100:
				simulation.freeze_left = 77
			var frozen: bool = simulation.is_frozen(enemy)
			simulation.tick(commands.next_commands())
			if not frozen:
				path.append(enemy.position)
		paths.append(path.slice(0, 500))
	check_eq(paths[0], paths[1], "after the clock the enemy goes on as if nothing happened")


func test_bonus_generator_does_not_change_enemies() -> void:
	var shipped: Balance = load("res://game/data/balance.tres")
	var states: Array[Array] = []
	var bonuses: Array[Array] = []
	for bonus_seed: int in [1, 2]:
		simulation = Simulation.new(load(REAL_STAGE) as Stage, shipped, make_generator(bonus_seed))
		var commands: BattleCommands = BattleCommands.new(
			simulation, [] as Array[CommandSource], shipped.enemy_behavior, make_generator(5)
		)
		simulation.players[0].lives = 1000
		for tick: int in 1000:
			simulation.tick(commands.next_commands())
			if tick == 700:
				aim_at(_enemies().filter(func(tank: Tank) -> bool: return tank.is_flashing)[0])
		bonuses.append([simulation.bonuses[0].type, simulation.bonuses[0].position])
		states.append(_enemies().map(func(tank: Tank) -> Array: return [tank.id, tank.position, tank.direction]))
	check(bonuses[0] != bonuses[1], "different bonuses")
	check_eq(states[0], states[1], "the same enemies")


func test_repeated_pickup_restarts_time() -> void:
	_put_wall()
	start(PLACE, Direction.UP)
	for round_number: int in 2:
		_take(Bonus.Type.CLOCK)
		_take(Bonus.Type.SHOVEL)
		_take(Bonus.Type.HELMET)
		check_eq(simulation.freeze_left, balance.clock_time - 2, "clock")
		check_eq(simulation.steel_wall_left, balance.shovel_time - 1, "shovel")
		check_eq(simulation.players[0].tank.protection_left, balance.helmet_time, "helmet")
		wait(10)


func test_shovel_restores_broken_wall() -> void:
	_put_wall()
	start(PLACE, Direction.UP)
	var origin: PackedStringArray = _wall_cells()
	check_eq(origin, _wall_of("B"), "brick at first")
	# A missing half tile, a chipped one, a whole one.
	simulation.field.fill(Vector2i(11, 23), Field.Terrain.EMPTY)
	simulation.field.remove_brick(47 * Field.GRID + 28)
	_take(Bonus.Type.SHOVEL)
	check_eq(_wall_cells(), _wall_of("S"), "intact steel, the base untouched")
	wait(balance.shovel_time - 1)
	check_eq(_wall_cells(), _wall_of("S"), "steel until the last tick")
	wait(1)
	check_eq(_wall_cells(), _wall_of("B"), "then intact brick")
	check_eq(simulation.steel_wall_left, 0, "the time is up")


func test_shovel_end_restores_steel_shot_away() -> void:
	_put_wall()
	start(PLACE, Direction.UP)
	_take(Bonus.Type.SHOVEL)
	simulation.field.fill(Vector2i(12, 23), Field.Terrain.EMPTY)
	wait(balance.shovel_time)
	check_eq(_wall_cells(), _wall_of("B"), "intact brick everywhere")


func test_wall_is_rebuilt_under_bonus() -> void:
	stage = load(REAL_STAGE)
	var spawn: Vector2i = stage.player_spawns[0] * HALF
	var ring: Rect2i = Rect2i(11 * HALF, 23 * HALF, 4 * HALF, 3 * HALF)
	var tested: int = 0
	start(spawn, Direction.UP)
	# Every place a bonus can have when the whole steel wall is shot away.
	for place: Vector2i in simulation.wall:
		simulation.field.fill(place, Field.Terrain.EMPTY)
	for place: Vector2i in Bonus.find_places(simulation.field, [spawn]):
		if not Rect2i(place, Vector2i.ONE * TILE).intersects(ring):
			continue
		tested += 1
		var tank: Tank = start(Vector2i.ZERO, Direction.UP)
		for half_tile: Vector2i in simulation.wall:
			simulation.field.fill(half_tile, Field.Terrain.EMPTY)
		_put_bonus(Bonus.Type.STAR, place)
		simulation.steel_wall_left = 1
		wait(1)
		check_eq(_wall_cells(), _wall_of("B"), "the wall is complete, bonus at %s" % place)
		check(not simulation.bonuses.is_empty() and simulation.bonuses[0].position == place, "the bonus stays at %s" % place)
		# From outside, without a shot at the wall.
		var touching: Array[Vector2i] = Bonus.find_places(simulation.field, [spawn]).filter(
			func(other: Vector2i) -> bool: return Rect2i(other, Vector2i.ONE * TILE).intersects(simulation.bonuses[0].rect())
		)
		check(not touching.is_empty(), "it can be reached at %s" % place)
		if not touching.is_empty():
			tank.position = touching[0]
			wait(1)
			check_eq(tank.stars, 1, "and taken at %s" % place)
	check_eq(tested, 9, "five places above the base and two on each side")


func test_shovel_leaves_other_terrain_alone() -> void:
	_put_wall()
	put("W", 11, 23)
	put(".", 12, 23)
	start(PLACE, Direction.UP)
	var before: PackedByteArray = simulation.field.cells.duplicate()
	_take(Bonus.Type.SHOVEL)
	check_eq(cells(22, 46, 8, 1), PackedStringArray(["WW..SSSS"]), "only brick of the map is the wall")
	wait(balance.shovel_time)
	check_eq(simulation.field.cells, before, "the field is as before")


func test_shovel_and_tank_on_the_wall() -> void:
	_put_wall()
	start(PLACE, Direction.UP)
	var field: Field = simulation.field
	field.fill(Vector2i(11, 23), Field.Terrain.EMPTY)
	field.fill(Vector2i(12, 23), Field.Terrain.EMPTY)
	# Overlaps the half tile (12, 23) by one unit and does not reach (13, 23).
	var enemy: Tank = add_enemy(Vector2i(11 * HALF - 127, 22 * HALF), Direction.RIGHT)
	_take(Bonus.Type.SHOVEL)
	check_eq(cells(22, 46, 8, 1), PackedStringArray(["....SSSS"]), "no steel on the tank")
	check(field.is_free(enemy.position), "the tank is not stuck")
	enemy.position = Vector2i(0, 0)
	wait(balance.shovel_time - 1)
	check_eq(cells(22, 46, 8, 1), PackedStringArray(["....SSSS"]), "a skipped place stays empty")
	enemy.position = Vector2i(10, 22) * HALF
	wait(1)
	check_eq(cells(22, 46, 8, 1), PackedStringArray(["..BBBBBB"]), "brick everywhere but under the tank")
	check(field.is_free(enemy.position), "still not stuck")


func test_shovel_and_bullet_in_same_tick() -> void:
	# The bullet hits before the pickup: brick loses a strip and is restored, the bullet is gone.
	_put_wall()
	start(PLACE, Direction.UP)
	_put_bonus(Bonus.Type.SHOVEL, PLACE)
	add_bullet(Tank.Team.ENEMY, Vector2i(13 * HALF, 23 * HALF), Direction.DOWN)
	wait(1)
	check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.BRICK], "it still hits brick")
	check_eq(_wall_cells(), _wall_of("S"), "the wall is intact steel")
	# In the last tick of steel the wall still holds.
	wait(balance.shovel_time - 1)
	add_bullet(Tank.Team.ENEMY, Vector2i(13 * HALF, 23 * HALF), Direction.DOWN)
	wait(1)
	check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.STEEL], "steel in its last tick")
	check_eq(_wall_cells(), _wall_of("B"), "and intact brick after it")


func test_steel_wall_catches_bullet_inside() -> void:
	_put_wall()
	start(PLACE, Direction.UP)
	simulation.field.fill(Vector2i(12, 23), Field.Terrain.EMPTY)
	simulation.field.fill(Vector2i(13, 23), Field.Terrain.EMPTY)
	add_bullet(Tank.Team.ENEMY, Vector2i(13 * HALF, 23 * HALF), Direction.DOWN)
	simulation.bullets[0].speed = 32
	_take(Bonus.Type.SHOVEL)
	check_eq(simulation.bullets.size(), 1, "the bullet is where steel has appeared")
	wait(1)
	check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.STEEL], "it stops at once")
	check(simulation.field.base_alive, "the base is safe")


func test_tank_bonus_gives_life() -> void:
	start(PLACE, Direction.UP)
	_take(Bonus.Type.TANK)
	check_eq(simulation.players[0].lives, 4, "one more life")
	check_eq(events_of(GameEvent.Type.LIFE_GAINED).size(), 1, "event")


func test_helmet_protects_for_set_time() -> void:
	for last_tick: bool in [true, false]:
		var tank: Tank = start(PLACE, Direction.UP)
		_take(Bonus.Type.HELMET)
		wait(balance.helmet_time - (1 if last_tick else 0))
		aim_at(tank)
		wait(1)
		check_eq(simulation.tanks.has(tank), last_tick, "alive, last tick of the helmet: %s" % last_tick)


func test_helmet_together_with_respawn_protection() -> void:
	start(PLACE, Direction.UP)
	var tank: Tank = simulation.players[0].tank
	tank.protection_left = 8
	_take(Bonus.Type.HELMET)
	check_eq(tank.protection_left, balance.helmet_time, "times do not add up")
	tank.protection_left = 100
	_take(Bonus.Type.HELMET)
	check_eq(tank.protection_left, 99, "a longer protection is not cut short")


func test_pickup_in_the_tick_when_next_flashing_enemy_arrives() -> void:
	balance.enemy_limit = 4
	balance.flashing_enemies = [1]
	start(PLACE, Direction.UP)
	_put_bonus(Bonus.Type.TANK, PLACE)
	wait(1)
	check(_enemies()[0].is_flashing, "the flashing enemy is here")
	check_eq(simulation.players[0].lives, 4, "the bonus is taken as usual")


func test_new_battle_has_no_bonus_effects() -> void:
	stage = load(REAL_STAGE)
	simulation = Simulation.new(stage, balance, make_generator())
	var origin: Array = snapshot(simulation)
	for type: int in Bonus.Type.size():
		_take(type as Bonus.Type)
	aim_at(_add_flashing(Vector2i.ZERO))
	wait(1)
	simulation = Simulation.new(stage, balance, make_generator())
	check_eq(snapshot(simulation), origin, "as at the start")


func test_balance_file() -> void:
	var data: Balance = load(REAL_BALANCE)
	check_eq(data.flashing_enemies, PackedInt32Array([3, 8, 13, 18]), "flashing enemies")
	check_eq(data.bonus_weights.size(), Bonus.Type.size(), "a weight for every bonus")
	var total: int = 0
	for weight: int in data.bonus_weights:
		check(weight > 0, "every bonus can come")
		total += weight
	# 1.25 times one sixth, without rounding.
	check_eq(data.bonus_weights[Bonus.Type.STAR] * 24, total * 5, "a star comes a quarter more often than one in six")
	check_eq(data.old_bonus_time, 180, "3 seconds for an old bonus")
	check_eq([data.bonus_points, data.extra_life_score], [500, 20000], "points")
	check_eq(data.enemies.map(func(stats: EnemyStats) -> int: return stats.points), [100, 200, 300, 400], "points by type")
	check(data.clock_time > 0 and data.shovel_time > 0, "times are set")
	check(data.helmet_time > data.protection_time, "a helmet lasts longer than the protection of a new tank")
	check_eq(data.shot_pause, 10, "pause between shots")
	check(data.players_clock_time > 0 and data.players_clock_time < data.clock_time, "the clock of the enemies is shorter")
	check(data.open_wall_time > 0 and data.open_wall_time < data.shovel_time, "their shovel as well")
	check(data.enemy_helmet_time > 0 and data.enemy_helmet_time < data.helmet_time, "and their helmet")
	check_eq(data.enemies.map(func(stats: EnemyStats) -> int: return stats.stars), [0, 0, 1, 0], "rapid-fire begins at step 1")
	check_eq(data.enemies[Tank.EnemyType.RAPID_FIRE].bullet_speed, data.bullet_speed[1], "with the bullets of step 1")


func _add_flashing(position: Vector2i, type: Tank.EnemyType = Tank.EnemyType.BASIC) -> Tank:
	var enemy: Tank = add_enemy(position, Direction.UP, type)
	enemy.is_flashing = true
	return enemy


## How often each type comes in so many bonuses of one battle.
func _count_types(generator_seed: int, count: int) -> Array[int]:
	# A small room for the player: the place does not matter here, and looking for it takes time.
	put("S", 6, 21, 6, 1)
	put("S", 6, 21, 1, 5)
	put("S", 11, 21, 1, 5)
	_start_seeded(generator_seed, 1)
	var result: Array[int] = []
	result.resize(Bonus.Type.size())
	for number: int in count:
		simulation.bonuses.clear()
		simulation.call("_spawn_bonus")
		result[simulation.bonuses[0].type] += 1
	return result


## A star at PLACE, and its time has just begun: the first enemy has arrived flashing. Returns the bonus.
func _start_countdown(generator_seed: int = 1) -> Bonus:
	balance.enemy_limit = 1
	balance.enemy_interval = 1
	if not balance.flashing_enemies.has(1):
		balance.flashing_enemies = [1]
	_start_seeded(generator_seed, 1)
	simulation.players[0].tank.position = Vector2i(0, 20) * HALF
	_put_bonus(Bonus.Type.STAR, PLACE)
	var old: Bonus = simulation.bonuses[0]
	wait(1)
	check(_enemies()[0].is_flashing and simulation.bonuses.has(old), "a flashing enemy arrives, the bonus stays")
	return old


## The only one on the field.
func _put_bonus(type: Bonus.Type, position: Vector2i) -> void:
	simulation.bonuses = [Bonus.new(1000, type, position)]


## The first player takes a bonus in this tick.
func _take(type: Bonus.Type) -> void:
	_put_bonus(type, simulation.players[0].tank.position)
	wait(1)


func _start_seeded(generator_seed: int, player_count: int) -> void:
	simulation = Simulation.new(stage, balance, make_generator(generator_seed), player_count)


func _put_wall() -> void:
	put("B", 11, 23, 4, 3)
	put("E", 12, 24, 2, 2)


func _wall_cells() -> PackedStringArray:
	return cells(22, 46, 8, 6)


func _wall_of(symbol: String) -> PackedStringArray:
	var full: String = symbol.repeat(8)
	var side: String = symbol.repeat(2) + "EEEE" + symbol.repeat(2)
	return [full, full, side, side, side, side]


func _enemies() -> Array[Tank]:
	return simulation.tanks.filter(func(tank: Tank) -> bool: return tank.team == Tank.Team.ENEMY)
