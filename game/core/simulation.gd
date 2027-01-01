class_name Simulation
extends RefCounted
## A battle on one stage. One `tick` call = 1/60 s. A new battle = a new instance.

## BASE_LOST: the base is destroyed but has lives left, so the same stage is played again.
enum State { PLAYING, WON, GAME_OVER, BASE_LOST }

var field: Field
var players: Array[Player] = []
## Every tank on the field, players and enemies.
var tanks: Array[Tank] = []
var bullets: Array[Bullet] = []
## Types of all enemies of the stage in order of arrival.
var enemy_order: Array[Tank.EnemyType] = []
## Every bonus on the field, in order of creation. They never overlap.
var bonuses: Array[Bonus] = []
## Ticks during which the enemies stand still.
var freeze_left: int = 0
## Ticks during which the players stand still.
var players_freeze_left: int = 0
## Half tiles of the wall around the base.
var wall: Array[Vector2i] = []
## Ticks during which the wall is made of steel. At most one of the two is running.
var steel_wall_left: int = 0
## Ticks during which the wall is gone.
var open_wall_left: int = 0
## Of the whole game, including the base on the field.
var base_lives: int = 0
var state: State = State.PLAYING
## Events of the last tick, or the start events before the first tick.
var events: Array[GameEvent] = []

var _stage: Stage
var _balance: Balance
## Scores of the players at the start of the battle, in their order.
var _start_scores: Array[int] = []
## Chooses bonuses and nothing else.
var _generator: RandomNumberGenerator
var _next_tank_id: int = 0
var _next_bullet_id: int = 0
var _next_bonus_id: int = 0
## Enemies yet to arrive, as indices in `enemy_order`. Those that come back after a tank bonus are at the end.
var _waiting: Array[int] = []
## Enemies destroyed so far, the last one at the end. A tank bonus takes it away again.
var _destroyed: Array[int] = []
## Indices of the enemies that have yet to arrive flashing. An enemy does so only once.
var _flashing: Array[int] = []
## Ticks until the next enemy may arrive.
var _arrival_left: int = 0
## Ticks that the battle goes on without enemies before the stage is won.
var _victory_left: int = 0
## Index of the enemy spawn point whose turn it is.
var _next_enemy_spawn: int = 0


## `stage` must have passed the `StageLoader` check, `player_count` must not exceed the number of player spawn points.
## `generator` is for bonuses only: if the enemies shared it, a bonus would change how they drive.
## `carried`: what the players bring from the stage before, in their order. Without it a player starts afresh.
## `p_base_lives`: what is left of the lives of the base, 0 for as many as at the start of a game.
func _init(
	stage: Stage, balance: Balance, generator: RandomNumberGenerator, player_count: int = 1,
	carried: Array[PlayerProgress] = [], p_base_lives: int = 0
) -> void:
	_stage = stage
	_balance = balance
	_generator = generator
	_victory_left = balance.victory_delay
	base_lives = p_base_lives if p_base_lives > 0 else balance.base_lives
	field = Field.new(stage)
	wall = stage.find_wall()
	enemy_order = stage.enemy_types()
	_waiting.assign(range(enemy_order.size()))
	for number: int in balance.flashing_enemies:
		_flashing.append(number - 1)
	_emit(GameEvent.Type.STAGE_STARTED)
	for index: int in player_count:
		var player: Player = Player.new(stage.player_spawns[index] * Field.HALF_TILE, balance.start_lives)
		players.append(player)
		var stars: int = 0
		if index < carried.size():
			player.lives = carried[index].lives
			player.score = carried[index].score
			stars = carried[index].stars
		_start_scores.append(player.score)
		if player.lives > 0:
			_spawn_player_tank(player, stars)


## What the players take to the next stage, in their order. Without a tank there are no stars. Whoever is out comes back.
func progress() -> Array[PlayerProgress]:
	var result: Array[PlayerProgress] = []
	for player: Player in players:
		var stars: int = player.tank.stars if player.tank != null else 0
		var lives: int = player.lives if player.lives > 0 else _balance.comeback_lives
		result.append(PlayerProgress.new(lives, player.score, stars))
	return result


## What the players begin the same stage with after a lost base, in their order: a tank as on stage 1, whatever they had.
## The points of this battle are gone.
func progress_again() -> Array[PlayerProgress]:
	var result: Array[PlayerProgress] = []
	for score: int in _start_scores:
		result.append(PlayerProgress.new(_balance.start_lives, score, 0))
	return result


