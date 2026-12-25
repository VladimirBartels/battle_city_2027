class_name PauseMenu
extends MenuWindow
## Window over a battle that stands still.

signal continue_chosen
signal new_game_chosen
signal main_menu_chosen

@onready var _stage: Label = $Center/Plate/Items/Stage
@onready var _continue: Button = $Center/Plate/Items/Continue
@onready var _new_game: ConfirmButton = $Center/Plate/Items/NewGame
@onready var _volumes: VolumeSliders = $Center/Plate/Items/Volumes
@onready var _main_menu: ConfirmButton = $Center/Plate/Items/MainMenu


func _ready() -> void:
	super()
	_continue.pressed.connect(continue_chosen.emit)
	_new_game.confirmed.connect(new_game_chosen.emit)
	_main_menu.confirmed.connect(main_menu_chosen.emit)


func open(settings: GameSettings, stage_number: int) -> void:
	_stage.text = "Stage %d" % stage_number
	_volumes.show_settings(settings)
	_show_with(_continue)
