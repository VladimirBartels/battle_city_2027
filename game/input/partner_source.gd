class_name PartnerSource
extends CommandSource
## The computer playing as a partner: a defender that stays in the lower part of the field, meets the enemies that
## come there, takes bonuses near it and keeps out of the way of the other players. Only alone it goes further. It knows only what is seen on the field, and that with a delay.
##
## In every tick the first of these that applies gives the command: a bullet on its way to the tank, a player
## whose way is blocked, an enemy in line, the way to the goal. Goals are chosen by `RouteMap`.

## Most places searched in one tick. This spreads the cost of a choice, it is no matter of balance.
const SEARCH_LIMIT: int = 60
const NOBODY: int = -1
## Goals besides enemies, which have their `Tank.id`.
const BONUS_GOAL: int = 1000000
const GUARD_GOAL: int = 1000001
## A bullet hits a tank whose center is less than this beside its line.
const HIT_WIDTH: int = Field.HALF_TILE + Bullet.HALF_WIDTH
## Ticks without moving on after which the partner tries another way, and how long it then keeps to it.
const STUCK_TIME: int = 40
const DETOUR_TIME: int = 20
## Price of a place that another tank or a bonus for somebody else occupies, and of one that others need.
const TANK_PRICE: int = 80
const POLITE_PRICE: int = 25
## Guard posts weighed in one tick.
const POST_LIMIT: int = 10
## The danger has to move this far before the partner looks for another post, and not sooner than this after the last one.
const DANGER_SHIFT: int = 4
const POST_PAUSE: int = 45
## What a post costs near another player, and what the present one is worth or, after its time, costs. Posts on ice
## cost as much: the tank would slide away from them.
const CROWD_PRICE: int = 60
const HABIT: int = 40
const STALE_PRICE: int = 200
## Of the way to the post, higher than any other goal: it counts only when nothing else can be reached.
const LAST_RESORT: int = 10000
## Ticks between two turns at a post.
const LOOK_TIME: int = 40
## Price of a shooting place that is worse than others, for one reason.
const RISK_PRICE: int = 15
const LAST: int = Stage.SIZE - 2

enum Stop { NOTHING, BRICK, STEEL, GUARDED }


## What the partner knows of an enemy.
class Sighting:
	var tank: Tank
	## Where it was seen last.
	var position: Vector2i
	var direction: int
	## Tile units in the last tick.
	var motion: Vector2i
	var is_visible: bool = true
	## Ticks since it came into sight, and since it was seen last.
	var seen_for: int = 0
	var hidden_for: int = 0
	## Ticks in line with the partner.
	var in_line_for: int = 0
	## It is in the partner's part of the field or on its way there.
	var is_threat: bool = false
	## The partner has shot at it from its own part.
	var is_fought: bool = false


var _simulation: Simulation
var _index: int
var _behavior: PartnerBehavior
var _generator: RandomNumberGenerator
var _map: RouteMap
## 1 for every cell of the base and of the wall around it, whether the wall stands or not.
var _guarded: PackedByteArray = []
var _tank: Tank = null
## By `Tank.id`.
var _sightings: Dictionary[int, Sighting] = {}
## By `Bullet.id`: x is the number of ticks since it came into sight, y is 1 if the partner will defend itself.
var _bullets: Dictionary[int, Vector2i] = {}
var _my_bullet_count: int = 0
## For how many ticks every bonus has been on the field, by `Bonus.id`.
var _bonus_ages: Dictionary[int, int] = {}
## What it knows of its bullets by star level: the speed of the last one it has seen.
var _my_bullet_speeds: Array[int] = []
var _shot_left: int = 0
## Ticks for which the partner keeps its direction after a turn to an enemy: nobody aims back and forth.
var _aim_left: int = 0
var _goal: int = NOBODY
## Enemies still to be weighed for the running choice.
var _to_weigh: Array[int] = []
var _is_searching: bool = false
var _think_left: int = 0
## No other player is in the battle any more.
var _is_alone: bool = false
var _is_in_danger: bool = false
## The highest row of its part, -1 before the first choice.
var _first_row: int = -1
## Ticks above its own part.
var _outside_for: int = 0
## Ticks left for changing to the other side of its part, where to, and ticks until the next change.
var _cross_left: int = 0
var _cross_to: Vector2i
var _cross_pause: int = 0
var _guard_place: Vector2i
var _guard_left: int = 0
## Posts still to be weighed, the best one so far and its cost.
var _posts: Array[Vector2i] = []
var _best_post: Vector2i
var _best_cost: int = 0
## Where the danger was when the posts were weighed, and ticks until it counts again.
var _weighed_danger: Vector2i
var _pause_left: int = 0
var _look_left: int = 0
var _has_arrived: bool = false
## The time at the present post is over.
var _wants_change: bool = false
## Ticks in the way of another player.
var _in_way_for: int = 0
## A direction kept for a while: to give way or to get free.
var _detour: int = Direction.NONE
var _detour_left: int = 0
var _last_position: Vector2i
var _is_driving: bool = false
var _stuck_for: int = 0
## Ticks at a goal from which no shot was possible.
var _waiting_for: int = 0


