class_name VolumeSliders
extends VBoxContainer
## The volumes of sounds and of music, one row each.

@onready var _sounds: HSlider = $Sounds/Slider
@onready var _music: HSlider = $Music/Slider
@onready var _sounds_value: Label = $Sounds/Value
@onready var _music_value: Label = $Music/Value

var _settings: GameSettings


func _ready() -> void:
	for slider: HSlider in [_sounds, _music]:
		slider.max_value = GameSettings.MAX_VOLUME
		slider.value_changed.connect(_on_value_changed)


## Another window may have changed the values since the last time.
func show_settings(settings: GameSettings) -> void:
	_settings = settings
	_sounds.set_value_no_signal(settings.sounds)
	_music.set_value_no_signal(settings.music)
	_show_values()


func _on_value_changed(_value: float) -> void:
	_settings.sounds = roundi(_sounds.value)
	_settings.music = roundi(_music.value)
	_show_values()


func _show_values() -> void:
	_sounds_value.text = str(_settings.sounds)
	_music_value.text = str(_settings.music)