## Whether no player has a life left. The base does not outlast that.
func are_all_out() -> bool:
	return players.all(func(player: Player) -> bool: return player.lives == 0)


## Puts an enemy on the field outside of the arrival order. The place must be free.
func add_enemy(type: Tank.EnemyType, position: Vector2i, direction: int = Direction.DOWN) -> Tank:
	var stats: EnemyStats = _balance.enemies[type]
	var tank: Tank = _add_tank(Tank.Team.ENEMY, position, direction, stats.speed)
	tank.enemy_type = type
	tank.hits_left = stats.hits
	tank.stars = stats.stars
	_emit_for(GameEvent.Type.TANK_SPAWNED, tank)
	return tank


## Enemies still to be destroyed: on the field and yet to arrive.
func enemies_left() -> int:
	return _waiting.size() + _count_enemies()


## The same as indices in `enemy_order`, not sorted. An enemy added outside of the order has none.
func remaining_order() -> Array[int]:
	var indices: Array[int] = _waiting.duplicate()
	for tank: Tank in tanks:
		if tank.order_index >= 0:
			indices.append(tank.order_index)
	return indices


## Most enemies on the field at once. It depends on who takes part in the battle, not on who is still in it.
func enemy_limit() -> int:
	return _balance.enemy_limit + _balance.enemy_limit_per_ally * maxi(0, players.size() - 1)


## Whether a clock stops the tank.
func is_frozen(tank: Tank) -> bool:
	return (freeze_left if tank.team == Tank.Team.ENEMY else players_freeze_left) > 0


## Whether the tank stands still, because of a clock or of an ally. It keeps its place and direction and ignores commands.
func is_held(tank: Tank) -> bool:
	return is_frozen(tank) or tank.stopped_left > 0


## Index in `players`, -1 for an enemy and for a tank that is no longer on the field.
func player_index(tank: Tank) -> int:
	for index: int in players.size():
		if players[index].tank == tank:
			return index
	return -1


## The part of the wall that can be built now. Half tiles touched by a tank stay as they are.
func free_wall() -> Array[Vector2i]:
	return wall.filter(func(place: Vector2i) -> bool:
		var area: Rect2i = Rect2i(place * Field.HALF_TILE, Vector2i.ONE * Field.HALF_TILE)
		return not tanks.any(func(tank: Tank) -> bool: return tank.rect().intersects(area)))


## The whole state as numbers, to compare two copies of a battle. Two battles on the same stage with the same balance and
## the same numbers go on in the same way, also into the battle after a lost base. What else never changes in a battle and
## the events are not in it.
func state_numbers() -> PackedInt64Array:
	var numbers: PackedInt64Array = [
		state, freeze_left, players_freeze_left, steel_wall_left, open_wall_left, hash(field.cells), int(field.base_alive),
		_generator.state, _next_tank_id, _next_bullet_id, _next_bonus_id, _arrival_left, _next_enemy_spawn,
		_victory_left, base_lives,
	]
	# Every list with its length, so that a number cannot move from one list to the next unseen.
	for list: Array[int] in [_waiting, _destroyed, _flashing, _start_scores]:
		numbers.append(list.size())
		numbers.append_array(PackedInt64Array(list))
	numbers.append(players.size())
	for player: Player in players:
		numbers.append_array(player.state_numbers())
		numbers.append(player.tank.id if player.tank != null else -1)
	numbers.append(tanks.size())
	for tank: Tank in tanks:
		numbers.append_array(tank.state_numbers())
	numbers.append(bullets.size())
	for bullet: Bullet in bullets:
		numbers.append_array(bullet.state_numbers())
		numbers.append(players.find(bullet.player))
	numbers.append(bonuses.size())
	for bonus: Bonus in bonuses:
		numbers.append_array(bonus.state_numbers())
	return numbers


## Stands for the `Tank.id` of a player without a tank in the commands. `index` as in `players`.
static func waiting_id(index: int) -> int:
	return -1 - index


## Whether the player is out and gets a life of a partner by pressing fire.
func can_take_life(index: int) -> bool:
	return take_life_left(index) == 0


