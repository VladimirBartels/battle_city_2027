class_name SettingsWindow
extends MenuWindow
## What the player can set, opened from the main menu: the volumes, the level of difficulty and the length of a
## game, one row each, and the way to the `ControlsWindow`. On a touch device the steering takes the place of the keys.

signal controls_chosen
signal back_chosen

@onready var _sounds: HSlider = $Center/Plate/Items/Sounds/Slider
@onready var _music: HSlider = $Center/Plate/Items/Music/Slider
@onready var _level: HSlider = $Center/Plate/Items/Level/Slider
@onready var _length: HSlider = $Center/Plate/Items/Length/Slider
@onready var _steering: HSlider = $Center/Plate/Items/Steering/Slider
@onready var _sounds_value: Label = $Center/Plate/Items/Sounds/Value
@onready var _music_value: Label = $Center/Plate/Items/Music/Value
@onready var _level_value: Label = $Center/Plate/Items/Level/Value
@onready var _length_value: Label = $Center/Plate/Items/Length/Value
@onready var _steering_value: Label = $Center/Plate/Items/Steering/Value
@onready var _controls: Button = $Center/Plate/Items/Controls
@onready var _back: Button = $Center/Plate/Items/Back

var _settings: GameSettings


func _ready() -> void:
	super()
	_sounds.max_value = GameSettings.MAX_VOLUME
	_music.max_value = GameSettings.MAX_VOLUME
	_level.max_value = Difficulty.Level.size() - 1
	_length.max_value = Campaign.LENGTHS.size() - 1
	_steering.max_value = TouchSource.Steering.size() - 1
	for slider: HSlider in [_sounds, _music, _level, _length, _steering]:
		slider.value_changed.connect(_on_value_changed)
	($Center/Plate/Items/Steering as Control).visible = TouchDevice.is_present
	_controls.visible = not TouchDevice.is_present
	_controls.pressed.connect(controls_chosen.emit)
	_back.pressed.connect(back_chosen.emit)


func open(settings: GameSettings) -> void:
	_settings = settings
	_sounds.set_value_no_signal(settings.sounds)
	_music.set_value_no_signal(settings.music)
	_level.set_value_no_signal(settings.level)
	_length.set_value_no_signal(Campaign.LENGTHS.find(settings.game_length))
	_steering.set_value_no_signal(settings.steering)
	_show_values()
	_show_with(_sounds)


## Back from the `ControlsWindow`. Everything is still as it was.
func reopen() -> void:
	_show_with(_controls)


func _on_value_changed(_value: float) -> void:
	_settings.sounds = roundi(_sounds.value)
	_settings.music = roundi(_music.value)
	_settings.level = roundi(_level.value) as Difficulty.Level
	_settings.game_length = Campaign.LENGTHS[roundi(_length.value)]
	_settings.steering = roundi(_steering.value) as TouchSource.Steering
	_show_values()


func _show_values() -> void:
	_sounds_value.text = str(_settings.sounds)
	_music_value.text = str(_settings.music)
	_level_value.text = Difficulty.TITLES[_settings.level]
	_length_value.text = "%d stages" % _settings.game_length
	_steering_value.text = TouchSource.TITLES[_settings.steering]
