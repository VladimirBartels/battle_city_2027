class_name GameAudio
extends Node
## Plays the sounds of a battle from the events and the state of the simulation. Delays and fades are counted in ticks.
## Also the menu theme and the sounds of the pause.

const VICTORY_DELAY: float = 0.5
## Also of a lost life of the base.
const DEFEAT_DELAY: float = 1.2
## When the ceremony is skipped, so that the fireworks do not end with a click.
const FIREWORKS_FADE: float = 0.2
## After the sound of the bonus that gives the life.
const LIFE_DELAY: float = 0.35
## A grenade destroys all enemies in one tick. Two explosions stand for all of them.
const SECOND_EXPLOSION_DELAY: float = 0.08
const SECOND_EXPLOSION_DB: float = -4.0
## Of an enemy with fast bullets.
const FAST_SHOT_PITCH: float = 1.15
## Ticks left when a warning sounds.
const FREEZE_WARNING: int = 60
const WALL_WARNINGS: Array[int] = [180, 120, 60]
## By the number of enemies in one loop, the last value is also for more of them.
const ENEMY_ENGINE_DB: Array[float] = [0.0, 2.0, 3.0]

@export var sounds: SoundSet

## The whole game, music included. Kept by the audio server, so it outlives a battle and the scene.
var is_muted: bool:
	get:
		return AudioServer.is_bus_mute(0)
	set(value):
		AudioServer.set_bus_mute(0, value)

## In a game with a friend the battle goes on without focus, and so do its sounds.
var plays_without_focus: bool = false:
	set(value):
		plays_without_focus = value
		_update_pause()
## Holds everything like a pause, but without its sounds: while the friend's commands are missing.
var is_held: bool = false:
	set(value):
		if is_held != value:
			is_held = value
			_update_pause()

var _simulation: Simulation
## A victory on it wins the whole game.
var _is_last_stage: bool = false
var _effects: EffectVoices = EffectVoices.new()
var _music: AudioStreamPlayer = AudioStreamPlayer.new()
## Of the ceremony. They start together with its music and wait together with it.
var _fireworks: AudioStreamPlayer = AudioStreamPlayer.new()
## Change of their volume per tick, 0 without a fade.
var _fireworks_step: float = 0.0
## Not part of the battle, so a pause does not stop it.
var _interface: AudioStreamPlayer = AudioStreamPlayer.new()
## By index in `Simulation.players`.
var _idle_engines: Array[EngineLoop] = []
var _drive_engines: Array[EngineLoop] = []
## One per sound, however many tanks it stands for.
var _enemy_engines: Dictionary[AudioStream, EngineLoop] = {}
var _delayed: Array[Delayed] = []
var _has_focus: bool = true
var _is_paused: bool = false
# State in the previous tick, slides by player.
var _slides: PackedInt32Array = []
var _freeze_left: int = 0
var _players_freeze_left: int = 0
var _wall_left: int = 0


func _init() -> void:
	_music.bus = &"Music"
	add_child(_music)
	_fireworks.bus = &"SFX"
	add_child(_fireworks)
	_interface.bus = &"UI"
	add_child(_interface)
	add_child(_effects)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_has_focus = false
		_update_pause()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_has_focus = true
		_update_pause()


## From 0 to `GameSettings.MAX_VOLUME`.
func set_volumes(sounds_volume: int, music_volume: int) -> void:
	_set_volume(&"SFX", sounds_volume)
	_set_volume(&"UI", sounds_volume)
	_set_volume(&"Music", music_volume)


## Instead of a battle.
func show_menu() -> void:
	stop()
	_play_music(sounds.menu)


## The whole battle waits, `refresh` is not called meanwhile.
func pause() -> void:
	_is_paused = true
	_update_pause()
	_interface.stream = sounds.pause
	_interface.play()


func resume() -> void:
	_is_paused = false
	_update_pause()
	_interface.stream = sounds.resume
	_interface.play()


## Silences everything and starts from scratch: for every new battle. `generator` chooses between variants
## of a sound: it must not be shared with the simulation or the enemies.
## `is_last_stage`: a victory wins the whole game and begins the ceremony.
func show_simulation(simulation: Simulation, generator: RandomNumberGenerator, is_last_stage: bool = false) -> void:
	stop()
	_simulation = simulation
	_is_last_stage = is_last_stage
	_effects.generator = generator
	for engine: EngineLoop in _engines():
		engine.free()
	_idle_engines.clear()
	_drive_engines.clear()
	_enemy_engines.clear()
	for player: Player in simulation.players:
		_idle_engines.append(_add_engine(sounds.engine_player_idle))
		_drive_engines.append(_add_engine(sounds.engine_player_drive))
	for stream: AudioStream in [sounds.engine_enemy, sounds.engine_enemy_fast, sounds.engine_enemy_armored]:
		if not _enemy_engines.has(stream):
			_enemy_engines[stream] = _add_engine(stream)
	_update_pause()
	_slides.resize(simulation.players.size())
	_slides.fill(0)
	_freeze_left = 0
	_players_freeze_left = 0
	_wall_left = 0
	# Only the intro. The engines start with the first tick.
	_play_events()