## Ticks until the player, who is out, may take a life of a partner. -1 if there is none to take or no need for it.
func take_life_left(index: int) -> int:
	if state != State.PLAYING or index >= players.size() or players[index].lives > 0 or _find_giver() == null:
		return -1
	return players[index].respawn_left


## Commands by `Tank.id`, for a player without a tank by `waiting_id`. A tank without a command stands still. Nothing changes after the outcome.
func tick(commands: Dictionary[int, TankCommand]) -> void:
	events = []
	if state != State.PLAYING:
		return
	var old_bonuses: Array[Bonus] = bonuses.duplicate()
	_take_lives(commands)
	var active: Array[Tank] = tanks.filter(func(tank: Tank) -> bool: return not is_held(tank))
	for tank: Tank in active:
		var direction: int = commands[tank.id].direction if commands.has(tank.id) else Direction.NONE
		TankMotion.steer(tank, direction, field, tanks, _balance.slide_distance)
	for tank: Tank in active:
		TankMotion.move(tank, field, tanks)
	for tank: Tank in active:
		if commands.has(tank.id) and commands[tank.id].fire:
			_fire(tank)
	_move_bullets()
	_count_down()
	_take_bonuses()
	_count_down_bonuses()
	_respawn_players()
	_bring_enemy(old_bonuses)
	_check_outcome()


func _add_tank(team: Tank.Team, position: Vector2i, direction: int, speed: int) -> Tank:
	var tank: Tank = Tank.new(_next_tank_id, team, position, direction, speed)
	_next_tank_id += 1
	tanks.append(tank)
	return tank


func _spawn_player_tank(player: Player, stars: int = 0) -> void:
	player.tank = _add_tank(Tank.Team.PLAYER, player.spawn, Direction.UP, _balance.player_speed)
	player.tank.stars = stars
	player.tank.protection_left = _balance.protection_time
	_emit_for(GameEvent.Type.TANK_SPAWNED, player.tank)


func _fire(tank: Tank) -> void:
	var is_enemy: bool = tank.team == Tank.Team.ENEMY
	var stats: EnemyStats = _balance.enemies[tank.enemy_type] if is_enemy else null
	var in_flight: int = 0
	for bullet: Bullet in bullets:
		if bullet.owner_id == tank.id:
			in_flight += 1
	# An enemy that has taken a star shoots like a player with its star level, but never worse than its type.
	var has_level: bool = not is_enemy or tank.is_improved
	var limit: int = _balance.bullet_limit[tank.stars] if has_level else 0
	if is_enemy:
		limit = maxi(limit, stats.bullet_limit)
	if in_flight >= limit or (in_flight > 0 and tank.shot_pause_left > 0):
		return
	# Set even with a limit of one: a star may raise it before the next shot.
	tank.shot_pause_left = _balance.shot_pause
	var bullet: Bullet = Bullet.new()
	bullet.id = _next_bullet_id
	_next_bullet_id += 1
	bullet.owner_id = tank.id
	bullet.team = tank.team
	bullet.player = _player_of(tank)
	bullet.position = tank.muzzle()
	bullet.direction = tank.direction
	if has_level:
		bullet.speed = _balance.bullet_speed[tank.stars]
		bullet.brick_depth = _balance.brick_depth[tank.stars]
		bullet.pierces_steel = _balance.pierces_steel[tank.stars]
	if is_enemy:
		bullet.speed = maxi(bullet.speed, stats.bullet_speed)
		bullet.brick_depth = maxi(bullet.brick_depth, stats.brick_depth)
	bullets.append(bullet)
	_emit_for(GameEvent.Type.SHOT_FIRED, tank).position = bullet.position


