class_name BattleCommands
extends RefCounted
## Collects the commands of a tick: from the given source for every player, from the computer for every enemy.

var _simulation: Simulation
## One source per player, in the order of `Simulation.players`.
var _player_sources: Array[CommandSource]
var _behavior: EnemyBehavior
var _generator: RandomNumberGenerator
## By `Tank.id`.
var _enemy_sources: Dictionary[int, EnemySource] = {}


## The same generator seed and the same player commands give the same battle.
func _init(
	simulation: Simulation, player_sources: Array[CommandSource], behavior: EnemyBehavior,
	generator: RandomNumberGenerator
) -> void:
	_simulation = simulation
	_player_sources = player_sources
	_behavior = behavior
	_generator = generator


## Called exactly once before every simulation tick.
func next_commands() -> Dictionary[int, TankCommand]:
	var commands: Dictionary[int, TankCommand] = {}
	for index: int in _player_sources.size():
		# Asked even without a tank: a shot pressed while waiting must not be fired later.
		var command: TankCommand = _player_sources[index].next_command()
		var tank: Tank = _simulation.players[index].tank
		if tank != null:
			commands[tank.id] = command
	var present: Dictionary[int, bool] = {}
	for tank: Tank in _simulation.tanks:
		present[tank.id] = true
		# A frozen enemy is not asked, so afterwards it goes on exactly where it stopped.
		if tank.team == Tank.Team.ENEMY and not _simulation.is_frozen(tank):
			if not _enemy_sources.has(tank.id):
				_enemy_sources[tank.id] = EnemySource.new(tank, _simulation, _behavior, _generator)
			commands[tank.id] = _enemy_sources[tank.id].next_command()
	for id: int in _enemy_sources.keys():
		if not present.has(id):
			_enemy_sources.erase(id)
	return commands
