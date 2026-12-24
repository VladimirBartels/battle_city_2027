extends Node3D
## Connects command sources, the simulation and the view.

const RESTART_KEY: Key = KEY_R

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
@onready var _hud: Hud = $Hud
@onready var _outcome: Outcome = $Outcome


func _ready() -> void:
	WindowLayout.apply(get_window())
	var loader: StageLoader = StageLoader.new()
	_stage = loader.load_stage(stage_path)
	if _stage == null:
		push_error("Stage %s rejected: %s" % [stage_path, "; ".join(loader.problems)])
		set_physics_process(false)
		return
	_start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_keyboard.release_all()


func _unhandled_input(event: InputEvent) -> void:
	_keyboard.handle_event(event)
	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.physical_keycode == RESTART_KEY:
		_restart_requested = true


func _physics_process(_delta: float) -> void:
	if _restart_requested:
		_restart_requested = false
		_start()
	simulation.tick(_commands.next_commands())
	_view.refresh()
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
