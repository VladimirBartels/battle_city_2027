extends Node3D
## Connects command sources, the simulation, the view and the sound.

const RESTART_KEY: Key = KEY_R
const MUTE_KEY: Key = KEY_M
## Enough for the audio thread to let go of stopped sounds.
const EXIT_DELAY_MSEC: int = 100

@export_file("*.tres") var stage_path: String
@export var balance: Balance

var simulation: Simulation
## New for every battle. The same seed and input give the same battle.
var battle_seed: int

var _stage: Stage
var _keyboard: KeyboardSource = KeyboardSource.new()
## One source per player, in spawn point order.
var _sources: Array[CommandSource] = [_keyboard]
var _commands: BattleCommands
var _restart_requested: bool = false

@onready var _view: GameView = $View
@onready var _audio: GameAudio = $Audio
@onready var _hud: Hud = $Hud
@onready var _outcome: Outcome = $Outcome
@onready var _notice: Notice = $Notice


func _ready() -> void:
	WindowLayout.apply(get_window())
	var loader: StageLoader = StageLoader.new()
	_stage = loader.load_stage(stage_path)
	if _stage == null:
		push_error("Stage %s rejected: %s" % [stage_path, "; ".join(loader.problems)])
		set_physics_process(false)
		return
	_start()


# This scene goes only when the game ends. Godot reports sounds that still play at that moment as leaks.
func _exit_tree() -> void:
	_audio.stop()
	OS.delay_msec(EXIT_DELAY_MSEC)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_keyboard.release_all()


func _unhandled_input(event: InputEvent) -> void:
	_keyboard.handle_event(event)
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.physical_keycode == RESTART_KEY:
		_restart_requested = true
	elif key_event.physical_keycode == MUTE_KEY:
		_audio.is_muted = not _audio.is_muted
		_notice.show_text("Sound off" if _audio.is_muted else "Sound on")


func _physics_process(_delta: float) -> void:
	if _restart_requested:
		_restart_requested = false
		_start()
	simulation.tick(_commands.next_commands())
	_view.refresh()
	_audio.refresh()
	_hud.refresh(simulation)
	_outcome.refresh(simulation)


func _start() -> void:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.randomize()
	battle_seed = generator.seed
	var bonus_generator: RandomNumberGenerator = RandomNumberGenerator.new()
	bonus_generator.seed = battle_seed + 1
	simulation = Simulation.new(_stage, balance, bonus_generator, _sources.size())
	_commands = BattleCommands.new(simulation, _sources, balance.enemy_behavior, generator)
	_view.show_simulation(simulation)
	var sound_generator: RandomNumberGenerator = RandomNumberGenerator.new()
	sound_generator.seed = battle_seed + 2
	_audio.show_simulation(simulation, sound_generator)
