extends "res://tests/support/core_test.gd"
## Behavior of the partner: single situations on an empty stage and battles on the shipped stages.
## The human is player 0, the partner player 1, if a test does not say otherwise.

const FixedSource: GDScript = preload("res://tests/support/fixed_source.gd")
const BotSource: GDScript = preload("res://tests/support/bot_source.gd")
## Longest time at one place in a battle, shooting included.
const LONGEST_STOP: int = 480

var shipped: Balance = load("res://game/data/balance.tres")
var behavior: PartnerBehavior = shipped.partner_behavior.duplicate()
var source: PartnerSource
var partner: Tank
var _human: Tank
var _is_defender: bool = false
var _battle: BattleCommands


func test_shoots_at_an_enemy_only_after_a_delay() -> void:
	_open(Vector2i(4, 10), Vector2i(20, 10))
	var enemy: Tank = add_enemy(Vector2i(12, 10) * HALF, Direction.UP)
	var first_shot: int = 0
	for tick: int in range(1, 200):
		_step()
		if first_shot == 0 and not simulation.bullets.is_empty():
			first_shot = tick
		if enemy.hits_left == 0:
			break
	check(first_shot >= behavior.reaction_time + behavior.aim_time - 1, "shoots after %d ticks" % first_shot)
	check(enemy.hits_left == 0, "destroys the enemy")


func test_does_not_see_a_tank_in_the_forest() -> void:
	put("F", 4, 4, 6, 4)
	_open(Vector2i(4, 24), Vector2i(5, 16))
	var enemy: Tank = add_enemy(Vector2i(5, 5) * HALF, Direction.UP)
	for tick: int in 200:
		# Whatever way it takes, it must not come so near that it feels the tank.
		partner.position = Vector2i(5, 16) * HALF
		_step()
		if not simulation.bullets.is_empty():
			break
	check(simulation.bullets.is_empty(), "no shot at a hidden tank")
	check((source.get("_sightings") as Dictionary).is_empty(), "nothing known")
	enemy.position = Vector2i(5, 9) * HALF
	for tick: int in 200:
		if enemy.hits_left == 0:
			break
		_step()
	check(enemy.hits_left == 0, "in the open it is destroyed")


func test_remembers_where_an_enemy_hid_but_not_forever() -> void:
	put("F", 4, 4, 6, 4)
	_open(Vector2i(4, 24), Vector2i(20, 20))
	var enemy: Tank = add_enemy(Vector2i(5, 9) * HALF, Direction.UP)
	for tick: int in behavior.reaction_time + 5:
		_step()
	enemy.position = Vector2i(5, 5) * HALF
	_step()
	var sightings: Dictionary = source.get("_sightings")
	check(sightings.has(enemy.id), "remembered")
	check(sightings.has(enemy.id) and sightings[enemy.id].position == Vector2i(5, 9) * HALF, "at the place where it was seen")
	partner.position = Vector2i(20, 20) * HALF
	for tick: int in behavior.memory_time:
		partner.position = Vector2i(20, 20) * HALF
		_step()
	check(not sightings.has(enemy.id), "forgotten")


func test_does_not_shoot_through_the_human() -> void:
	# In line: partner, human, enemy. Nothing else than waiting is possible in this corridor.
	put("S", 0, 9, 26, 1)
	put("S", 0, 12, 26, 1)
	_open(Vector2i(12, 10), Vector2i(20, 10))
	add_enemy(Vector2i(4, 10) * HALF, Direction.UP)
	for tick: int in 300:
		_step()
		if not simulation.bullets.is_empty():
			break
	check(simulation.bullets.is_empty(), "no shot with the human in line")
	_human.position = Vector2i(4, 24) * HALF
	var has_shot: bool = false
	for tick: int in 300:
		_step()
		has_shot = has_shot or not simulation.bullets.is_empty()
	check(has_shot, "shoots when the way is free")