func _init(
	simulation: Simulation, player_index: int, behavior: PartnerBehavior, generator: RandomNumberGenerator
) -> void:
	_simulation = simulation
	_index = player_index
	_behavior = behavior
	_generator = generator
	_map = RouteMap.new(simulation.field, simulation.wall)
	_my_bullet_speeds.resize(Tank.MAX_STARS + 1)
	_my_bullet_speeds.fill(behavior.expected_bullet_speed)
	_guarded.resize(Field.GRID * Field.GRID)
	var base: Vector2i = simulation.field.base_position / Field.HALF_TILE
	for place: Vector2i in simulation.wall + [base, base + Vector2i.RIGHT, base + Vector2i.DOWN, base + Vector2i.ONE]:
		for cell: int in Field.half_tile_cells(place):
			_guarded[cell] = 1


func next_command() -> TankCommand:
	if _tank != _simulation.players[_index].tank:
		_tank = _simulation.players[_index].tank
		_start_afresh()
	_watch()
	if _tank == null or _simulation.is_held(_tank):
		return TankCommand.new()
	_map.update(_simulation.field)
	_update_role()
	_think()
	var command: TankCommand = _decide()
	_is_driving = command.direction != Direction.NONE
	return command


func _start_afresh() -> void:
	_map.clear()
	_is_searching = false
	_think_left = 0
	_guard_left = 0
	_goal = NOBODY
	_posts.clear()
	_outside_for = 0
	_cross_left = 0
	_look_left = 0
	_in_way_for = 0
	_detour_left = 0
	_stuck_for = 0
	_waiting_for = 0
	_aim_left = 0
	_my_bullet_count = 0
	_is_driving = false
	if _tank != null:
		_last_position = _tank.position


func _decide() -> TankCommand:
	_stuck_for = _stuck_for + 1 if _is_driving and _tank.position == _last_position else 0
	_last_position = _tank.position
	_detour_left = maxi(0, _detour_left - 1)
	var command: TankCommand = _defend()
	if command == null:
		command = _give_way()
	if command == null:
		command = _attack()
	if command == null:
		command = _drive()
	return command


#region What the partner sees

func _watch() -> void:
	_shot_left = maxi(0, _shot_left - 1)
	_aim_left = maxi(0, _aim_left - 1)
	for id: int in _sightings:
		_sightings[id].is_visible = false
	for tank: Tank in _simulation.tanks:
		if tank.team != Tank.Team.ENEMY or not _can_see(tank):
			continue
		var sighting: Sighting = _sightings.get(tank.id)
		if sighting == null:
			sighting = Sighting.new()
			sighting.tank = tank
			sighting.position = tank.position
			_sightings[tank.id] = sighting
		sighting.motion = tank.position - sighting.position if sighting.hidden_for == 0 else Vector2i.ZERO
		sighting.position = tank.position
		sighting.direction = tank.direction
		sighting.is_visible = true
		sighting.hidden_for = 0
		sighting.seen_for += 1
	for id: int in _sightings.keys():
		var sighting: Sighting = _sightings[id]
		if sighting.is_visible:
			continue
		sighting.hidden_for += 1
		sighting.in_line_for = 0
		# An explosion is seen in the forest, too.
		if sighting.hidden_for > _behavior.memory_time or not _simulation.tanks.has(sighting.tank):
			_sightings.erase(id)
	_watch_bullets()
	_watch_bonuses()


func _watch_bonuses() -> void:
	var present: Dictionary[int, int] = {}
	for bonus: Bonus in _simulation.bonuses:
		present[bonus.id] = _bonus_ages.get(bonus.id, -1) + 1
	_bonus_ages = present


func _watch_bullets() -> void:
	var present: Dictionary[int, Vector2i] = {}
	var mine: int = 0
	for bullet: Bullet in _simulation.bullets:
		if _tank != null and bullet.owner_id == _tank.id:
			mine += 1
		elif bullet.team == Tank.Team.ENEMY and not _is_forest(bullet.position):
			if not _bullets.has(bullet.id):
				_bullets[bullet.id] = Vector2i(0, int(_generator.randi_range(1, 100) <= _behavior.dodge_chance))
			present[bullet.id] = _bullets[bullet.id] + Vector2i.RIGHT
	_bullets = present
	_my_bullet_count = mine
	for event: GameEvent in _simulation.events:
		if _tank != null and event.type == GameEvent.Type.SHOT_FIRED and event.tank_id == _tank.id:
			_shot_left = _generator.randi_range(_behavior.min_shot_interval, _behavior.max_shot_interval)
			for bullet: Bullet in _simulation.bullets:
				if bullet.owner_id == _tank.id:
					_my_bullet_speeds[event.stars] = bullet.speed


## A tank is hidden when there is forest over all of it, except from a tank that touches it.
func _can_see(tank: Tank) -> bool:
	if _tank != null and tank.rect().grow(Field.CELL).intersects(_tank.rect()):
		return true
	var last: int = Field.TILE - 1
	for offset: Vector2i in [
		Vector2i.ONE * Field.HALF_TILE, Vector2i.ZERO, Vector2i(last, 0), Vector2i(0, last), Vector2i(last, last)
	]:
		if not _is_forest(tank.position + offset):
			return true
	return false


func _is_forest(point: Vector2i) -> bool:
	return (
		_simulation.field.terrain_at(mini(point.x / Field.CELL, Field.GRID - 1), mini(point.y / Field.CELL, Field.GRID - 1))
		== Field.Terrain.FOREST
	)


func _knows(sighting: Sighting) -> bool:
	return sighting.seen_for >= _behavior.reaction_time

#endregion
#region Its part of the field

