class_name Simulation
extends RefCounted
## A game on one stage. One `tick` call = 1/60 s. A new game = a new instance.

enum State { PLAYING, GAME_OVER }

var field: Field
var tanks: Array[Tank] = []
var bullets: Array[Bullet] = []
var state: State = State.PLAYING
## Events of the last tick, or the start events before the first tick.
var events: Array[GameEvent] = []

var _balance: Balance
var _next_tank_id: int = 0
var _next_bullet_id: int = 0


## `stage` must have passed the `StageLoader` check, `player_count` must not exceed the number of player spawn points.
func _init(stage: Stage, balance: Balance, player_count: int = 1) -> void:
	_balance = balance
	field = Field.new(stage)
	_emit(GameEvent.Type.STAGE_STARTED)
	for index: int in player_count:
		add_tank(Tank.Team.PLAYER, stage.player_spawns[index] * Field.HALF_TILE, Direction.UP, balance.player_speed)


func add_tank(team: Tank.Team, position: Vector2i, direction: int, speed: int) -> Tank:
	var tank: Tank = Tank.new(_next_tank_id, team, position, direction, speed)
	_next_tank_id += 1
	tanks.append(tank)
	_emit(GameEvent.Type.TANK_SPAWNED, tank.center(), tank.id)
	return tank


## Commands by `Tank.id`. A tank without a command stands still. Nothing changes after defeat.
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
	if not field.base_alive:
		state = State.GAME_OVER
		_emit(GameEvent.Type.GAME_OVER)


func _fire(tank: Tank) -> void:
	var in_flight: int = 0
	for bullet: Bullet in bullets:
		if bullet.owner_id == tank.id:
			in_flight += 1
	if in_flight >= _balance.bullet_limit[tank.stars]:
		return
	var bullet: Bullet = Bullet.new()
	bullet.id = _next_bullet_id
	_next_bullet_id += 1
	bullet.owner_id = tank.id
	bullet.team = tank.team
	bullet.position = tank.muzzle()
	bullet.direction = tank.direction
	bullet.speed = _balance.bullet_speed[tank.stars]
	bullet.brick_depth = _balance.brick_depth[tank.stars]
	bullet.pierces_steel = _balance.pierces_steel[tank.stars]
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
	if was_base_alive and not field.base_alive:
		_emit(GameEvent.Type.BASE_DESTROYED, field.base_position + Vector2i.ONE * Field.HALF_TILE)


func _emit(
	type: GameEvent.Type, position: Vector2i = Vector2i.ZERO, tank_id: int = -1,
	surface: GameEvent.Surface = GameEvent.Surface.NONE
) -> void:
	events.append(GameEvent.new(type, position, tank_id, surface))
