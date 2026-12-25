class_name PauseMenu
extends MenuWindow
## Window over a battle that stands still.

signal continue_chosen
signal restart_chosen
signal main_menu_chosen

@onready var _continue: Button = $Center/Plate/Items/Continue
@onready var _restart: Button = $Center/Plate/Items/Restart
@onready var _volumes: VolumeSliders = $Center/Plate/Items/Volumes
@onready var _main_menu: Button = $Center/Plate/Items/MainMenu


func _ready() -> void:
	super()
	_continue.pressed.connect(continue_chosen.emit)
	_restart.pressed.connect(restart_chosen.emit)
	_main_menu.pressed.connect(main_menu_chosen.emit)


func open(settings: GameSettings) -> void:
	_volumes.show_settings(settings)
	_show_with(_continue)