# Alone it plays everywhere, otherwise it defends.
func _update_role() -> void:
	var is_alone: bool = _simulation.players.all(func(player: Player) -> bool: return player.tank == _tank or player.lives == 0)
	if is_alone != _is_alone or _first_row < 0:
		_is_alone = is_alone
		_first_row = 0 if is_alone else _behavior.home_row
		_map.set_border(_first_row, _behavior.border_cost)
		_think_left = 0
	var here: Vector2i = RouteMap.nearest(_tank.position)
	_outside_for = _outside_for + 1 if here.y < _first_row else 0
	_cross_pause = maxi(0, _cross_pause - 1)
	_cross_left = maxi(0, _cross_left - 1)
	if _outside_for == 0 and RouteMap.nearest(_last_position).y < _first_row:
		# Back in its part, on either side.
		_cross_left = 0
	for id: int in _sightings:
		var sighting: Sighting = _sightings[id]
		var row: int = RouteMap.nearest(sighting.position).y
		# A little more room on the way out, so that an enemy at the border does not make it hesitate.
		sighting.is_threat = row >= _first_row - _behavior.border_range - (2 if sighting.is_threat else 0)
		if sighting.is_threat and sighting.seen_for == _behavior.reaction_time:
			# Just noticed: a new choice at once.
			_think_left = 0
		sighting.is_fought = sighting.is_fought and sighting.is_threat and _outside_for < _behavior.finish_time


# Everything that can be reached from `place` without going higher than its part begins, or than the place itself.
func _region(place: Vector2i) -> Dictionary[int, bool]:
	return _map.region(place, _opens_steel(), mini(_first_row, place.y))


# Whether an enemy is in its part, but where no way leads from here, and no other player is near it.
func _is_needed_on_the_other_side() -> bool:
	var region: Dictionary[int, bool] = _region(RouteMap.nearest(_tank.position))
	for id: int in _sightings:
		var position: Vector2i = _sightings[id].position
		_cross_to = RouteMap.nearest(position)
		if not _knows(_sightings[id]) or _cross_to.y < _first_row or region.has(RouteMap.to_index(_cross_to)):
			continue
		if not _simulation.players.any(func(player: Player) -> bool:
			return (
				player.tank != null and player.tank != _tank
				and _half_tiles_between(player.tank.position, position) <= _behavior.danger_range
			)):
			return true
	return false


# The highest row from which the partner may shoot at the enemy.
func _first_row_for(sighting: Sighting) -> int:
	if sighting.is_fought and RouteMap.nearest(sighting.position).y < _first_row:
		return _first_row - _behavior.border_range
	return _first_row


# The known enemy nearest to the base, null without one.
func _find_danger() -> Sighting:
	var result: Sighting = null
	var nearest: int = RouteMap.FAR
	for id: int in _sightings:
		var way: int = _half_tiles_between(_sightings[id].position, _simulation.field.base_position)
		if _knows(_sightings[id]) and way < nearest:
			nearest = way
			result = _sightings[id]
	return result

#endregion
#region Choice of the goal

# One step per tick: look at the field, weigh one enemy after the other, search a part of the ways.
func _think() -> void:
	_think_left -= 1
	_guard_left -= 1
	_pause_left -= 1
	if _is_searching:
		if not _to_weigh.is_empty():
			var id: int = _to_weigh.pop_back()
			if _sightings.has(id):
				_weigh(_sightings[id])
		elif _map.search(SEARCH_LIMIT):
			_is_searching = false
			_goal = _map.goal_from(RouteMap.nearest(_tank.position))
			# A danger it cannot get to must not keep it from the others.
			_is_in_danger = _is_in_danger and _sightings.has(_goal) and _is_danger(_sightings[_goal])
			if _goal == GUARD_GOAL and _cross_pause == 0 and _is_needed_on_the_other_side():
				_cross_left = _behavior.cross_time
				_cross_pause = _behavior.cross_pause
				_goal = NOBODY
				_think_left = 0
	elif not _posts.is_empty():
		_weigh_posts()
	elif _think_left <= 0:
		_think_left = _behavior.think_time
		_begin()


func _begin() -> void:
	if _look_for_posts():
		return
	_is_searching = true
	var steel_cost: int = RouteMap.STEP + _behavior.steel_cost if _opens_steel() else 0
	var here: Vector2i = RouteMap.nearest(_tank.position)
	_map.begin(here, RouteMap.STEP + _behavior.brick_cost, steel_cost, _highest_row(here))
	for player: Player in _simulation.players:
		if player.tank == _tank:
			continue
		if player.tank == null:
			if player.lives > 0:
				_map.add_price(Rect2i(player.spawn, Vector2i.ONE * Field.TILE), POLITE_PRICE)
			continue
		_map.add_price(player.tank.rect(), TANK_PRICE)
		# The line of fire of the other player.
		var forward: Vector2i = Direction.VECTORS[player.tank.direction]
		_map.add_price(Rect2i(player.tank.position + forward * Field.TILE, Vector2i.ONE * Field.TILE), POLITE_PRICE)
		_map.add_price(Rect2i(player.tank.position + forward * Field.TILE * 2, Vector2i.ONE * Field.TILE), POLITE_PRICE)
	_to_weigh.clear()
	_is_in_danger = false
	for id: int in _sightings:
		# Others are shot at when they come in line, but nobody drives after them.
		if _knows(_sightings[id]) and _sightings[id].is_threat:
			_to_weigh.append(id)
			_is_in_danger = _is_in_danger or _is_danger(_sightings[id])
	if _cross_left > 0:
		# Only the post on the other side: nothing else keeps it above its part.
		_to_weigh.clear()
	else:
		for bonus: Bonus in _simulation.bonuses:
			_weigh_bonus(bonus)
	_map.add_goal(_guard_place, LAST_RESORT, GUARD_GOAL)