func _move_bullets() -> void:
	var contacts: Array[BulletContact] = BulletMotion.find_contacts(bullets, field, tanks)
	var was_base_alive: bool = field.base_alive
	var brings_bonus: bool = false
	var hit_allies: Array[Tank] = []
	bullets = []
	for contact: BulletContact in contacts:
		if contact.surface == GameEvent.Surface.NONE:
			contact.bullet.position = contact.position()
			bullets.append(contact.bullet)
			continue
		BulletMotion.apply(contact, field)
		var hit: GameEvent = _emit(
			GameEvent.Type.BULLET_HIT, contact.position(), contact.bullet.owner_id, contact.surface
		)
		for tank: Tank in contact.tanks:
			hit.hit_tank_ids.append(tank.id)
			hit.hit_protection = hit.hit_protection or tank.protection_left > 0
			if tank.team != contact.bullet.team:
				brings_bonus = _damage(tank, contact.bullet.player) or brings_bonus
			elif _player_of(tank) != contact.bullet.player:
				# Not the new tank of the shooter. Enemies and their bullets belong to nobody, so they never get here.
				hit_allies.append(tank)
	# After all damage: whether a tank survives the tick must not depend on the order of bullets.
	for tank: Tank in hit_allies:
		_stop(tank)
	if was_base_alive and not field.base_alive:
		_report_base()
	# After all hits: the place depends on the field, but must not depend on the order of bullets.
	if brings_bonus:
		_spawn_bonus()


func _report_base() -> void:
	_emit(GameEvent.Type.BASE_DESTROYED, field.base_position + Vector2i.ONE * Field.HALF_TILE)


# Returns whether the hit brings a bonus.
func _damage(tank: Tank, shooter: Player) -> bool:
	# Another bullet of the same tick may have destroyed the tank already.
	if tank.protection_left > 0 or tank.hits_left == 0:
		return false
	var was_flashing: bool = tank.is_flashing
	tank.is_flashing = false
	# The stars of a player go before the tank does.
	if tank.team == Tank.Team.PLAYER and tank.stars > 0:
		tank.stars -= 1
	else:
		tank.hits_left -= 1
	if tank.hits_left > 0:
		_emit_for(GameEvent.Type.TANK_HIT, tank)
	else:
		_destroy(tank, shooter)
	return was_flashing


# The bullet of an ally does no harm.
func _stop(tank: Tank) -> void:
	if tank.protection_left > 0 or tank.stopped_left > 0 or tank.hits_left == 0:
		return
	# The countdown of this tick is still to come.
	tank.stopped_left = _balance.ally_stop_time + 1
	_emit_for(GameEvent.Type.TANK_STOPPED, tank)


# Without a `shooter` nobody gets the points.
func _destroy(tank: Tank, shooter: Player = null) -> void:
	tanks.erase(tank)
	if tank.order_index >= 0:
		_destroyed.append(tank.order_index)
	var event: GameEvent = _emit_for(GameEvent.Type.TANK_DESTROYED, tank)
	var player: Player = _player_of(tank)
	if player != null:
		player.tank = null
		player.lives -= 1
		player.respawn_left = _balance.respawn_delay if player.lives > 0 else _balance.take_life_delay
	elif shooter != null:
		event.points = _balance.enemies[tank.enemy_type].points
		_add_score(shooter, event.points, event.position)


# `place`: where the points were earned. The score only grows, so every limit is passed once in a game. A player who is
# out gets the life as well and comes back.
func _add_score(player: Player, points: int, place: Vector2i) -> void:
	var lives_before: int = player.score / _balance.extra_life_score
	player.score += points
	for life: int in player.score / _balance.extra_life_score - lives_before:
		_add_life(player, place)


func _add_life(player: Player, place: Vector2i) -> void:
	if player.lives == 0:
		player.respawn_left = mini(player.respawn_left, _balance.respawn_delay)
	player.lives += 1
	if player.tank != null:
		_emit_for(GameEvent.Type.LIFE_GAINED, player.tank).position = place
	else:
		_emit(GameEvent.Type.LIFE_GAINED, place)


# Everybody who is out can do it, nobody is asked. The new tank comes after the usual delay.
func _take_lives(commands: Dictionary[int, TankCommand]) -> void:
	for index: int in players.size():
		var player: Player = players[index]
		var id: int = player.tank.id if player.tank != null else waiting_id(index)
		var fires: bool = commands.has(id) and commands[id].fire
		if fires and not player.holds_fire and can_take_life(index):
			_find_giver().lives -= 1
			player.lives = 1
			player.respawn_left = _balance.respawn_delay
			_emit(GameEvent.Type.LIFE_TAKEN, player.spawn + Vector2i.ONE * Field.HALF_TILE)
		player.holds_fire = fires


# The player with the most lives, null if nobody can spare one.
func _find_giver() -> Player:
	var result: Player = null
	for player: Player in players:
		if player.lives >= 2 and (result == null or player.lives > result.lives):
			result = player
	return result