## Everything at once, delayed sounds included. Ends a pause.
func stop() -> void:
	_is_paused = false
	is_held = false
	_delayed.clear()
	_music.stop()
	_fireworks.stop()
	_interface.stop()
	_effects.stop()
	for engine: EngineLoop in _engines():
		engine.stop()


## The ceremony is skipped: its music goes on without the fireworks.
func fade_out_fireworks() -> void:
	_fireworks_step = _fireworks.volume_linear / to_ticks(FIREWORKS_FADE)


## Called once after every simulation tick.
func refresh() -> void:
	_effects.advance()
	_fade_fireworks()
	_play_delayed()
	_play_events()
	_play_warnings()
	_update_slides()
	_update_engines()


static func to_ticks(seconds: float) -> int:
	return roundi(seconds * Engine.physics_ticks_per_second)


func _play_events() -> void:
	var is_start: bool = _has_event(GameEvent.Type.STAGE_STARTED)
	var enemy_explosions: int = 0
	for event: GameEvent in _simulation.events:
		var is_enemy: bool = event.team == Tank.Team.ENEMY
		match event.type:
			GameEvent.Type.STAGE_STARTED:
				_play_music(sounds.stage_start)
			GameEvent.Type.STAGE_WON:
				if _is_last_stage:
					_play_ceremony()
				else:
					_delay(VICTORY_DELAY, _play_music.bind(sounds.victory))
			GameEvent.Type.GAME_OVER:
				_delay(DEFEAT_DELAY, _play_music.bind(sounds.defeat))
			GameEvent.Type.STAGE_LOST:
				_delay(DEFEAT_DELAY, _play_music.bind(sounds.base_lost))
			GameEvent.Type.TANK_SPAWNED:
				if is_enemy:
					_effects.play(sounds.enemy_spawn)
				elif not is_start:
					_effects.play(sounds.player_spawn)
			GameEvent.Type.SHOT_FIRED:
				_play_shot(event)
			GameEvent.Type.BULLET_HIT:
				_play_hit(event)
			GameEvent.Type.TANK_HIT:
				_effects.play(sounds.hit_armor)
			GameEvent.Type.TANK_STOPPED:
				# The clank of a bullet without effect. The engine falls silent as well.
				_effects.play(sounds.hit_steel)
			GameEvent.Type.TANK_DESTROYED:
				if is_enemy:
					enemy_explosions += 1
				else:
					_effects.play(sounds.explosion_player)
			GameEvent.Type.BASE_DESTROYED:
				_effects.play(sounds.explosion_base)
			GameEvent.Type.BONUS_SPAWNED:
				_effects.play(sounds.bonus_spawn)
			GameEvent.Type.BONUS_TAKEN:
				if is_enemy:
					_effects.play(sounds.bonus_lost)
				else:
					_effects.play(sounds.bonus_taken)
					_effects.play(sounds.bonus(event.bonus.type))
			GameEvent.Type.LIFE_GAINED:
				if _has_taken(Bonus.Type.TANK):
					_delay(LIFE_DELAY, _effects.play.bind(sounds.life_gained))
				else:
					_effects.play(sounds.life_gained)
			GameEvent.Type.LIFE_TAKEN:
				_effects.play(sounds.life_taken)
	_play_enemy_explosions(enemy_explosions)


func _play_shot(event: GameEvent) -> void:
	if event.team == Tank.Team.PLAYER:
		_effects.play(sounds.shot_player if event.stars == 0 else sounds.shot_player_fast, event.tank_id)
	else:
		_effects.play(sounds.shot_enemy, -1, FAST_SHOT_PITCH if event.stars > 0 else 1.0)


# The base and a damaged or destroyed tank have events of their own.
func _play_hit(event: GameEvent) -> void:
	match event.surface:
		GameEvent.Surface.BRICK:
			_effects.play(sounds.hit_brick)
		GameEvent.Surface.STEEL:
			_effects.play(sounds.hit_steel)
		GameEvent.Surface.BORDER:
			_effects.play(sounds.hit_border)
		GameEvent.Surface.BULLET:
			_effects.play(sounds.hit_bullets)
		GameEvent.Surface.TANK:
			if event.hit_protection:
				_effects.play(sounds.hit_protection)


func _play_enemy_explosions(count: int) -> void:
	if count > 1 and _has_taken(Bonus.Type.GRENADE):
		_effects.play(sounds.explosion_enemy)
		_delay(SECOND_EXPLOSION_DELAY, _effects.play.bind(sounds.explosion_enemy, -1, 1.0, SECOND_EXPLOSION_DB))
		return
	for index: int in count:
		_effects.play(sounds.explosion_enemy)