# No way leads above this row, not even to another place in its own part: water and steel may cut that in two.
# Outside of it the partner may go on at its height until it is back.
func _highest_row(here: Vector2i) -> int:
	if _cross_left > 0:
		return 0
	var row: int = mini(_first_row, here.y)
	for id: int in _sightings:
		row = mini(row, _first_row_for(_sightings[id]))
	return maxi(0, row)


func _weigh_bonus(bonus: Bonus) -> void:
	if RouteMap.nearest(bonus.position).y < _first_row:
		return
	var way: int = _half_tiles_between(bonus.position, _tank.position)
	if _bonus_ages[bonus.id] < _behavior.bonus_patience and _is_nearer_to_others(bonus.position):
		_map.add_price(bonus.rect(), TANK_PRICE)
	elif way <= _behavior.bonus_range:
		var cost: int = _behavior.bonus_weight + (_behavior.danger_weight if _is_in_danger else 0)
		_map.add_goal(RouteMap.nearest(bonus.position), cost, BONUS_GOAL)


# Goals are the places from which the enemy can be shot.
func _weigh(sighting: Sighting) -> void:
	var field: Field = _simulation.field
	var cost: int = 0
	if not _is_danger(sighting):
		cost = _behavior.base_weight * _half_tiles_between(sighting.position, field.base_position)
		cost += _behavior.danger_weight if _is_in_danger else 0
		if _is_nearer_to_others(sighting.position):
			cost += _behavior.leave_weight
	if sighting.tank.id != _goal:
		cost += _behavior.switch_weight
	var enemy_place: Vector2i = RouteMap.nearest(sighting.position)
	var first_row: int = _first_row_for(sighting)
	for direction: int in 4:
		var step: Vector2i = Direction.VECTORS[direction]
		var risk: int = 0
		if direction == sighting.direction:
			risk += RISK_PRICE
		# From here the partner would shoot towards the base.
		if _look(sighting.position + Vector2i.ONE * Field.HALF_TILE, (direction + 2) % 4, Field.SIZE)[0] == Stop.GUARDED:
			risk += RISK_PRICE * 4
		# An ally behind the enemy: no shot would be possible.
		if _is_ally_in_line(sighting.position + Vector2i.ONE * Field.HALF_TILE, (direction + 2) % 4, Field.SIZE):
			risk += RISK_PRICE * 8
		var place: Vector2i = enemy_place
		# Not the full sight: the enemy may be up to half a step farther away than its place.
		for distance: int in range(1, _behavior.sight):
			place += step
			if not RouteMap.is_inside(place) or not _map.is_open_for_bullets(place):
				break
			if distance >= 2 and place.y >= first_row:
				_map.add_goal(place, cost + risk + distance, sighting.tank.id)


func _is_danger(sighting: Sighting) -> bool:
	return _half_tiles_between(sighting.position, _simulation.field.base_position) <= _behavior.danger_range


# Starts to weigh all posts when it is time for another one or the danger has moved. Returns whether it did.
func _look_for_posts() -> bool:
	var danger: Sighting = _find_danger()
	var base: Vector2i = _simulation.field.base_position / Field.HALF_TILE
	var place: Vector2i = RouteMap.nearest(danger.position) if danger != null else Vector2i(base.x, 0)
	var is_at_once: bool = (
		_map.ground(_guard_place) != RouteMap.Ground.FREE or _guard_place.y < _first_row
		# A new tank, or its last post cannot be reached.
		or _goal == NOBODY
	)
	if not is_at_once and danger != null and danger.is_threat and _goal != GUARD_GOAL:
		# It is busy with an enemy.
		return false
	if not is_at_once and _guard_left > 0:
		var shift: Vector2i = (place - _weighed_danger).abs()
		if maxi(shift.x, shift.y) < DANGER_SHIFT or _pause_left > 0:
			return false
	_wants_change = _guard_left <= 0
	if _wants_change:
		_guard_left = _generator.randi_range(_behavior.min_guard_time, _behavior.max_guard_time)
	_pause_left = POST_PAUSE
	_weighed_danger = place
	_best_cost = RouteMap.FAR
	var reach: int = _behavior.guard_range
	var region: Dictionary[int, bool] = _region(_cross_to if _cross_left > 0 else RouteMap.nearest(_tank.position))
	for row: int in range(maxi(_first_row, base.y - reach), LAST + 1):
		for column: int in range(maxi(0, base.x - reach), mini(LAST, base.x + reach) + 1):
			# Every second place is enough.
			var post: Vector2i = Vector2i(column, row)
			if (column + row) % 2 == 0 and _map.ground(post) == RouteMap.Ground.FREE and region.has(RouteMap.to_index(post)):
				_posts.append(post)
	if _posts.is_empty():
		# Shut in.
		_guard_place = RouteMap.nearest(_tank.position)
	return not _posts.is_empty()


