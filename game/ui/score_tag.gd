class_name ScoreTag
extends PanelContainer
## The score of one player with a small picture of the tank.

var score: int = 0:
	set(value):
		if value != score:
			score = value
			_number.text = str(score)
var icon: Texture2D:
	set(value):
		_icon.texture = value

@onready var _icon: TextureRect = $Items/Icon
@onready var _number: Label = $Items/Number