# Nothing if there is no place left.
func _spawn_bonus() -> void:
	var starts: Array[Vector2i] = []
	for player: Player in players:
		if player.lives > 0:
			starts.append(player.spawn)
	# An enemy must not get it without moving, and every bonus has its place for itself.
	var places: Array[Vector2i] = Bonus.find_places(field, starts).filter(func(place: Vector2i) -> bool:
		var area: Rect2i = Rect2i(place, Vector2i.ONE * Field.TILE)
		return not bonuses.any(func(other: Bonus) -> bool: return other.rect().intersects(area)) and not tanks.any(
			func(tank: Tank) -> bool: return tank.team == Tank.Team.ENEMY and tank.rect().intersects(area)))
	if places.is_empty():
		return
	var type: Bonus.Type = Bonus.draw_type(_balance.bonus_weights, _generator)
	var bonus: Bonus = Bonus.new(_next_bonus_id, type, places[_generator.randi_range(0, places.size() - 1)])
	_next_bonus_id += 1
	bonuses.append(bonus)
	_emit(GameEvent.Type.BONUS_SPAWNED, bonus.center()).bonus = bonus


# Before new effects start, so that each of them lasts for its full number of ticks.
func _count_down() -> void:
	for tank: Tank in tanks:
		tank.protection_left = maxi(0, tank.protection_left - 1)
		tank.shot_pause_left = maxi(0, tank.shot_pause_left - 1)
		tank.stopped_left = maxi(0, tank.stopped_left - 1)
	freeze_left = maxi(0, freeze_left - 1)
	players_freeze_left = maxi(0, players_freeze_left - 1)
	if steel_wall_left == 1 or open_wall_left == 1:
		_build_wall(Field.Terrain.BRICK)
	steel_wall_left = maxi(0, steel_wall_left - 1)
	open_wall_left = maxi(0, open_wall_left - 1)


# All players come before all enemies, then the order of the lists counts. Whoever touches several bonuses takes all of
# them. Each effect starts at once: an enemy that a player has just destroyed or frozen gets nothing any more.
func _take_bonuses() -> void:
	for player: Player in players:
		if player.tank == null:
			continue
		for bonus: Bonus in _touched_bonuses(player.tank):
			var event: GameEvent = _take_bonus(bonus, player.tank)
			event.points = _balance.bonus_points
			_add_score(player, event.points, event.position)
			_apply_bonus(bonus, player)
	# A copy: the grenade of an enemy takes tanks of players out of the list.
	for tank: Tank in tanks.duplicate():
		if tank.team == Tank.Team.ENEMY and not is_frozen(tank):
			for bonus: Bonus in _touched_bonuses(tank):
				_take_bonus(bonus, tank)
				_apply_enemy_bonus(bonus.type, tank)


func _touched_bonuses(tank: Tank) -> Array[Bonus]:
	return bonuses.filter(func(bonus: Bonus) -> bool: return bonus.rect().intersects(tank.rect()))


func _take_bonus(bonus: Bonus, tank: Tank) -> GameEvent:
	bonuses.erase(bonus)
	var event: GameEvent = _emit_for(GameEvent.Type.BONUS_TAKEN, tank)
	event.position = bonus.center()
	event.bonus = bonus
	return event


# After taking, so that a bonus can be taken in its last tick as well.
func _count_down_bonuses() -> void:
	for bonus: Bonus in bonuses.duplicate():
		if bonus.time_left > 0:
			bonus.time_left -= 1
			if bonus.time_left == 0:
				bonuses.erase(bonus)


func _apply_bonus(taken: Bonus, player: Player) -> void:
	match taken.type:
		Bonus.Type.STAR:
			player.tank.stars = mini(player.tank.stars + 1, Tank.MAX_STARS)
		Bonus.Type.GRENADE:
			for tank: Tank in tanks.duplicate():
				if tank.team == Tank.Team.ENEMY and tank.protection_left == 0:
					_destroy(tank)
		Bonus.Type.CLOCK:
			freeze_left = _balance.clock_time
		Bonus.Type.SHOVEL:
			steel_wall_left = _balance.shovel_time
			open_wall_left = 0
			_build_wall(Field.Terrain.STEEL)
		Bonus.Type.TANK:
			_add_life(player, taken.center())
		Bonus.Type.HELMET:
			player.tank.protection_left = maxi(player.tank.protection_left, _balance.helmet_time)