func _weigh_posts() -> void:
	for index: int in mini(POST_LIMIT, _posts.size()):
		var post: Vector2i = _posts.pop_back()
		var cost: int = _post_cost(post)
		if cost < _best_cost:
			_best_cost = cost
			_best_post = post
	if _posts.is_empty() and _best_cost < RouteMap.FAR:
		_guard_place = _best_post
		_think_left = 0
		if _goal == NOBODY:
			_goal = GUARD_GOAL


# A good post lies between the base and the danger, looks far up and to the sides, and is not where others are.
func _post_cost(post: Vector2i) -> int:
	var base: Vector2i = _simulation.field.base_position / Field.HALF_TILE
	var reach: int = _behavior.guard_range / 2
	var offset: Vector2i = _weighed_danger - base
	# In front of the wall, or beside it when the danger comes from the side.
	var wanted: Vector2i = base + Vector2i(clampi(offset.x, -reach, reach), clampi(offset.y, -reach, 0))
	var cost: int = RouteMap.STEP * (absi(post.x - wanted.x) + absi(post.y - wanted.y)) + _generator.randi_range(0, HABIT)
	for direction: int in [Direction.UP, Direction.LEFT, Direction.RIGHT]:
		var place: Vector2i = post
		for distance: int in reach * 2:
			place += Direction.VECTORS[direction]
			if not RouteMap.is_inside(place) or not _map.is_open_for_bullets(place):
				break
			cost -= 4 if direction == Direction.UP else 2
	var step: Vector2i = (post - _guard_place).abs()
	if maxi(step.x, step.y) < 2:
		# It keeps its post when the danger moves, but not for too long.
		cost += STALE_PRICE if _wants_change else -HABIT
	if _is_icy(post):
		cost += STALE_PRICE
	# Once, however many there are.
	if _simulation.bonuses.any(func(bonus: Bonus) -> bool:
		return _half_tiles_between(post * Field.HALF_TILE, bonus.position) < 4):
		cost += CROWD_PRICE
	for player: Player in _simulation.players:
		if player.tank == _tank or player.lives == 0:
			continue
		# The way out of the spawn point.
		var way: Vector2i = post - player.spawn / Field.HALF_TILE
		if absi(way.x) < 3 and way.y > -4:
			cost += CROWD_PRICE
		if player.tank == null:
			continue
		var other: Vector2i = RouteMap.nearest(player.tank.position)
		var apart: Vector2i = post - other
		if absi(apart.x) + absi(apart.y) < reach + 2:
			cost += CROWD_PRICE
		# In its line of fire.
		var forward: Vector2i = Direction.VECTORS[player.tank.direction]
		if apart.x * forward.x + apart.y * forward.y > 0 and absi(apart.x * forward.y + apart.y * forward.x) < 2:
			cost += CROWD_PRICE
		if other.y >= _first_row and absi(other.x - base.x) > 1 and signi(other.x - base.x) == signi(post.x - base.x):
			cost += _behavior.side_weight
	return cost


# Whether a tank that stops here, a little early or late, would slide.
func _is_icy(post: Vector2i) -> bool:
	var center: Vector2i = post * Field.HALF_TILE + Vector2i.ONE * Field.HALF_TILE
	for offset: Vector2i in Direction.VECTORS:
		if _simulation.field.is_ice((center + offset * Field.CELL).clamp(Vector2i.ZERO, Vector2i.ONE * (Field.SIZE - 1))):
			return true
	return false


func _is_nearer_to_others(position: Vector2i) -> bool:
	var own: int = _half_tiles_between(position, _tank.position)
	for player: Player in _simulation.players:
		if player.tank != null and player.tank != _tank and _half_tiles_between(position, player.tank.position) <= own:
			return true
	return false


static func _half_tiles_between(first: Vector2i, second: Vector2i) -> int:
	var offset: Vector2i = (first - second).abs()
	return (offset.x + offset.y) / Field.HALF_TILE

#endregion
#region Bullets on their way to the partner

# Shoots the bullet if there is time for that, otherwise steps aside. null: nothing to do.
func _defend() -> TankCommand:
	if _tank.protection_left > 0:
		return null
	for bullet: Bullet in _simulation.bullets:
		var seen: Vector2i = _bullets.get(bullet.id, Vector2i.ZERO)
		if seen.y <= 0 or seen.x < _behavior.reaction_time:
			continue
		var forward: Vector2i = Direction.VECTORS[bullet.direction]
		var offset: Vector2i = _tank.center() - bullet.position
		var ahead: int = offset.x * forward.x + offset.y * forward.y - Field.HALF_TILE
		var aside: int = offset.x * absi(forward.y) + offset.y * absi(forward.x)
		if ahead < 0 or absi(aside) >= HIT_WIDTH or ahead > _behavior.sight * Field.HALF_TILE:
			continue
		if _look(bullet.position, bullet.direction, ahead)[0] != Stop.NOTHING:
			continue
		var toward: int = (bullet.direction + 2) % 4
		var is_in_line: bool = absi(aside) < Field.HALF_TILE
		if is_in_line and _my_bullet_count == 0 and ahead > bullet.speed * 2 and _can_shoot(toward, ahead):
			return TankCommand.new(toward if _tank.direction != toward else Direction.NONE, true)
		if is_in_line and _my_bullet_count > 0 and _tank.direction == toward:
			# Its own bullet is on the way to meet it.
			return null
		var command: TankCommand = _step_aside(bullet, ahead, aside)
		if command != null:
			return command
	return null