# Only while the time runs down: a new bonus may set it to any value.
func _play_warnings() -> void:
	var freeze_left: int = _simulation.freeze_left
	if freeze_left == FREEZE_WARNING and freeze_left < _freeze_left:
		_effects.play(sounds.freeze_end)
	_freeze_left = freeze_left
	var players_freeze_left: int = _simulation.players_freeze_left
	if players_freeze_left == FREEZE_WARNING and players_freeze_left < _players_freeze_left:
		_effects.play(sounds.freeze_end)
	_players_freeze_left = players_freeze_left
	# At most one of them is running.
	var wall_left: int = _simulation.steel_wall_left + _simulation.open_wall_left
	if WALL_WARNINGS.has(wall_left) and wall_left < _wall_left:
		_effects.play(sounds.wall_warning)
	_wall_left = wall_left


func _update_slides() -> void:
	for index: int in _slides.size():
		var tank: Tank = _simulation.players[index].tank
		var left: int = tank.slide_left if tank != null and not _simulation.is_held(tank) else 0
		if left > _slides[index]:
			_effects.play(sounds.ice_slide, index)
		elif left == 0 and _slides[index] > (tank.speed if tank != null else 0):
			# There was more than one tick to go. After a full slide the sound ends by itself.
			_effects.fade_out(sounds.ice_slide, index)
		_slides[index] = left


func _update_engines() -> void:
	var is_playing: bool = _simulation.state == Simulation.State.PLAYING
	for index: int in _simulation.players.size():
		var tank: Tank = _simulation.players[index].tank
		var is_running: bool = is_playing and tank != null and not _simulation.is_held(tank)
		_idle_engines[index].advance(1.0 if is_running and not tank.is_driving else 0.0)
		_drive_engines[index].advance(1.0 if is_running and tank.is_driving else 0.0)
	var counts: Dictionary[AudioStream, int] = {}
	for tank: Tank in _simulation.tanks:
		if is_playing and tank.team == Tank.Team.ENEMY and not _simulation.is_held(tank):
			var stream: AudioStream = sounds.enemy_engine(tank.enemy_type)
			counts[stream] = counts.get(stream, 0) + 1
	for stream: AudioStream in _enemy_engines:
		var count: int = counts.get(stream, 0)
		_enemy_engines[stream].advance(db_to_linear(ENEMY_ENGINE_DB[mini(count, ENEMY_ENGINE_DB.size()) - 1]) if count > 0 else 0.0)


func _engines() -> Array[EngineLoop]:
	return _idle_engines + _drive_engines + _enemy_engines.values()


func _add_engine(stream: AudioStream) -> EngineLoop:
	var engine: EngineLoop = EngineLoop.new(stream)
	add_child(engine)
	engine.play()
	return engine


func _play_music(stream: AudioStream) -> void:
	_music.stream = stream
	_music.play()
	_update_pause()


# In this very tick, in which its picture begins as well.
func _play_ceremony() -> void:
	_fireworks.stream = sounds.ceremony_fireworks
	_fireworks.volume_linear = 1.0
	_fireworks_step = 0.0
	_fireworks.play()
	_play_music(sounds.campaign_won)


func _fade_fireworks() -> void:
	if _fireworks_step > 0.0:
		_fireworks.volume_linear = move_toward(_fireworks.volume_linear, 0.0, _fireworks_step)
		if is_zero_approx(_fireworks.volume_linear):
			_fireworks_step = 0.0
			_fireworks.stop()


# Without focus the engines, the music and the fireworks wait, during a pause the effects as well. A player that is
# started later has to be paused again.
func _update_pause() -> void:
	var is_stopped: bool = _is_paused or is_held
	var is_waiting: bool = is_stopped or not (_has_focus or plays_without_focus)
	_music.stream_paused = is_waiting
	_fireworks.stream_paused = is_waiting
	for engine: EngineLoop in _engines():
		engine.stream_paused = is_waiting
	_effects.set_paused(is_stopped)


# Sounds are about twice as loud with 10 dB more, so twice the number is heard as twice as loud.
static func _set_volume(bus: StringName, volume: int) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, volume == 0)
	if volume > 0:
		AudioServer.set_bus_volume_db(index, 10.0 * log(float(volume) / GameSettings.MAX_VOLUME) / log(2.0))


func _delay(seconds: float, action: Callable) -> void:
	_delayed.append(Delayed.new(to_ticks(seconds), action))


func _play_delayed() -> void:
	for delayed: Delayed in _delayed.duplicate():
		delayed.ticks_left -= 1
		if delayed.ticks_left == 0:
			_delayed.erase(delayed)
			delayed.action.call()


func _has_event(type: GameEvent.Type) -> bool:
	return _simulation.events.any(func(event: GameEvent) -> bool: return event.type == type)


# By a player.
func _has_taken(type: Bonus.Type) -> bool:
	return _simulation.events.any(func(event: GameEvent) -> bool:
		return event.type == GameEvent.Type.BONUS_TAKEN and event.team == Tank.Team.PLAYER and event.bonus.type == type)


class Delayed:
	var ticks_left: int
	var action: Callable


	func _init(p_ticks_left: int, p_action: Callable) -> void:
		ticks_left = p_ticks_left
		action = p_action
