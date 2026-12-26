class_name SettingsWindow
extends MenuWindow
## What the player can set, opened from the main menu.

signal back_chosen

@onready var _volumes: VolumeSliders = $Center/Plate/Items/Volumes
@onready var _back: Button = $Center/Plate/Items/Back


func _ready() -> void:
	super()
	_back.pressed.connect(back_chosen.emit)


func open(settings: GameSettings) -> void:
	_volumes.show_settings(settings)
	_show_with(_volumes.get_node("Sounds/Slider") as Control)