func _step_aside(bullet: Bullet, ahead: int, aside: int) -> TankCommand:
	var best: int = Direction.NONE
	var shortest: int = ahead / bullet.speed * _tank.speed
	for direction: int in 4:
		var step: Vector2i = Direction.VECTORS[direction]
		if Direction.is_horizontal(direction) == Direction.is_horizontal(bullet.direction):
			continue
		var needed: int = HIT_WIDTH - aside * (step.x + step.y)
		if needed <= shortest and _free_distance(direction, needed) >= needed:
			best = direction
			shortest = needed - 1
	return TankCommand.new(best) if best != Direction.NONE else null

#endregion
#region Other players

# null: nobody is held up.
func _give_way() -> TankCommand:
	var blocked: int = _blocked_direction()
	_in_way_for = _in_way_for + 1 if blocked != Direction.NONE else 0
	if _in_way_for > _behavior.yield_time and _detour_left == 0:
		_choose_detour(blocked)
	if maxi(_stuck_for, _waiting_for) > STUCK_TIME and _detour_left == 0:
		_stuck_for = 0
		_waiting_for = 0
		_choose_detour(_generator.randi_range(0, 3))
	if _detour_left == 0:
		return null
	if _free_distance(_detour, Field.CELL) == 0:
		_detour_left = 0
		return null
	return TankCommand.new(_detour)


# Where another player wants to drive but cannot because of the partner. A player who waits for a new tank
# wants to come up at the spawn point.
func _blocked_direction() -> int:
	for player: Player in _simulation.players:
		if player.tank == _tank or player.lives == 0:
			continue
		var next: Rect2i = Rect2i(player.spawn, Vector2i.ONE * Field.TILE)
		var direction: int = Direction.UP
		if player.tank != null:
			if not player.tank.is_driving:
				continue
			direction = player.tank.direction
			next = player.tank.rect()
			next.position += Direction.VECTORS[direction] * Field.HALF_TILE
		if next.intersects(_tank.rect()):
			return direction
	return Direction.NONE


# To the side of `direction` with more room, or along it.
func _choose_detour(direction: int) -> void:
	var is_aside: bool = _detour != Direction.NONE and Direction.is_horizontal(_detour) != Direction.is_horizontal(direction)
	if _in_way_for > _behavior.yield_time + 1 and is_aside and _free_distance(_detour, Field.HALF_TILE) == Field.HALF_TILE:
		# Still in the way after the last one: on to the same side, not back.
		_detour_left = DETOUR_TIME
		return
	var longest: int = 0
	for turn: int in [1, 3, 0]:
		var side: int = (direction + turn) % 4
		var room: int = _free_distance(side, Field.TILE * 2)
		if room > longest and (turn != 0 or longest < Field.TILE):
			longest = room
			_detour = side
	if longest > 0:
		_detour_left = DETOUR_TIME

#endregion
#region Enemies in line

# null: no enemy to shoot at.
func _attack() -> TankCommand:
	var best: Sighting = null
	var best_direction: int = Direction.NONE
	var lowest: int = RouteMap.FAR
	for id: int in _sightings:
		var sighting: Sighting = _sightings[id]
		if not sighting.is_visible or not _knows(sighting):
			continue
		var direction: int = _direction_to(sighting)
		if direction == Direction.NONE:
			sighting.in_line_for = 0
			continue
		sighting.in_line_for += 1
		if sighting.in_line_for < _behavior.aim_time or (_aim_left > 0 and direction != _tank.direction):
			continue
		# On the way back to its part or to a danger for the base nobody else holds it up.
		if _outside_for > 0 and not sighting.is_fought:
			continue
		if _is_in_danger and not _is_danger(sighting) and (direction != _tank.direction or _shot_left > 0):
			continue
		var cost: int = _half_tiles_between(sighting.position, _tank.position)
		if _is_danger(sighting):
			cost -= _behavior.danger_range
		if direction == _tank.direction:
			cost -= _behavior.close_range
		if cost < lowest:
			lowest = cost
			best = sighting
			best_direction = direction
	if best == null or not _can_hit(best, best_direction):
		return null
	var is_far: bool = (
		_distance_to(best, best_direction) > _behavior.close_range * Field.HALF_TILE and _free_distance(best_direction, 1) > 0
	)
	var fire: bool = _shot_left == 0
	if best_direction != _tank.direction:
		_aim_left = _behavior.aim_time
	# Without a turn the tank would drive a tick towards the enemy, which does not matter.
	is_far = is_far and _may_approach(best, best_direction)
	if fire and best.is_threat:
		best.is_fought = true
	var direction: int = best_direction if is_far or best_direction != _tank.direction else Direction.NONE
	return TankCommand.new(direction, fire)


# A defender goes towards an enemy only within its part.
func _may_approach(sighting: Sighting, direction: int) -> bool:
	var next: Vector2i = RouteMap.nearest(_tank.position) + Direction.VECTORS[direction]
	return sighting.is_threat and next.y >= _first_row_for(sighting)


