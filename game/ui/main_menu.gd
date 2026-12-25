class_name MainMenu
extends MenuWindow
## The first window of the game.

signal play_chosen(with_computer: bool)
signal quit_chosen

@onready var _one_player: Button = $Center/Lines/Plate/Items/OnePlayer
@onready var _with_computer: Button = $Center/Lines/Plate/Items/WithComputer
@onready var _volumes: VolumeSliders = $Center/Lines/Plate/Items/Volumes
@onready var _quit: Button = $Center/Lines/Plate/Items/Quit


func _ready() -> void:
	super()
	_one_player.pressed.connect(play_chosen.emit.bind(false))
	_with_computer.pressed.connect(play_chosen.emit.bind(true))
	_quit.pressed.connect(quit_chosen.emit)
	set_platform(OS.get_name())


## An iOS app does not close itself. `platform` as in `OS.get_name()`.
func set_platform(platform: String) -> void:
	_quit.visible = platform != "iOS"


func open(settings: GameSettings) -> void:
	_volumes.show_settings(settings)
	_show_with(_one_player)
