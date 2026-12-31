class_name FriendMenu
extends MenuWindow
## "With a friend": the name of the own tank and the choice between creating and joining a game.

signal create_chosen
signal join_chosen
signal back_chosen

## As it was typed, already clean.
var tank_name: String:
	get:
		return TankName.clean(_tank_name.text)

@onready var _tank_name: LineEdit = $Center/Plate/Items/TankName
@onready var _create: Button = $Center/Plate/Items/Create
@onready var _join: Button = $Center/Plate/Items/Join
@onready var _back: Button = $Center/Plate/Items/Back


func _ready() -> void:
	super()
	_tank_name.max_length = TankName.MAX_LENGTH
	# Whenever the field is selected letters go into it, and not to the keys of the menu and of the sound.
	_tank_name.focus_entered.connect(_tank_name.edit)
	_tank_name.text_changed.connect(_on_text_changed)
	_tank_name.text_submitted.connect(func(_text: String) -> void: _create.grab_focus())
	_type_on_screen(_tank_name, _tank_name)
	_create.pressed.connect(create_chosen.emit)
	_join.pressed.connect(join_chosen.emit)
	_back.pressed.connect(back_chosen.emit)


func open(last_name: String) -> void:
	_tank_name.text = last_name
	_tank_name.caret_column = last_name.length()
	# The keyboard of a touch screen would cover the buttons, so it waits for a touch.
	_show_with(_create if not last_name.is_empty() or TouchDevice.is_present else _tank_name)


func _on_text_changed(text: String) -> void:
	var filtered: String = TankName.filter(text)
	if filtered != text:
		var caret: int = _tank_name.caret_column - (text.length() - filtered.length())
		_tank_name.text = filtered
		_tank_name.caret_column = maxi(0, caret)