# Direction in which the enemy is in line now or when a bullet gets there.
func _direction_to(sighting: Sighting) -> int:
	var offset: Vector2i = sighting.position - _tank.position
	var time: int = maxi(0, maxi(absi(offset.x), absi(offset.y)) - Field.TILE) / _bullet_speed() + 1
	if maxi(absi(offset.x), absi(offset.y)) > _behavior.sight * Field.HALF_TILE:
		return Direction.NONE
	offset += sighting.motion * time
	if absi(offset.x) < absi(offset.y):
		return (Direction.DOWN if offset.y > 0 else Direction.UP) if absi(offset.x) < HIT_WIDTH else Direction.NONE
	return (Direction.RIGHT if offset.x > 0 else Direction.LEFT) if absi(offset.y) < HIT_WIDTH else Direction.NONE


# From the front edge to the enemy.
func _distance_to(sighting: Sighting, direction: int) -> int:
	var offset: Vector2i = sighting.position - _tank.position
	var forward: Vector2i = Direction.VECTORS[direction]
	return maxi(0, offset.x * forward.x + offset.y * forward.y - Field.TILE)


# Whether a shot now gets to the enemy and does no harm to friends, not even if it misses.
func _can_hit(sighting: Sighting, direction: int) -> bool:
	var place: Vector2i = _place_after_turn(direction)
	var center: Vector2i = place + Vector2i.ONE * Field.HALF_TILE
	var muzzle: Vector2i = center + Direction.VECTORS[direction] * Field.HALF_TILE
	var distance: int = _distance_to(sighting, direction)
	var time: int = distance / _bullet_speed() + 1
	var across: Vector2i = Vector2i.DOWN if Direction.is_horizontal(direction) else Vector2i.RIGHT
	var offset: Vector2i = sighting.position + sighting.motion * time - place
	if absi(offset.x * across.x + offset.y * across.y) >= HIT_WIDTH:
		return false
	var stop: Array[int] = _look(muzzle, direction, Field.SIZE)
	if stop[1] < distance:
		return false
	if _is_ally_in_line(center, direction, distance):
		return false
	if stop[0] != Stop.GUARDED and not _is_ally_in_line(center, direction, stop[1]):
		return true
	# The bullet must not fly on: the enemy cannot leave the line in time and no other bullet takes it away.
	var now: Vector2i = sighting.position - place
	if absi(now.x * across.x + now.y * across.y) + sighting.tank.speed * time >= HIT_WIDTH:
		return false
	return not _simulation.bullets.any(func(bullet: Bullet) -> bool: return bullet.team == Tank.Team.PLAYER)


## Whether a shot over `distance` hits neither a friend nor what the partner protects.
func _can_shoot(direction: int, distance: int) -> bool:
	var center: Vector2i = _place_after_turn(direction) + Vector2i.ONE * Field.HALF_TILE
	var stop: Array[int] = _look(center + Direction.VECTORS[direction] * Field.HALF_TILE, direction, Field.SIZE)
	return stop[0] != Stop.GUARDED and stop[1] >= distance and not _is_ally_in_line(center, direction, stop[1])


func _place_after_turn(direction: int) -> Vector2i:
	return TankMotion.turned_position(_tank, direction, _simulation.field, _simulation.tanks)


# `distance` is counted from the front edge. The ally may drive on or turn while the bullet flies.
func _is_ally_in_line(center: Vector2i, direction: int, distance: int) -> bool:
	var forward: Vector2i = Direction.VECTORS[direction]
	for player: Player in _simulation.players:
		var ally: Tank = player.tank
		if ally == null or ally == _tank:
			continue
		var offset: Vector2i = ally.center() - center
		var ahead: int = offset.x * forward.x + offset.y * forward.y - Field.TILE
		if ahead <= -Field.TILE or ahead >= distance + Field.TILE:
			continue
		var aside: int = offset.x * absi(forward.y) + offset.y * absi(forward.x)
		var time: int = maxi(0, ahead) / _bullet_speed() + 1
		# The longer the bullet flies, the more room the ally needs for what it may do meanwhile.
		var width: int = HIT_WIDTH + Field.CELL + time * ally.speed / 4
		if absi(aside) < width:
			return true
		if ally.is_driving and Direction.is_horizontal(ally.direction) != Direction.is_horizontal(direction):
			var step: Vector2i = Direction.VECTORS[ally.direction]
			var later: int = aside + (step.x + step.y) * time * ally.speed
			if absi(later) < width or signi(later) != signi(aside):
				return true
	return false


# What stops a bullet with its tip at `start`, as [Stop, distance]. Wall or base count as GUARDED, also behind brick
# that a tank with all stars shoots away together with them.
func _look(start: Vector2i, direction: int, limit: int) -> Array[int]:
	var horizontal: bool = Direction.is_horizontal(direction)
	var side: int = start.y if horizontal else start.x
	var edge: int = start.x if horizontal else start.y
	var first: int = maxi(0, (side - Bullet.BRICK_HALF_WIDTH) / Field.CELL)
	var last: int = mini(Field.GRID - 1, (side + Bullet.BRICK_HALF_WIDTH - 1) / Field.CELL)
	var first_inner: int = (side - Bullet.HALF_WIDTH) / Field.CELL
	var last_inner: int = (side + Bullet.HALF_WIDTH - 1) / Field.CELL
	var cells: PackedByteArray = _simulation.field.cells
	var layer: int = Field.first_layer(edge, direction)
	var step: int = 1 if Direction.is_forward(direction) else -1
	var lane_step: int = Field.GRID if horizontal else 1
	while layer >= 0 and layer < Field.GRID:
		var distance: int = Field.layer_distance(edge, layer, direction)
		if distance >= limit:
			return [Stop.NOTHING, limit]
		var found: Stop = Stop.NOTHING
		var cell: int = Field.layer_cell(layer, first, direction)
		for lane: int in range(first, last + 1):
			var terrain: int = cells[cell]
			if terrain == Field.Terrain.BRICK or (
				(terrain == Field.Terrain.STEEL or terrain == Field.Terrain.BASE) and lane >= first_inner and lane <= last_inner
			):
				if _guarded[cell] == 1:
					return [Stop.GUARDED, distance]
				found = maxi(found, Stop.BRICK if terrain == Field.Terrain.BRICK else Stop.STEEL) as Stop
			cell += lane_step
		if found != Stop.NOTHING:
			if found == Stop.BRICK and _opens_steel() and Field.has_layer(layer + step):
				for lane: int in range(first, last + 1):
					if _guarded[Field.layer_cell(layer + step, lane, direction)] == 1:
						return [Stop.GUARDED, distance]
			return [found, distance]
		layer += step
	return [Stop.NOTHING, mini(limit, Field.layer_distance(edge, layer, direction))]


