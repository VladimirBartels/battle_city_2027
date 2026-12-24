extends Node3D
## Связывает источники команд, симуляцию и представление.

## Не уже 4:3. В пикселях экрана. В project.godot такой настройки нет.
const MIN_WINDOW_SIZE: Vector2i = Vector2i(960, 720)
const RESTART_KEY: Key = KEY_R

@export_file("*.tres") var stage_path: String
@export var balance: Balance

var simulation: Simulation

var _stage: Stage
var _keyboard: KeyboardSource = KeyboardSource.new()
## По одному источнику на игрока, в порядке точек появления.
var _sources: Array[CommandSource] = [_keyboard]
var _restart_requested: bool = false

@onready var _view: GameView = $View
@onready var _game_over: CanvasLayer = $GameOver


func _ready() -> void:
	get_window().min_size = MIN_WINDOW_SIZE
	var loader: StageLoader = StageLoader.new()
	_stage = loader.load_stage(stage_path)
	if _stage == null:
		push_error("Карта %s отклонена: %s" % [stage_path, "; ".join(loader.problems)])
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
	var commands: Dictionary[int, TankCommand] = {}
	for index: int in _sources.size():
		# Игроки создаются первыми, поэтому номер источника совпадает с Tank.id.
		commands[index] = _sources[index].next_command()
	simulation.tick(commands)
	_view.refresh()
	_game_over.visible = simulation.state == Simulation.State.GAME_OVER


func _start() -> void:
	simulation = Simulation.new(_stage, balance, _sources.size())
	_view.show_simulation(simulation)
