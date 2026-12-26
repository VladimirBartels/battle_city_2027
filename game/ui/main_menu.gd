class_name MainMenu
extends MenuWindow
## The first window of the game.

signal play_chosen(with_computer: bool)
signal friend_chosen
signal settings_chosen
signal quit_chosen

@onready var _one_player: Button = $Center/Lines/Plate/Items/OnePlayer
@onready var _with_computer: Button = $Center/Lines/Plate/Items/WithComputer
@onready var _with_friend: Button = $Center/Lines/Plate/Items/WithFriend
@onready var _settings: Button = $Center/Lines/Plate/Items/Row/Settings
@onready var _quit: Button = $Center/Lines/Plate/Items/Row/Quit
@onready var _version: Label = $Version


func _ready() -> void:
	super()
	_one_player.pressed.connect(play_chosen.emit.bind(false))
	_with_computer.pressed.connect(play_chosen.emit.bind(true))
	_with_friend.pressed.connect(friend_chosen.emit)
	_settings.pressed.connect(settings_chosen.emit)
	_quit.pressed.connect(quit_chosen.emit)
	set_platform(OS.get_name())
	_version.text = "v%s" % ProjectSettings.get_setting("application/config/version")


## An iOS app does not close itself. `platform` as in `OS.get_name()`.
func set_platform(platform: String) -> void:
	_quit.visible = platform != "iOS"


func open() -> void:
	_show_with(_one_player)