func _bullet_speed() -> int:
	return _my_bullet_speeds[_tank.stars]


func _opens_steel() -> bool:
	return _tank.stars == Tank.MAX_STARS

#endregion
#region Driving

func _drive() -> TankCommand:
	if _goal == GUARD_GOAL and _is_at_post():
		_waiting_for = 0
		return _look_around()
	_has_arrived = false
	var direction: int = _way_to_goal()
	if direction == Direction.NONE:
		# Arrived or nowhere to go. A new choice is due, but not in every tick.
		_think_left = mini(_think_left, _behavior.think_time / 3)
		# At a shooting place, but the shot is not possible after all.
		_waiting_for = _waiting_for + 1 if _goal < BONUS_GOAL else 0
		return TankCommand.new()
	_waiting_for = 0
	if _aim_left > 0 and direction != _tank.direction:
		return TankCommand.new()
	return TankCommand.new(direction, _opens_way(direction))


# A turn moves the tank a little. That does not matter at a post.
func _is_at_post() -> bool:
	var offset: Vector2i = (_tank.position - _guard_place * Field.HALF_TILE).abs()
	_has_arrived = maxi(offset.x, offset.y) <= (Field.HALF_TILE / 2 if _has_arrived else _tank.speed * 2)
	return _has_arrived


# Turns to the danger, or up the field without one, but not at every move of the enemy.
func _look_around() -> TankCommand:
	_look_left -= 1
	if _look_left > 0 or _aim_left > 0:
		return TankCommand.new()
	_look_left = LOOK_TIME
	var danger: Sighting = _find_danger()
	var offset: Vector2i = danger.position - _tank.position if danger != null else Vector2i.UP
	var directions: Array[int] = [
		Direction.RIGHT if offset.x > 0 else Direction.LEFT, Direction.DOWN if offset.y > 0 else Direction.UP
	]
	if absi(offset.y) >= absi(offset.x):
		directions.reverse()
	for direction: int in directions:
		var center: Vector2i = _place_after_turn(direction) + Vector2i.ONE * Field.HALF_TILE
		if _look(center + Direction.VECTORS[direction] * Field.HALF_TILE, direction, Field.TILE)[0] == Stop.NOTHING:
			return TankCommand.new(direction if direction != _tank.direction else Direction.NONE)
	return TankCommand.new()


func _way_to_goal() -> int:
	var place: Vector2i = RouteMap.nearest(_tank.position)
	var ahead: int = _tank.direction
	var forward: Vector2i = Direction.VECTORS[ahead]
	var offset: Vector2i = _tank.position - place * Field.HALF_TILE
	var past: int = offset.x * forward.x + offset.y * forward.y
	if absi(past) * 2 > _tank.speed and _free_distance(ahead, 1) > 0:
		# Between two places: go on to the next one, unless the one behind has become much better.
		var next: Vector2i = place + forward if past > 0 else place
		if _map.cost_through(next) <= _map.cost_through(next - forward) + 2 * RouteMap.STEP and _map.cost_from(next) < RouteMap.FAR:
			return ahead
	var best: int = Direction.NONE
	var lowest: int = _map.cost_from(place)
	for direction: int in [ahead, (ahead + 1) % 4, (ahead + 3) % 4, (ahead + 2) % 4]:
		var cost: int = _map.cost_through(place + Direction.VECTORS[direction])
		if cost <= lowest and cost < RouteMap.FAR and (best == Direction.NONE or cost < lowest):
			best = direction
			# Straight on is worth a small detour: it looks calmer.
			lowest = cost - (RouteMap.STEP / 2 if direction == ahead else 0)
	return best


# Whether there is brick right ahead, or steel for a tank with all stars, that may be shot away.
func _opens_way(direction: int) -> bool:
	var center: Vector2i = _place_after_turn(direction) + Vector2i.ONE * Field.HALF_TILE
	var stop: Array[int] = _look(center + Direction.VECTORS[direction] * Field.HALF_TILE, direction, Field.HALF_TILE)
	if stop[0] != Stop.BRICK and not (stop[0] == Stop.STEEL and _opens_steel()):
		return false
	return not _is_ally_in_line(center, direction, stop[1])


func _free_distance(direction: int, limit: int) -> int:
	return TankMotion.free_distance(
		_tank, _place_after_turn(direction), direction, limit, _simulation.field, _simulation.tanks
	)

#endregion
