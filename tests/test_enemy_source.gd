extends "res://tests/support/core_test.gd"
## Behavior of enemies: single situations and full battles on the shipped stage with the shipped balance.

const FixedSource: GDScript = preload("res://tests/support/fixed_source.gd")
const BotSource: GDScript = preload("res://tests/support/bot_source.gd")
## A stop longer than this is allowed only with a reason, see `_has_reason_to_stand`.
const LONGEST_STOP: int = 30
## Ten minutes. Battles with an idle player take one or two.
const LONGEST_BATTLE: int = 36000

var shipped: Balance = load("res://game/data/balance.tres")
var commands: BattleCommands
var _taken: Array[int] = []


func test_drives_straight_until_blocked() -> void:
	_no_random_turns()
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(6, 0) * HALF, Direction.DOWN)
	_open()
	for tick: int in 24 * HALF / SPEED:
		_step()
		check_eq(enemy.position, Vector2i(6 * HALF, SPEED * (tick + 1)), "straight down")
	_step(5)
	check(enemy.direction != Direction.DOWN, "turns at the field border")


func test_turns_only_at_half_tile_borders() -> void:
	balance.enemy_behavior = shipped.enemy_behavior.duplicate()
	balance.enemy_behavior.turn_chance = 100
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(12, 12) * HALF, Direction.UP)
	_open()
	var turns: int = 0
	for tick: int in 2000:
		var direction: int = enemy.direction
		var place: Vector2i = enemy.position
		_step()
		if enemy.direction != direction:
			turns += 1
			var offset: int = posmod(place.x if Direction.is_horizontal(direction) else place.y, HALF)
			check(mini(offset, HALF - offset) <= SPEED, "turn at %s, direction %d" % [place, direction])
	check(turns > 50, "it does turn: %d" % turns)


func test_prefers_way_to_base() -> void:
	_no_random_turns()
	balance.enemy_behavior.toward_base_weight = 9
	balance.enemy_behavior.other_weight = 1
	balance.enemy_behavior.back_weight = 1
	var toward: int = 0
	for attempt: int in 200:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		# Blocked by the right border, the base is lower on the left.
		var enemy: Tank = add_enemy(Vector2i(24, 10) * HALF, Direction.RIGHT)
		_open(attempt)
		_step()
		if enemy.direction == Direction.DOWN:
			toward += 1
		check(enemy.direction != Direction.RIGHT, "does not stay at the border")
	# Expected share: 9 / (9 + 1 + 1), that is 164 of 200.
	check(toward > 140 and toward < 185, "towards the base %d times out of 200" % toward)


func test_leaves_steel_pocket_through_any_exit() -> void:
	# A steel box 4 tiles wide with one exit at the bottom. An odd half tile is off the tile grid.
	# With this speed the enemy never stands exactly above the middle exit, so it has to count on snapping.
	balance.enemies[Tank.EnemyType.BASIC].speed = 11
	for exit: int in [8, 11, 14]:
		stage = make_stage()
		put("S", 7, 5, 10, 4)
		put(".", 8, 6, 8, 2)
		put(".", exit, 8, 2, 1)
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(Vector2i(10, 6) * HALF, Direction.UP)
		_open(exit)
		for tick: int in 5000:
			if enemy.position.y > 8 * HALF:
				break
			_step()
		check(enemy.position.y > 8 * HALF, "left through the exit in column %d" % exit)


func test_shoots_its_way_out_of_brick() -> void:
	put("B", 8, 8, 6, 6)
	put(".", 10, 10, 2, 2)
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
	_open()
	var outside: bool = false
	for tick: int in 5000:
		_step()
		outside = not enemy.rect().intersects(Rect2i(Vector2i(8, 8) * HALF, Vector2i(6, 6) * HALF))
		if outside:
			break
	check(outside, "the enemy is free")


func test_finds_the_only_brick_side() -> void:
	_no_random_turns()
	for direction: int in 4:
		stage = make_stage()
		put("S", 8, 8, 6, 6)
		put(".", 10, 10, 2, 2)
		var side: Vector2i = Vector2i(10, 10) + Direction.VECTORS[direction] * 2
		put("B", side.x, side.y, 2, 2)
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, (direction + 1) % 4)
		_open()
		for tick: int in 5000:
			if Rect2i(side * HALF, Vector2i.ONE * TILE).has_point(enemy.center()):
				break
			_step()
		check(Rect2i(side * HALF, Vector2i.ONE * TILE).has_point(enemy.center()), "shot its way through, direction %d" % direction)


func test_keeps_shooting_at_brick_for_set_time() -> void:
	_no_random_turns()
	balance.enemy_behavior.min_hold_time = 60
	balance.enemy_behavior.max_hold_time = 60
	# No shot gets through, so the brick stays.
	balance.enemy_behavior.min_shot_interval = 100000
	balance.enemy_behavior.max_shot_interval = 100000
	put("B", 10, 12, 2, 2)
	for attempt: int in 20:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.DOWN)
		_open(attempt)
		_step(60)
		check_eq(enemy.direction, Direction.DOWN, "holds, attempt %d" % attempt)
		_step(500)
		check(enemy.position != Vector2i(10, 10) * HALF, "gives up in the end, attempt %d" % attempt)


