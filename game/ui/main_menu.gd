class_name MainMenu
extends MenuWindow
## The first window of the game.

signal play_chosen
signal quit_chosen

@onready var _play: Button = $Center/Lines/Plate/Items/Play
@onready var _volumes: VolumeSliders = $Center/Lines/Plate/Items/Volumes
@onready var _quit: Button = $Center/Lines/Plate/Items/Quit


func _ready() -> void:
	super()
	_play.pressed.connect(play_chosen.emit)
	_quit.pressed.connect(quit_chosen.emit)
	set_platform(OS.get_name())


## An iOS app does not close itself. `platform` as in `OS.get_name()`.
func set_platform(platform: String) -> void:
	_quit.visible = platform != "iOS"


func open(settings: GameSettings) -> void:
	_volumes.show_settings(settings)
	_show_with(_play)