## The enemy stands between the partner and the base, or behind the base.
func test_never_harms_base_or_wall() -> void:
	for symbol: String in ["B", "S", "."]:
		for stars: int in [0, 3]:
			for column: int in [5, 9, 12, 14, 18]:
				for row: int in [18, 24]:
					stage = make_stage()
					put("B", 11, 23, 4, 3)
					put("E", 12, 24, 2, 2)
					if row == 24 and column > 9 and column < 16:
						continue
					_open(Vector2i(0, 0), Vector2i(20, 24) if column < 12 else Vector2i(4, 24), stars)
					for place: Vector2i in simulation.wall:
						simulation.field.fill(place, Stage.SYMBOLS.find(symbol) as Field.Terrain)
					var wall: PackedByteArray = simulation.field.cells.duplicate()
					add_enemy(Vector2i(column, row) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
					for tick: int in 400:
						_step()
					var title: String = "wall '%s', %d stars, enemy at %d, %d" % [symbol, stars, column, row]
					check(simulation.field.base_alive, "base: " + title)
					check(simulation.field.cells == wall, "wall: " + title)


func test_takes_a_bonus_nearer_to_it_and_leaves_the_other_to_the_human() -> void:
	behavior.bonus_range = 14
	for is_near: bool in [true, false]:
		_open(Vector2i(4, 20), Vector2i(20, 20))
		simulation.bonuses = [Bonus.new(0, Bonus.Type.TANK, Vector2i(14 if is_near else 10, 20) * HALF)]
		_post(Vector2i(20, 20))
		for tick: int in 400:
			_step()
		check_eq(simulation.bonuses.is_empty(), is_near, "bonus taken, nearer to the partner: %s" % is_near)


## The human had enough time. A new bonus starts the time anew.
func test_takes_a_bonus_the_human_leaves() -> void:
	behavior.bonus_range = 14
	check_eq(shipped.partner_behavior.bonus_patience, 480, "8 seconds")
	behavior.bonus_patience = 100
	_open(Vector2i(4, 20), Vector2i(20, 20))
	_post(Vector2i(20, 20))
	for id: int in 2:
		simulation.bonuses = [Bonus.new(id, Bonus.Type.TANK, Vector2i(10, 20) * HALF)]
		for tick: int in behavior.bonus_patience - 5:
			_step()
		check_eq(RouteMap.nearest(partner.position), Vector2i(20, 20), "bonus %d is left to the human" % id)
	for tick: int in 200:
		_step()
	check(simulation.bonuses.is_empty() and simulation.players[1].score == balance.bonus_points, "then the partner takes it")


## One of two belongs to the human, and neither of them hides the other, whatever their order.
func test_goes_for_the_right_one_of_two_bonuses() -> void:
	behavior.bonus_range = 14
	for swapped: bool in [false, true]:
		_open(Vector2i(4, 20), Vector2i(20, 20))
		simulation.bonuses = [
			Bonus.new(0, Bonus.Type.TANK, Vector2i(10, 20) * HALF), Bonus.new(1, Bonus.Type.TANK, Vector2i(20, 12) * HALF),
		]
		var left: Bonus = simulation.bonuses[0]
		if swapped:
			simulation.bonuses.reverse()
		_post(Vector2i(20, 20))
		for tick: int in 400:
			_step()
		check_eq(simulation.bonuses, [left] as Array[Bonus], "only the one for the human is left, swapped %s" % swapped)
		check_eq(simulation.players[1].score, balance.bonus_points, "the partner has the other, swapped %s" % swapped)


func test_takes_the_nearer_of_two_bonuses_first() -> void:
	behavior.bonus_range = 14
	for swapped: bool in [false, true]:
		_open(Vector2i(0, 0), Vector2i(20, 20))
		var near: Bonus = Bonus.new(int(swapped), Bonus.Type.TANK, Vector2i(20, 14) * HALF)
		simulation.bonuses = [near, Bonus.new(int(not swapped), Bonus.Type.TANK, Vector2i(10, 20) * HALF)]
		if swapped:
			simulation.bonuses.reverse()
		_post(Vector2i(20, 20))
		var taken: Array[Bonus] = []
		for tick: int in 600:
			_step()
			for event: GameEvent in events_of(GameEvent.Type.BONUS_TAKEN):
				taken.append(event.bonus)
		check(taken.size() == 2 and taken[0] == near, "the nearer one, then the other, swapped %s" % swapped)


## The time of a bonus goes on when another one comes or goes.
func test_every_bonus_has_its_own_patience() -> void:
	behavior.bonus_range = 14
	behavior.bonus_patience = 200
	_open(Vector2i(4, 20), Vector2i(20, 20))
	_post(Vector2i(20, 20))
	var old: Bonus = Bonus.new(0, Bonus.Type.TANK, Vector2i(10, 20) * HALF)
	var fresh: Bonus = Bonus.new(1, Bonus.Type.TANK, Vector2i(10, 16) * HALF)
	simulation.bonuses = [old, Bonus.new(2, Bonus.Type.TANK, Vector2i(0, 4) * HALF)]
	for tick: int in 150:
		_step()
	# In front of the old one, in place of one that is gone.
	simulation.bonuses = [fresh, old]
	var times: Dictionary[int, int] = {}
	for tick: int in range(150, 700):
		_step()
		for event: GameEvent in events_of(GameEvent.Type.BONUS_TAKEN):
			times[event.bonus.id] = tick
	check(times.has(0) and times.has(1), "the partner takes both")
	if times.size() == 2:
		check(times[0] > 200 and times[0] < 350, "the old one after its own time, tick %d" % times[0])
		check(times[1] > 350, "the new one not before its time, tick %d" % times[1])
	check_eq((source.get("_bonus_ages") as Dictionary).size(), 0, "nothing is remembered of those that are gone")


## Every one of them makes the posts around it worse, not only the first.
func test_posts_keep_away_from_all_bonuses() -> void:
	_open(Vector2i(0, 0), Vector2i(20, 20))
	var posts: Array[Vector2i] = [Vector2i(4, 20), Vector2i(20, 20), Vector2i(12, 14)]
	var prices: Array[Array] = []
	for with_bonuses: bool in [false, true]:
		if with_bonuses:
			simulation.bonuses = [
				Bonus.new(0, Bonus.Type.TANK, posts[0] * HALF), Bonus.new(1, Bonus.Type.TANK, posts[1] * HALF),
				Bonus.new(2, Bonus.Type.TANK, (posts[1] + Vector2i(2, 0)) * HALF),
			]
		source.set("_generator", make_generator())
		prices.append(posts.map(func(post: Vector2i) -> int: return source.call("_post_cost", post)))
	var added: Array = range(3).map(func(index: int) -> int: return prices[1][index] - prices[0][index])
	check_eq(added, [PartnerSource.CROWD_PRICE, PartnerSource.CROWD_PRICE, 0], "once for each post near a bonus")


func test_takes_a_bonus_when_the_human_is_out() -> void:
	behavior.bonus_range = 14
	_open(Vector2i(4, 20), Vector2i(14, 20))
	_remove_human()
	simulation.bonuses = [Bonus.new(0, Bonus.Type.TANK, Vector2i(4, 20) * HALF)]
	for tick: int in 400:
		_step()
	check(simulation.bonuses.is_empty(), "nobody else is there to take it")


func test_danger_for_the_base_comes_first() -> void:
	_open(Vector2i(0, 0), Vector2i(20, 12))
	var far: Tank = add_enemy(Vector2i(24, 4) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	var near_base: Tank = add_enemy(Vector2i(9, 20) * HALF, Direction.UP)
	simulation.bonuses = [Bonus.new(0, Bonus.Type.TANK, Vector2i(24, 12) * HALF)]
	for tick: int in 600:
		_step()
		if near_base.hits_left == 0:
			break
	check(near_base.hits_left == 0, "the enemy at the base is destroyed")
	check_eq(far.hits_left, 4, "the other one has to wait")
	check(not simulation.bonuses.is_empty(), "and so does a bonus nearby")


## A shot towards the base or its wall is allowed only when the enemy cannot get out of its way in time.
func test_does_not_risk_a_miss_towards_the_base() -> void:
	put("B", 11, 23, 4, 3)
	put("E", 12, 24, 2, 2)
	for is_wall_gone: bool in [false, true]:
		for row: int in [8, 17]:
			_open(Vector2i(0, 0), Vector2i(12, row))
			if is_wall_gone:
				for place: Vector2i in simulation.wall:
					simulation.field.fill(place, Field.Terrain.EMPTY)
			var enemy: Tank = add_enemy(Vector2i(12, 20) * HALF, Direction.UP, Tank.EnemyType.FAST)
			source.call("_watch")
			var sighting: PartnerSource.Sighting = (source.get("_sightings") as Dictionary)[enemy.id]
			var title: String = "from row %d, wall gone: %s" % [row, is_wall_gone]
			check_eq(source.call("_can_hit", sighting, Direction.DOWN), row == 17, title)


func test_sees_the_wall_behind_the_last_brick() -> void:
	put("B", 11, 23, 4, 3)
	put("E", 12, 24, 2, 2)
	put("B", 11, 22, 4)
	# With all stars a bullet takes two layers of brick: from here the last one before the wall and the wall itself.
	for stars: int in [2, 3]:
		_open(Vector2i(0, 0), Vector2i(12, 19), stars)
		partner.direction = Direction.DOWN
		for column: int in range(22, 30):
			simulation.field.remove_brick(44 * Field.GRID + column)
		partner.position = Vector2i(12 * HALF, 20 * HALF + CELL)
		check_eq(source.call("_opens_way", Direction.DOWN), stars == 2, "shoots the brick away with %d stars" % stars)


func test_gives_way_to_the_human() -> void:
	# Nothing to do for the partner: it would stay at its post.
	for direction: int in 4:
		_open(Vector2i(10, 10) - Direction.VECTORS[direction] * 2, Vector2i(10, 10))
		_post(Vector2i(10, 10))
		var start_place: Vector2i = _human.position
		for tick: int in 90:
			_step(TankCommand.new(direction))
		var driven: Vector2i = (_human.position - start_place).abs()
		check(driven.x + driven.y > 4 * HALF, "the human gets past, direction %d, driven %s" % [direction, driven])


func test_leaves_the_spawn_point_of_the_human() -> void:
	_open(Vector2i(0, 0), Vector2i(8, 24))
	_remove_human(2)
	_post(Vector2i(8, 24))
	for tick: int in 120:
		_step()
	check(simulation.players[0].tank != null, "the human is back")


## Nobody drives up at the start: it takes a post near the base and stays below the middle.
func test_start_of_every_stage() -> void:
	var paths: PackedStringArray = (load("res://game/data/campaign.tres") as Campaign).stage_paths
	for index: int in paths.size():
		_open_shipped(index, index, paths[index])
		var base: Vector2i = simulation.field.base_position
		for tick: int in 300:
			var command: TankCommand = source.next_command()
			simulation.tick({simulation.players[1].tank.id: command} as Dictionary[int, TankCommand])
			if _row() < behavior.home_row:
				check(false, "stage %d: row %d in tick %d" % [index + 1, _row(), tick])
				break
		var offset: Vector2i = (simulation.players[1].tank.position - base).abs() / HALF
		check(maxi(offset.x, offset.y) <= behavior.guard_range, "stage %d: near the base" % (index + 1))


## A limit for every stage and for every single trip, not an average.
func test_stays_in_its_part_on_every_stage() -> void:
	var paths: PackedStringArray = (load("res://game/data/campaign.tres") as Campaign).stage_paths
	for index: int in paths.size():
		# Several battles: in a single one the partner may be led away for longer, about once in a hundred.
		_check_time_above(paths[index], [index + 1, index + 21, index + 41], 2400, 15 if index == 9 else 3)


## On easy it has more of the field, but it must not leave the base any more than that.
func test_partner_of_easy_is_a_defender_as_well() -> void:
	shipped = (load("res://game/data/difficulty_easy.tres") as Difficulty).make_balance(shipped)
	behavior = shipped.partner_behavior
	test_start_of_every_stage()
	test_stays_in_its_part_on_every_stage()


## Whole battles on stage 10, where water, steel and the wall of the base cut the lower half in two.
func test_rarely_changes_the_side_of_a_divided_stage() -> void:
	_check_time_above("res://game/data/stages/stage_10.tres", [2, 4, 7, 11], 6000, 15)


## It changes the side once for an enemy there and stays, and not at all with the human near that enemy.
func test_changes_the_side_for_an_enemy_nobody_meets() -> void:
	for has_help: bool in [false, true]:
		_open_shipped(1, 1, "res://game/data/stages/stage_10.tres")
		_human = simulation.players[0].tank
		_human.position = (Vector2i(6, 18) if has_help else Vector2i(24, 0)) * HALF
		partner = simulation.players[1].tank
		send_no_more()
		var enemy: Tank = add_enemy(Vector2i(2, 20) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
		enemy.hits_left = 1000
		var trips: int = 0
		var trip: int = 0
		var longest: int = 0
		for tick: int in 1800:
			partner.protection_left = 10
			_human.protection_left = 10
			_step()
			if has_help and (source.get("_sightings") as Dictionary).has(enemy.id):
				# A fight across the water does not open the way either.
				(source.get("_sightings") as Dictionary)[enemy.id].is_fought = true
			if _row() < behavior.home_row:
				if trip == 0 and trips == 0:
					# Somebody on the side it leaves does not turn it back.
					add_enemy(Vector2i(23, 20) * HALF, Direction.UP, Tank.EnemyType.ARMORED).hits_left = 1000
				trips += int(trip == 0)
				trip += 1
				longest = maxi(longest, trip)
			else:
				trip = 0
		check_eq(trips, 0 if has_help else 1, "trips, the human is near: %s" % has_help)
		check(longest <= behavior.cross_time, "a short one: %d ticks" % longest)
		check_eq(RouteMap.nearest(partner.position).x < 14, not has_help, "side, the human is near: %s" % has_help)
		check(enemy.hits_left < 1000 or has_help, "and it fights there")


## With an enemy on either side in turn it does not go back and forth.
func test_does_not_change_the_side_again_at_once() -> void:
	behavior.cross_pause = 1500
	_open_shipped(1, 1, "res://game/data/stages/stage_10.tres")
	_human = simulation.players[0].tank
	_human.position = Vector2i(24, 0) * HALF
	partner = simulation.players[1].tank
	send_no_more()
	var starts: Array[int] = []
	var was_above: bool = false
	for tick: int in 2400:
		partner.protection_left = 10
		_human.protection_left = 10
		if tick % 60 == 0:
			# Always on the side where it is not.
			for tank: Tank in simulation.tanks.duplicate():
				if tank.team == Tank.Team.ENEMY:
					simulation.tanks.erase(tank)
			var is_left: bool = RouteMap.nearest(partner.position).x < 14
			add_enemy((Vector2i(23, 24) if is_left else Vector2i(2, 20)) * HALF, Direction.UP).hits_left = 1000
		_step()
		if _row() < behavior.home_row and not was_above:
			starts.append(tick)
		was_above = _row() < behavior.home_row
	check_eq(starts.size(), 2, "trips at %s" % [starts])
	check(starts.size() < 2 or starts[1] - starts[0] >= behavior.cross_pause - 300, "a pause in between: %s" % [starts])


## Turned away on the way, high above its part, it comes back to where it can.
func test_comes_down_wherever_it_is() -> void:
	for column: int in [9, 15]:
		_open_shipped(1, 1, "res://game/data/stages/stage_10.tres")
		partner = simulation.players[1].tank
		_human = simulation.players[0].tank
		partner.position = Vector2i(column, 9) * HALF
		send_no_more()
		add_enemy(Vector2i(0, 0), Direction.UP)
		for tick: int in 300:
			_step()
		check(_row() >= behavior.home_row, "from column %d it is in row %d" % [column, _row()])


## A new tank starts on the right again, whatever side the last one was on. Without an enemy it stays on its side.
func test_posts_can_be_reached_from_every_tank() -> void:
	_open_shipped(1, 1, "res://game/data/stages/stage_10.tres")
	send_no_more()
	add_enemy(Vector2i(0, 0), Direction.UP)
	for place: Vector2i in [Vector2i(16, 24), Vector2i(8, 24), Vector2i(16, 24)]:
		var tank: Tank = simulation.players[1].tank
		simulation.tanks.erase(tank)
		tank = simulation.call("_add_tank", Tank.Team.PLAYER, place * HALF, Direction.UP, balance.player_speed)
		simulation.players[1].tank = tank
		tank.protection_left = 100000
		for tick: int in 900:
			simulation.tick({tank.id: source.next_command()} as Dictionary[int, TankCommand])
			var post: Vector2i = source.get("_guard_place")
			if tick > 60 and (post.x < 14) != (place.x < 14):
				check(false, "from %s to the post %s in tick %d" % [place, post, tick])
				break
		check((RouteMap.nearest(tank.position).x < 14) == (place.x < 14), "from %s it got to %s" % [place, tank.position / HALF])


## Steel from the middle down to the border, and the human near the enemy. Once there is a gap, the other side is open.
func test_wall_shot_away_opens_the_other_side() -> void:
	put("S", 10, behavior.home_row - 3, 1, Stage.SIZE - behavior.home_row + 3)
	_open_defender(Vector2i(4, 14), Vector2i(16, 24))
	var enemy: Tank = add_enemy(Vector2i(3, 20) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	enemy.hits_left = 1000
	for tick: int in 900:
		_step()
		if partner.position.x < 11 * HALF or _row() < behavior.home_row:
			check(false, "it left its side in tick %d" % tick)
			return
	for row: int in [20, 21, 22]:
		simulation.field.fill(Vector2i(10, row), Field.Terrain.EMPTY)
	for tick: int in 600:
		_step()
	check(enemy.hits_left < 1000, "through the gap it gets to the enemy")


## Shut in completely it stands still instead of looking for a way for ever, and does not disturb anybody.
func test_shut_in() -> void:
	put("S", 15, 21, 4, 1)
	put("S", 15, 22, 1, 4)
	put("S", 18, 22, 1, 4)
	put("S", 16, 23, 2, 1)
	_open_defender(Vector2i(4, 24), Vector2i(16, 24))
	for tick: int in 300:
		_step()
	check_eq(RouteMap.nearest(partner.position), Vector2i(16, 24), "where it was")


func test_does_not_chase_enemies_above_its_part() -> void:
	_open_defender(Vector2i(4, 24), Vector2i(16, 24))
	var enemy: Tank = add_enemy(Vector2i(2, 2) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	enemy.hits_left = 1000
	var shots: int = 0
	for tick: int in 1800:
		_step()
		for event: GameEvent in events_of(GameEvent.Type.SHOT_FIRED):
			shots += 1
			check(absi(partner.position.x - enemy.position.x) < TILE, "only an enemy in line is shot at")
		if _row() < behavior.home_row:
			check(false, "row %d in tick %d" % [_row(), tick])
			return
	enemy.position.x = partner.position.x
	for tick: int in 120:
		_step()
		shots += events_of(GameEvent.Type.SHOT_FIRED).size()
	check(shots > 0, "in line it shoots from below")
	check(_row() >= behavior.home_row, "without driving up")


func test_meets_enemies_in_its_part() -> void:
	for place: Vector2i in [Vector2i(0, 14), Vector2i(24, 14), Vector2i(0, 22), Vector2i(12, 18)]:
		_open_defender(Vector2i(12, 2), Vector2i(16, 24))
		var enemy: Tank = add_enemy(place * HALF, Direction.DOWN)
		for tick: int in 480:
			if enemy.hits_left > 0:
				_step()
		check_eq(enemy.hits_left, 0, "enemy at %s" % place)


## The enemy stands behind steel, so it cannot be shot from below.
func test_finishes_an_enemy_at_the_border() -> void:
	for is_fought: bool in [false, true]:
		put("S", 0, behavior.home_row - 2, 6, 1)
		_open_defender(Vector2i(4, 24), Vector2i(8, behavior.home_row + 1))
		var enemy: Tank = add_enemy(Vector2i(2, behavior.home_row - 4) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
		enemy.hits_left = 1000
		for tick: int in behavior.reaction_time + 2:
			_step()
		(source.get("_sightings") as Dictionary)[enemy.id].is_fought = is_fought
		var outside: int = 0
		var longest: int = 0
		var highest: int = _row()
		for tick: int in 900:
			_step()
			outside = outside + 1 if _row() < behavior.home_row else 0
			longest = maxi(longest, outside)
			highest = mini(highest, _row())
		check_eq(longest > 0, is_fought, "it leaves its part only for an enemy it fights")
		check(longest <= behavior.finish_time + 90, "not for long: %d ticks" % longest)
		check(highest >= behavior.home_row - behavior.border_range, "not far: row %d" % highest)
		check(_row() >= behavior.home_row, "and it is back")


func test_alone_it_attacks_and_comes_back_for_the_base() -> void:
	# Behind steel: it cannot be shot from below.
	put("S", 0, 5, 26, 1)
	put(".", 20, 5, 2, 1)
	_open_defender(Vector2i(4, 24), Vector2i(16, 24))
	var far: Tank = add_enemy(Vector2i(2, 2) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	far.hits_left = 1000
	for tick: int in 300:
		_step()
	check(_row() >= behavior.home_row, "the human is there: it stays")
	# Waiting for a new tank is not out.
	_remove_human(1)
	for tick: int in 300:
		_step()
		if simulation.players[0].tank != null:
			simulation.tanks.erase(simulation.players[0].tank)
			simulation.players[0].tank = null
			simulation.players[0].respawn_left = 100
	check(_row() >= behavior.home_row, "the human comes back: it stays")
	simulation.players[0].lives = 0
	for tick: int in 900:
		_step()
		if _row() < behavior.home_row - behavior.border_range:
			break
	check(_row() < behavior.home_row - behavior.border_range, "alone it goes up")
	var near: Tank = add_enemy(Vector2i(8, 22) * HALF, Direction.UP)
	for tick: int in 900:
		if near.hits_left > 0:
			_step()
	check_eq(near.hits_left, 0, "the danger for the base comes first")


## An enemy right in line does not hold it up when another one is near the base.
func test_alone_the_danger_comes_before_an_enemy_in_line() -> void:
	_open_defender(Vector2i(4, 24), Vector2i(20, 4))
	_remove_human()
	var in_line: Tank = add_enemy(Vector2i(20, 16) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	in_line.hits_left = 1000
	var near_base: Tank = add_enemy(Vector2i(8, 22) * HALF, Direction.UP)
	for tick: int in 900:
		if near_base.hits_left > 0:
			_step()
	check_eq(near_base.hits_left, 0, "the danger is gone")
	check(in_line.hits_left >= 998, "%d shots at the other one meanwhile" % (1000 - in_line.hits_left))


func test_leaves_bonuses_above_its_part() -> void:
	for row: int in [behavior.home_row - 4, behavior.home_row + 2]:
		behavior.bonus_patience = 0
		_open_defender(Vector2i(4, 24), Vector2i(16, behavior.home_row))
		simulation.bonuses = [Bonus.new(0, Bonus.Type.TANK, Vector2i(18, row) * HALF)]
		for tick: int in 600:
			_step()
		check_eq(simulation.bonuses.is_empty(), row > behavior.home_row, "bonus in row %d" % row)


## Without anything to do it changes its post now and then and stands in between.
func test_is_calm_but_not_idle() -> void:
	for ice: bool in [false, true]:
		if ice:
			put("I", 6, 16, 14, 4)
		_open_defender(Vector2i(0, 0), Vector2i(16, 24))
		var posts: Dictionary[Vector2i, bool] = {}
		var turns: int = 0
		var stands: int = 0
		var longest: int = 0
		for tick: int in 3600:
			var before: Vector2i = partner.position
			var direction: int = partner.direction
			_step()
			turns += int(partner.direction == (direction + 2) % 4)
			stands = stands + 1 if partner.position == before else 0
			longest = maxi(longest, stands)
			posts[source.get("_guard_place")] = true
		check(posts.size() >= 5, "%d posts in a minute" % posts.size())
		check(longest <= behavior.max_guard_time + 60, "stands for %d ticks" % longest)
		check(turns <= 40, "%d turns back" % turns)


## The human keeps driving against it: it goes to one side instead of back and forth.
func test_gives_way_to_one_side() -> void:
	for offset: int in [-1, 0, 1]:
		_open_defender(Vector2i(10, 20), Vector2i(10 + offset, 18))
		var free_after: int = 0
		for tick: int in 200:
			_step(TankCommand.new(Direction.UP))
			if _human.position.y < partner.position.y:
				free_after = tick
				break
		check(free_after > 0, "the human gets past, offset %d" % offset)
	# After its first step to the left it is still a little in the way, and there is more room to the right.
	put("S", 14, 16, 2, 6)
	put("S", 4, 16, 2, 6)
	_open_defender(Vector2i(10, 20), Vector2i(10, 18))
	_post(Vector2i(10, 18))
	var needed: int = 0
	for tick: int in 400:
		_step(TankCommand.new(Direction.UP))
		if _human.position.y < 19 * HALF:
			break
		needed += 1
	check(needed <= 100, "the human waits for %d ticks" % needed)
	# A corridor too narrow for both: it must not tremble.
	put("S", 7, 0, 2, 22)
	put("S", 12, 0, 2, 22)
	_open_defender(Vector2i(9, 18), Vector2i(10, 16))
	var turns: int = 0
	for tick: int in 300:
		var direction: int = partner.direction
		_step(TankCommand.new(Direction.UP))
		turns += int(partner.direction != direction)
	check(turns <= 40, "%d turns in the corridor" % turns)


func test_steel_opens_only_with_all_stars() -> void:
	for stars: int in [2, 3]:
		stage = make_stage()
		put("S", 14, 4, 6, 6)
		put(".", 16, 6, 2, 2)
		_open(Vector2i(0, 24), Vector2i(16, 6), stars)
		add_enemy(Vector2i(4, 14) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
		var shots: int = 0
		for tick: int in 500:
			_step()
			shots += events_of(GameEvent.Type.SHOT_FIRED).size()
		var is_outside: bool = not partner.rect().intersects(Rect2i(Vector2i(16, 6) * HALF, Vector2i.ONE * TILE))
		check_eq(is_outside, stars == 3, "out of the steel box with %d stars" % stars)
		check(stars == 3 or shots == 0, "no useless shots at steel: %d" % shots)


func test_works_for_any_player() -> void:
	stage.player_spawns = [Vector2i(8, 24), Vector2i(16, 24), Vector2i(20, 24)]
	for index: int in 3:
		simulation = Simulation.new(stage, balance, make_generator(), 3)
		var enemy: Tank = add_enemy(Vector2i(4, 16) * HALF, Direction.UP)
		source = PartnerSource.new(simulation, index, behavior, make_generator())
		for tick: int in 900:
			if enemy.hits_left == 0:
				break
			var command: TankCommand = source.next_command()
			simulation.tick({simulation.players[index].tank.id: command})
		check(enemy.hits_left == 0, "player %d destroys the enemy" % index)
		check(simulation.players[index].score > 0, "and gets the points")


func test_waits_without_a_tank_and_while_held() -> void:
	_open(Vector2i(4, 24), Vector2i(20, 10))
	add_enemy(Vector2i(12, 10) * HALF, Direction.UP)
	for tick: int in 60:
		_step()
	simulation.players_freeze_left = 5
	var command: TankCommand = source.next_command()
	check_eq([command.direction, command.fire], [Direction.NONE, false], "frozen")
	simulation.players_freeze_left = 0
	check(_count_busy(60) > 0, "busy again")
	partner.stopped_left = 5
	check_eq(_count_busy(60), 0, "stopped by an ally")
	partner.stopped_left = 0
	check(_count_busy(60) > 0, "and busy again")
	simulation.tanks.erase(partner)
	simulation.players[1].tank = null
	simulation.players[1].respawn_left = 5
	command = source.next_command()
	check_eq([command.direction, command.fire], [Direction.NONE, false], "without a tank")
	simulation.players_freeze_left = 0
	for tick: int in 10:
		simulation.tick({})
		source.next_command()
	partner = simulation.players[1].tank
	check(partner != null, "a new tank")
	var origin: Vector2i = partner.position
	for tick: int in 60:
		_step()
	check(partner.position != origin, "and it goes on")


func test_changes_nothing_and_repeats_from_its_seed() -> void:
	var records: Array[Array] = []
	for partner_seed: int in [5, 5, 6]:
		_open_shipped(3, partner_seed)
		var record: Array = []
		for tick: int in 1500:
			if tick % 50 == 0:
				var before: Array = snapshot(simulation)
				record.append(before)
				source.next_command()
				check(snapshot(simulation) == before, "asking for a command changes nothing, tick %d" % tick)
			simulation.tick(_battle.next_commands())
		records.append(record)
	check(records[0] == records[1], "same seed")
	check(records[0] != records[2], "another seed")


## The first 25 seconds on every stage.
func test_battles_on_all_stages() -> void:
	var paths: PackedStringArray = (load("res://game/data/campaign.tres") as Campaign).stage_paths
	for index: int in paths.size():
		_check_battle(paths[index], index)


func test_map_keeps_up_with_the_field() -> void:
	put("B", 4, 4, 5, 3)
	put("S", 10, 8, 2, 4)
	put("W", 14, 2, 3, 3)
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var map: RouteMap = RouteMap.new(simulation.field, [])
	simulation.field.remove_brick(9 * Field.GRID + 9)
	simulation.field.fill(Vector2i(5, 5), Field.Terrain.EMPTY)
	simulation.field.fill(Vector2i(10, 8), Field.Terrain.EMPTY)
	simulation.field.fill(Vector2i(25, 25), Field.Terrain.STEEL)
	map.update(simulation.field)
	var fresh: RouteMap = RouteMap.new(simulation.field, [])
	check(map.get("_places") == fresh.get("_places"), "ground")
	check(map.get("_covers") == fresh.get("_covers"), "cover")


func test_map_does_not_lead_above_a_row() -> void:
	# A wall with an opening at the top, and a brick in it.
	put("S", 12, 4, 1, 22)
	_open(Vector2i(0, 0), Vector2i(20, 20))
	var map: RouteMap = RouteMap.new(simulation.field, [])
	for first_row: int in [0, 10]:
		map.begin(Vector2i(20, 20), RouteMap.STEP, 0, first_row)
		map.add_goal(Vector2i(4, 20), 0, 7)
		map.add_goal(Vector2i(22, 5), 5000, 8)
		while not map.search(1000):
			pass
		check_eq(map.goal_from(Vector2i(20, 20)), 7 if first_row == 0 else RouteMap.NO_GOAL, "goal with first row %d" % first_row)
		check_eq(map.region(Vector2i(20, 20), false, first_row).has(RouteMap.to_index(Vector2i(4, 20))), first_row == 0, "region with first row %d" % first_row)
	simulation.field.fill(Vector2i(12, 20), Field.Terrain.BRICK)
	simulation.field.fill(Vector2i(12, 21), Field.Terrain.BRICK)
	map.update(simulation.field)
	check(map.region(Vector2i(20, 20), false, 10).has(RouteMap.to_index(Vector2i(4, 20))), "brick can be shot away")


func test_map_finds_the_cheapest_way() -> void:
	# A wall over the whole field with a gap on the right and brick in the middle.
	put("S", 0, 12, 24)
	put("B", 10, 12, 2)
	start(Vector2i(0, 24) * HALF, Direction.UP)
	for limit: int in [1, 7, 1000]:
		var map: RouteMap = RouteMap.new(simulation.field, [])
		map.begin(Vector2i(10, 20), 100, 0)
		map.add_goal(Vector2i(10, 5), 30, 7)
		# Closed ground is no goal.
		map.add_goal(Vector2i(4, 12), 0, 8)
		var calls: int = 1
		while not map.search(limit):
			calls += 1
			if calls > 2000:
				break
		# 15 steps, two of them in brick.
		check_eq(map.cost_from(Vector2i(10, 20)), 30 + 13 * 10 + 2 * 100, "through the brick, limit %d" % limit)
		check_eq(map.goal_from(Vector2i(10, 20)), 7, "the goal")
	var other: RouteMap = RouteMap.new(simulation.field, [])
	other.begin(Vector2i(10, 20), 0, 0)
	other.add_goal(Vector2i(10, 5), 0, 7)
	check(other.search(1000), "finished")
	check_eq(other.cost_from(Vector2i(10, 20)), (15 + 2 * 14) * 10, "around, when brick is closed")


func _check_battle(path: String, battle_seed: int) -> void:
	_open_shipped(battle_seed, battle_seed, path)
	var stop: int = 0
	var driven: int = 0
	for tick: int in 1500:
		var tank: Tank = simulation.players[1].tank
		var place: Vector2i = tank.position if tank != null else Vector2i.ZERO
		simulation.tick(_battle.next_commands())
		for hit: GameEvent in events_of(GameEvent.Type.BULLET_HIT):
			if tank != null and hit.tank_id == tank.id:
				check(hit.surface != GameEvent.Surface.BASE, "%s, tick %d: the partner hits the base" % [path, tick])
		var stands: bool = tank != null and simulation.players[1].tank == tank and tank.position == place
		stop = stop + 1 if stands and not simulation.is_held(tank) else 0
		driven += int(not stands)
		if stop > LONGEST_STOP:
			break
	check(stop <= LONGEST_STOP, "%s: the partner stands still" % path)
	check(driven > 500 or simulation.state != Simulation.State.PLAYING, "%s: it drove in %d ticks" % [path, driven])


## One battle for every seed, while the human is in it.
func _check_time_above(path: String, seeds: Array[int], ticks: int, percent: int) -> void:
	var above: int = 0
	var longest: int = 0
	var alive: int = 0
	for battle_seed: int in seeds:
		_open_shipped(battle_seed, battle_seed, path)
		var trip: int = 0
		for tick: int in ticks:
			simulation.tick(_battle.next_commands())
			if simulation.state != Simulation.State.PLAYING or simulation.players[0].lives == 0:
				break
			var tank: Tank = simulation.players[1].tank
			# A tank that an ally or a clock holds up there cannot come back.
			if tank == null or simulation.is_held(tank):
				continue
			alive += 1
			trip = trip + 1 if _row() < behavior.home_row else 0
			above += int(trip > 0)
			longest = maxi(longest, trip)
	var title: String = "%s, seeds %s" % [path.get_file(), seeds]
	check(alive > 1000, "%s: %d ticks" % [title, alive])
	check(above * 100 <= alive * percent, "%s: %d of %d ticks above its part" % [title, above, alive])
	check(longest <= behavior.cross_time, "%s: a trip of %d ticks" % [title, longest])


## Places are in half tiles.
func _open(human_place: Vector2i, partner_place: Vector2i, stars: int = 0) -> void:
	_human = start(human_place * HALF, Direction.UP, 0, 2)
	partner = simulation.players[1].tank
	partner.position = partner_place * HALF
	partner.stars = stars
	if not _is_defender:
		# The whole field is its part. What the test is about does not depend on it.
		behavior.home_row = 0
	source = PartnerSource.new(simulation, 1, behavior, make_generator())
	# Notices its tank, so that a test may choose its post, see `_post`.
	source.next_command()


## The same with its real part of the field.
func _open_defender(human_place: Vector2i, partner_place: Vector2i) -> void:
	_is_defender = true
	_open(human_place, partner_place)


## Of the partner, in half tiles.
func _row() -> int:
	return RouteMap.nearest(simulation.players[1].tank.position).y


## Where the partner waits as long as it knows no enemy.
func _post(place: Vector2i) -> void:
	source.set("_guard_place", place)
	source.set("_guard_left", 1000000)
	source.set("_goal", PartnerSource.GUARD_GOAL)
	(source.get("_posts") as Array).clear()
	source.set("_weighed_danger", Vector2i(12, 0))


## How many of the next commands are not empty, while the battle stands still.
func _count_busy(count: int) -> int:
	var result: int = 0
	for index: int in count:
		var command: TankCommand = source.next_command()
		result += int(command.direction != Direction.NONE or command.fire)
	return result


## The human stands still without a command.
func _step(human_command: TankCommand = TankCommand.new()) -> void:
	var commands: Dictionary[int, TankCommand] = {}
	var command: TankCommand = source.next_command()
	if simulation.players[1].tank != null:
		commands[simulation.players[1].tank.id] = command
	if simulation.players[0].tank != null:
		commands[simulation.players[0].tank.id] = human_command
	simulation.tick(commands)


func _remove_human(lives: int = 0) -> void:
	simulation.tanks.erase(_human)
	simulation.players[0].tank = null
	simulation.players[0].lives = lives


## The bot plays the human.
func _open_shipped(battle_seed: int, partner_seed: int, path: String = "res://game/data/stages/stage_01.tres") -> void:
	simulation = Simulation.new(load(path) as Stage, shipped, make_generator(battle_seed + 1), 2)
	source = PartnerSource.new(simulation, 1, behavior, make_generator(partner_seed))
	var sources: Array[CommandSource] = [BotSource.new(simulation, 0), source]
	_battle = BattleCommands.new(simulation, sources, shipped.enemy_behavior, make_generator(battle_seed))