func _apply_enemy_bonus(type: Bonus.Type, enemy: Tank) -> void:
	match type:
		Bonus.Type.STAR:
			enemy.stars = mini(enemy.stars + 1, Tank.MAX_STARS)
			enemy.is_improved = true
		Bonus.Type.GRENADE:
			for player: Player in players:
				if player.tank != null:
					_damage(player.tank, null)
		Bonus.Type.CLOCK:
			players_freeze_left = _balance.players_clock_time
		Bonus.Type.SHOVEL:
			open_wall_left = _balance.open_wall_time
			steel_wall_left = 0
			for place: Vector2i in wall:
				field.fill(place, Field.Terrain.EMPTY)
		Bonus.Type.TANK:
			if not _destroyed.is_empty():
				_waiting.append(_destroyed.pop_back())
		Bonus.Type.HELMET:
			enemy.protection_left = maxi(enemy.protection_left, _balance.enemy_helmet_time)


func _build_wall(terrain: Field.Terrain) -> void:
	for place: Vector2i in free_wall():
		field.fill(place, terrain)


func _respawn_players() -> void:
	for player: Player in players:
		if player.tank != null:
			continue
		if player.respawn_left > 0:
			player.respawn_left -= 1
		elif player.lives > 0 and not TankMotion.is_taken(player.spawn, tanks):
			_spawn_player_tank(player)


# At most one enemy per tick. An occupied point is skipped in favor of the next free one.
# A flashing enemy limits the time of `old_bonuses`, but not of a bonus created in this tick. A time that runs goes on.
func _bring_enemy(old_bonuses: Array[Bonus]) -> void:
	_arrival_left = maxi(0, _arrival_left - 1)
	if _arrival_left > 0 or _waiting.is_empty() or _count_enemies() >= enemy_limit():
		return
	var count: int = _stage.enemy_spawns.size()
	for step: int in count:
		var index: int = (_next_enemy_spawn + step) % count
		var place: Vector2i = _stage.enemy_spawns[index] * Field.HALF_TILE
		if not TankMotion.is_taken(place, tanks):
			var order_index: int = _waiting.pop_front()
			var enemy: Tank = add_enemy(enemy_order[order_index], place)
			enemy.order_index = order_index
			if _flashing.has(order_index):
				_flashing.erase(order_index)
				enemy.is_flashing = true
				for bonus: Bonus in old_bonuses:
					if bonus.time_left == 0:
						bonus.time_left = _balance.old_bonus_time
			_arrival_left = _balance.enemy_interval
			_next_enemy_spawn = (index + 1) % count
			return


# Defeat comes first: it wins over a victory in the same tick, and in the time after the last enemy.
func _check_outcome() -> void:
	# Nobody is left to defend the base.
	if field.base_alive and are_all_out():
		field.base_alive = false
		_report_base()
	if not field.base_alive:
		base_lives -= 1
		state = State.BASE_LOST if base_lives > 0 else State.GAME_OVER
		_emit(GameEvent.Type.STAGE_LOST if base_lives > 0 else GameEvent.Type.GAME_OVER)
	elif enemies_left() > 0:
		_victory_left = _balance.victory_delay
	elif _victory_left > 0:
		_victory_left -= 1
	else:
		state = State.WON
		_emit(GameEvent.Type.STAGE_WON)


# null for an enemy.
func _player_of(tank: Tank) -> Player:
	var index: int = player_index(tank)
	return players[index] if index >= 0 else null


func _count_enemies() -> int:
	var count: int = 0
	for tank: Tank in tanks:
		if tank.team == Tank.Team.ENEMY:
			count += 1
	return count


func _emit(
	type: GameEvent.Type, position: Vector2i = Vector2i.ZERO, tank_id: int = -1,
	surface: GameEvent.Surface = GameEvent.Surface.NONE
) -> GameEvent:
	var event: GameEvent = GameEvent.new(type, position, tank_id, surface)
	events.append(event)
	return event


# An event about a tank, at its center.
func _emit_for(type: GameEvent.Type, tank: Tank) -> GameEvent:
	var event: GameEvent = _emit(type, tank.center(), tank.id)
	event.team = tank.team
	event.enemy_type = tank.enemy_type
	event.stars = tank.stars
	return event