func test_stays_and_shoots_at_player_in_front() -> void:
	_no_random_turns()
	balance.enemy_behavior.min_hold_time = 60
	balance.enemy_behavior.max_hold_time = 60
	balance.enemy_behavior.min_shot_interval = 20
	balance.enemy_behavior.max_shot_interval = 20
	for attempt: int in 20:
		var player: Tank = start(Vector2i(10, 12) * HALF, Direction.LEFT)
		player.protection_left = 1000
		var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.DOWN)
		_open(attempt)
		var hits: int = 0
		for tick: int in 60:
			_step()
			hits += surfaces(events_of(GameEvent.Type.BULLET_HIT)).count(GameEvent.Surface.TANK)
			if enemy.direction != Direction.DOWN:
				check(false, "turned away in tick %d, attempt %d" % [tick, attempt])
				break
		check_eq(enemy.position, Vector2i(10, 10) * HALF, "stays, attempt %d" % attempt)
		check_eq(hits, 3, "shots at the player, attempt %d" % attempt)


func test_turns_at_once_from_enemy_in_front() -> void:
	_no_random_turns()
	for attempt: int in 20:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.DOWN)
		add_enemy(Vector2i(10, 12) * HALF, Direction.LEFT)
		_open(attempt)
		_step()
		check(enemy.direction != Direction.DOWN, "turns in the first tick, attempt %d" % attempt)


func test_what_counts_as_breakable() -> void:
	# The layer above the tank, two half tiles.
	for row: Array in [["BB", true], ["B.", true], [".B", true], ["BS", false], ["BW", false], ["SS", false], ["..", false], ["FI", false]]:
		var symbols: String = row[0]
		stage = make_stage()
		put(symbols[0], 10, 9)
		put(symbols[1], 11, 9)
		start(Vector2i(10, 10) * HALF, Direction.UP)
		check_eq(simulation.field.is_breakable_ahead(Vector2i(10, 10) * HALF, Direction.UP), row[1], symbols)
	check(simulation.field.is_breakable_ahead(Vector2i(10, 24) * HALF, Direction.RIGHT), "base")
	check(not simulation.field.is_breakable_ahead(Vector2i(10, 0) * HALF, Direction.UP), "field border")


func test_waits_when_locked_in_by_steel() -> void:
	put("S", 9, 9, 4, 4)
	put(".", 10, 10, 2, 2)
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.LEFT)
	_open()
	_step(300)
	check_eq(enemy.position, Vector2i(10, 10) * HALF, "stays in place")
	check_eq(enemy.direction, Direction.LEFT, "and does not twitch")


func test_shoots_at_random_intervals() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	add_enemy(Vector2i(6, 0) * HALF, Direction.DOWN)
	_open()
	var last: int = 0
	var intervals: Dictionary[int, bool] = {}
	for tick: int in range(1, 5001):
		var given: Dictionary[int, TankCommand] = commands.next_commands()
		if given[1].fire:
			intervals[tick - last] = true
			last = tick
		simulation.tick(given)
	var values: Array[int] = intervals.keys()
	check(values.size() > 20, "different intervals: %d" % values.size())
	check(values.min() >= shipped.enemy_behavior.min_shot_interval, "shortest %d" % values.min())
	check(values.max() <= shipped.enemy_behavior.max_shot_interval, "longest %d" % values.max())


func test_players_are_asked_every_tick_and_keep_their_source() -> void:
	start(Vector2i(4, 10) * HALF, Direction.UP, 0, 2)
	var sources: Array[CommandSource] = []
	for direction: int in [Direction.LEFT, Direction.RIGHT]:
		var source: FixedSource = FixedSource.new()
		source.command = TankCommand.new(direction)
		sources.append(source)
	commands = BattleCommands.new(simulation, sources, shipped.enemy_behavior, RandomNumberGenerator.new())
	aim_at(simulation.players[0].tank)
	_step()
	check(simulation.players[0].tank == null, "the first player waits")
	var given: Dictionary[int, TankCommand] = commands.next_commands()
	check_eq(given.keys(), [1], "only the second has a tank")
	_step(balance.respawn_delay)
	given = commands.next_commands()
	check_eq(given[simulation.players[0].tank.id].direction, Direction.LEFT, "the new tank obeys the first source")
	check_eq(given[simulation.players[1].tank.id].direction, Direction.RIGHT, "the second source is the same")
	check_eq(sources[0].get("asked"), balance.respawn_delay + 3, "asked in every tick, with or without a tank")


func test_same_seed_gives_same_battle() -> void:
	var results: Array[Array] = []
	for battle_seed: int in [7, 7, 8]:
		_open_shipped(battle_seed)
		_step(2400)
		results.append(snapshot(simulation))
	check_eq(results[0], results[1], "same seed")
	check(results[0] != results[2], "another seed")


