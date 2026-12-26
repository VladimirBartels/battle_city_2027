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
		commands[tank.id if tank != null else Simulation.waiting_id(index)] = command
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


## The battle and everything that drives the enemies, as one number of 32 bits. Two copies of a battle on two computers
## compare it. The sources of the players are not in it.
func state_hash() -> int:
	var numbers: PackedInt64Array = _simulation.state_numbers()
	numbers.append(_generator.state)
	# In the order of the tanks: that of a dictionary says nothing about the battle.
	for tank: Tank in _simulation.tanks:
		if _enemy_sources.has(tank.id):
			numbers.append(tank.id)
			numbers.append_array(_enemy_sources[tank.id].state_numbers())
	return hash(numbers)
