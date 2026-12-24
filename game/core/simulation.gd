class_name Simulation
extends RefCounted
## A battle on one stage. One `tick` call = 1/60 s. A new battle = a new instance.

enum State { PLAYING, WON, GAME_OVER }

var field: Field
var players: Array[Player] = []
## Every tank on the field, players and enemies.
var tanks: Array[Tank] = []
var bullets: Array[Bullet] = []
var state: State = State.PLAYING
## Events of the last tick, or the start events before the first tick.
var events: Array[GameEvent] = []

var _stage: Stage
var _balance: Balance
var _next_tank_id: int = 0
var _next_bullet_id: int = 0
## How many enemies have arrived so far, also the index of the next one in `Stage.enemies`.
var _arrived_enemies: int = 0
## Ticks until the next enemy may arrive.
var _arrival_left: int = 0
## Index of the enemy spawn point whose turn it is.
var _next_enemy_spawn: int = 0


## `stage` must have passed the `StageLoader` check, `player_count` must not exceed the number of player spawn points.
func _init(stage: Stage, balance: Balance, player_count: int = 1) -> void:
	_stage = stage
	_balance = balance
	field = Field.new(stage)
	_emit(GameEvent.Type.STAGE_STARTED)
	for index: int in player_count:
		var player: Player = Player.new(stage.player_spawns[index] * Field.HALF_TILE, balance.start_lives)
		players.append(player)
		_spawn_player_tank(player)


## Puts an enemy on the field outside of the arrival order. The place must be free.
func add_enemy(type: Tank.EnemyType, position: Vector2i, direction: int = Direction.DOWN) -> Tank:
	var stats: EnemyStats = _balance.enemies[type]
	var tank: Tank = _add_tank(Tank.Team.ENEMY, position, direction, stats.speed)
	tank.enemy_type = type
	tank.hits_left = stats.hits
	return tank


## Enemies still to be destroyed: on the field and yet to arrive.
func enemies_left() -> int:
	return _stage.enemies.length() - _arrived_enemies + _count_enemies()


## Commands by `Tank.id`. A tank without a command stands still. Nothing changes after the outcome.
func tick(commands: Dictionary[int, TankCommand]) -> void:
	events = []
	if state != State.PLAYING:
		return
	for tank: Tank in tanks:
		var direction: int = commands[tank.id].direction if commands.has(tank.id) else Direction.NONE
		TankMotion.steer(tank, direction, field, tanks, _balance.slide_distance)
	for tank: Tank in tanks:
		TankMotion.move(tank, field, tanks)
	for tank: Tank in tanks:
		if commands.has(tank.id) and commands[tank.id].fire:
			_fire(tank)
	_move_bullets()
	for tank: Tank in tanks:
		tank.protection_left = maxi(0, tank.protection_left - 1)
	_respawn_players()
	_bring_enemy()
	_check_outcome()


func _add_tank(team: Tank.Team, position: Vector2i, direction: int, speed: int) -> Tank:
	var tank: Tank = Tank.new(_next_tank_id, team, position, direction, speed)
	_next_tank_id += 1
	tanks.append(tank)
	_emit(GameEvent.Type.TANK_SPAWNED, tank.center(), tank.id)
	return tank


func _spawn_player_tank(player: Player) -> void:
	player.tank = _add_tank(Tank.Team.PLAYER, player.spawn, Direction.UP, _balance.player_speed)
	player.tank.protection_left = _balance.protection_time


func _fire(tank: Tank) -> void:
	var is_enemy: bool = tank.team == Tank.Team.ENEMY
	var stats: EnemyStats = _balance.enemies[tank.enemy_type] if is_enemy else null
	var in_flight: int = 0
	for bullet: Bullet in bullets:
		if bullet.owner_id == tank.id:
			in_flight += 1
	if in_flight >= (stats.bullet_limit if is_enemy else _balance.bullet_limit[tank.stars]):
		return
	var bullet: Bullet = Bullet.new()
	bullet.id = _next_bullet_id
	_next_bullet_id += 1
	bullet.owner_id = tank.id
	bullet.team = tank.team
	bullet.position = tank.muzzle()
	bullet.direction = tank.direction
	bullet.speed = stats.bullet_speed if is_enemy else _balance.bullet_speed[tank.stars]
	bullet.brick_depth = stats.brick_depth if is_enemy else _balance.brick_depth[tank.stars]
	bullet.pierces_steel = not is_enemy and _balance.pierces_steel[tank.stars]
	bullets.append(bullet)
	_emit(GameEvent.Type.SHOT_FIRED, bullet.position, tank.id)