## Idle player: rules of movement hold, nobody gets stuck, there is always an end.
func test_full_battles() -> void:
	for battle_seed: int in 8:
		_open_shipped(battle_seed)
		_play_to_the_end("seed %d" % battle_seed)
		check_eq(simulation.state, Simulation.State.GAME_OVER, "an idle player loses, seed %d" % battle_seed)


## Bots take bonuses. The same rules hold, bonuses are where they should be, and a battle repeats from its seed.
func test_full_battles_with_bonuses() -> void:
	var taken: Dictionary[int, int] = {}
	var records: Dictionary[int, Array] = {}
	for run: Array in [[0, 1], [1, 1], [2, 2], [0, 1]]:
		var battle_seed: int = run[0]
		_open_shipped(battle_seed, run[1])
		var record: Array = _play_to_the_end("bots, seed %d" % battle_seed)
		if records.has(battle_seed):
			check(record == records[battle_seed], "the same battle again")
			continue
		records[battle_seed] = record
		for type: int in _taken:
			taken[type] = taken.get(type, 0) + 1
	check(taken.size() >= 3, "different bonuses were taken: %s" % taken)


## Returns the state of every 100th tick and of the last one. The types of the taken bonuses are in `_taken`.
func _play_to_the_end(title: String) -> Array:
	var record: Array = []
	var ticks: int = 0
	var stops: Dictionary[int, int] = {}
	_taken.clear()
	while simulation.state == Simulation.State.PLAYING and ticks < LONGEST_BATTLE:
		var before: Dictionary[int, Vector2i] = {}
		for tank: Tank in simulation.tanks:
			before[tank.id] = tank.position
		var bonus: Bonus = simulation.bonus
		_step()
		ticks += 1
		var place: String = "%s, tick %d" % [title, ticks]
		if not _are_tanks_placed_well():
			check(false, "a tank is in a wall, off the field or in another tank: " + place)
			return record
		if simulation.bonus != null and simulation.bonus != bonus and not simulation.field.is_free(simulation.bonus.position):
			check(false, "a bonus is in a wall: " + place)
		if bonus != null and not events_of(GameEvent.Type.BONUS_TAKEN).is_empty():
			_taken.append(bonus.type)
		for tank: Tank in simulation.tanks:
			var stands: bool = before.get(tank.id) == tank.position and not _has_reason_to_stand(tank)
			stops[tank.id] = stops.get(tank.id, 0) + 1 if stands else 0
			if stops[tank.id] > LONGEST_STOP:
				check(false, "enemy %d stands at %s without a reason: %s" % [tank.id, tank.position, place])
				return record
		if ticks % 100 == 0:
			record.append(snapshot(simulation))
	check(simulation.state != Simulation.State.PLAYING, "the battle ends: " + title)
	record.append(snapshot(simulation))
	return record


func _are_tanks_placed_well() -> bool:
	for index: int in simulation.tanks.size():
		var tank: Tank = simulation.tanks[index]
		if not simulation.field.is_free(tank.position):
			return false
		for other: int in index:
			if tank.rect().intersects(simulation.tanks[other].rect()):
				return false
	return true


## A player, a frozen enemy, an enemy shooting at brick, the base or the player, an enemy with no way to go.
func _has_reason_to_stand(tank: Tank) -> bool:
	if tank.team == Tank.Team.PLAYER or simulation.is_frozen(tank) or simulation.field.is_breakable_ahead(tank.position, tank.direction):
		return true
	var ahead: Rect2i = Rect2i(tank.position + Direction.VECTORS[tank.direction], Vector2i.ONE * TILE)
	for player: Player in simulation.players:
		if player.tank != null and player.tank.rect().intersects(ahead):
			return true
	for direction: int in 4:
		if TankMotion.free_distance(tank, tank.position, direction, SPEED, simulation.field, simulation.tanks) > 0:
			return false
	return true


func _no_random_turns() -> void:
	balance.enemy_behavior = shipped.enemy_behavior.duplicate()
	balance.enemy_behavior.turn_chance = 0


func _open(battle_seed: int = 1, sources: Array[CommandSource] = [FixedSource.new()]) -> void:
	var behavior: EnemyBehavior = balance.enemy_behavior if balance.enemy_behavior != null else shipped.enemy_behavior
	commands = BattleCommands.new(simulation, sources, behavior, make_generator(battle_seed))


## Without bots there is one idle player.
func _open_shipped(battle_seed: int, bots: int = 0) -> void:
	simulation = Simulation.new(
		load("res://game/data/stages/stage_01.tres") as Stage, shipped, make_generator(battle_seed + 1), maxi(1, bots)
	)
	var sources: Array[CommandSource] = [FixedSource.new()]
	if bots > 0:
		sources.clear()
	for index: int in bots:
		sources.append(BotSource.new(simulation, index))
	_open(battle_seed, sources)


func _step(ticks: int = 1) -> void:
	for tick: int in ticks:
		simulation.tick(commands.next_commands())
