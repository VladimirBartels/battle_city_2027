class_name ScoreTag
extends PanelContainer
## The score of one player with a small picture of the tank, in a game with a friend also with its name.

## Two tags with the longest names fit between the number of the stage and the pause button in the narrowest window.
const MAX_NAME_WIDTH: float = 252.0

var score: int = 0:
	set(value):
		if value != score:
			score = value
			_number.text = str(score)
## Hidden when empty.
var tank_name: String = "":
	set(value):
		if value != tank_name:
			tank_name = value
			_name.text = value
			_name.visible = not value.is_empty()
			var font: Font = _name.get_theme_font(&"font")
			var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, _name.get_theme_font_size(&"font_size")).x
			# A label with an ellipsis has no width of its own.
			_name.custom_minimum_size.x = minf(ceilf(width) + 1.0, MAX_NAME_WIDTH)
var icon: Texture2D:
	set(value):
		_icon.texture = value

@onready var _icon: TextureRect = $Items/Icon
@onready var _name: Label = $Items/Name
@onready var _number: Label = $Items/Number