func _move_bullets() -> void:
	var contacts: Array[BulletContact] = BulletMotion.find_contacts(bullets, field, tanks)
	var was_base_alive: bool = field.base_alive
	bullets = []
	for contact: BulletContact in contacts:
		if contact.surface == GameEvent.Surface.NONE:
			contact.bullet.position = contact.position()
			bullets.append(contact.bullet)
			continue
		BulletMotion.apply(contact, field)
		_emit(GameEvent.Type.BULLET_HIT, contact.position(), contact.bullet.owner_id, contact.surface)
		for tank: Tank in contact.tanks:
			if tank.team != contact.bullet.team:
				_damage(tank)
	if was_base_alive and not field.base_alive:
		_emit(GameEvent.Type.BASE_DESTROYED, field.base_position + Vector2i.ONE * Field.HALF_TILE)


func _damage(tank: Tank) -> void:
	# Another bullet of the same tick may have destroyed the tank already.
	if tank.protection_left > 0 or tank.hits_left == 0:
		return
	tank.hits_left -= 1
	if tank.hits_left > 0:
		_emit(GameEvent.Type.TANK_HIT, tank.center(), tank.id)
		return
	tanks.erase(tank)
	_emit(GameEvent.Type.TANK_DESTROYED, tank.center(), tank.id)
	for player: Player in players:
		if player.tank == tank:
			player.tank = null
			player.lives -= 1
			player.respawn_left = _balance.respawn_delay


func _respawn_players() -> void:
	for player: Player in players:
		if player.tank != null or player.lives == 0:
			continue
		if player.respawn_left > 0:
			player.respawn_left -= 1
		elif not TankMotion.is_taken(player.spawn, tanks):
			_spawn_player_tank(player)


# At most one enemy per tick. An occupied point is skipped in favor of the next free one.
func _bring_enemy() -> void:
	_arrival_left = maxi(0, _arrival_left - 1)
	if _arrival_left > 0 or _arrived_enemies == _stage.enemies.length() or _count_enemies() >= _balance.enemy_limit:
		return
	var count: int = _stage.enemy_spawns.size()
	for step: int in count:
		var index: int = (_next_enemy_spawn + step) % count
		var place: Vector2i = _stage.enemy_spawns[index] * Field.HALF_TILE
		if not TankMotion.is_taken(place, tanks):
			add_enemy(Stage.ENEMY_SYMBOLS.find(_stage.enemies[_arrived_enemies]) as Tank.EnemyType, place)
			_arrived_enemies += 1
			_arrival_left = _balance.enemy_interval
			_next_enemy_spawn = (index + 1) % count
			return


# Defeat comes first: it wins over a victory in the same tick.
func _check_outcome() -> void:
	if not field.base_alive or players.all(func(player: Player) -> bool: return player.lives == 0):
		state = State.GAME_OVER
		_emit(GameEvent.Type.GAME_OVER)
	elif enemies_left() == 0:
		state = State.WON
		_emit(GameEvent.Type.STAGE_WON)


func _count_enemies() -> int:
	var count: int = 0
	for tank: Tank in tanks:
		if tank.team == Tank.Team.ENEMY:
			count += 1
	return count


func _emit(
	type: GameEvent.Type, position: Vector2i = Vector2i.ZERO, tank_id: int = -1,
	surface: GameEvent.Surface = GameEvent.Surface.NONE
) -> void:
	events.append(GameEvent.new(type, position, tank_id, surface))
