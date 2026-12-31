class_name Hud
extends Control
## During the battle: the score of every player, the number of the stage, the pause button and a hint for whoever is out.

signal pause_chosen

const TAG: PackedScene = preload("res://game/ui/score_tag.tscn")

## Between two tags. With names they are wide and stand closer together, so that they stay clear of the pause button.
const SEPARATION: int = 56
const NAMED_SEPARATION: int = 24

## On a phone the hints share a narrow column with the touch controls.
const SMALL_HINT_FONT: int = 24

## Pictures of the tanks in the order of the players. Players beyond the list get the last one.
@export var player_icons: Array[Texture2D]

## In the order of the players. Without names, for a player alone, the tags show only the scores.
var names: Array[String] = []:
	set(value):
		names = value
		_scores.add_theme_constant_override(&"separation", SEPARATION if names.is_empty() else NAMED_SEPARATION)

## In `Simulation.players`: who plays at this computer. Only they get a hint.
var own_indices: Array[int] = []
## Of the battle, counted from 1.
var stage_number: int = 1:
	set(value):
		stage_number = value
		_stage.text = "Stage %d" % value

## The button works only while there is something to pause.
var can_pause: bool:
	get:
		return not _pause.disabled
	set(value):
		_pause.disabled = not value
		if value:
			# A disabled button still remembers a press, see `Outcome`.
			_pause.disabled = true
			_pause.disabled = false

## In the order of the players.
var _tags: Array[ScoreTag] = []

@onready var _scores: HBoxContainer = $Scores
@onready var _stage: Label = $Stage
## In the order of the players, each on the side where the tank starts.
@onready var _hints: Array[Label] = [$Hint1, $Hint2]
@onready var _pause: Button = $Pause


func _ready() -> void:
	_pause.pressed.connect(pause_chosen.emit)


## Keeps everything in the `area`, see `SafeArea.fit`. The scores stay above the field, in the center of the view.
## `hint_inset`: from the sides and the lower edge of the area to the hints.
func fit(area: Rect2, view: Vector2, hint_inset: Vector2) -> void:
	SafeArea.fit(self, area, view)
	var shift: float = view.x / 2.0 - area.get_center().x
	_scores.offset_left = shift
	_scores.offset_right = shift
	for index: int in _hints.size():
		var side: float = hint_inset.x if index == 0 else -hint_inset.x
		_hints[index].add_theme_font_size_override(&"font_size", SMALL_HINT_FONT)
		_hints[index].offset_left = side
		_hints[index].offset_right = side
		_hints[index].offset_top = -hint_inset.y
		_hints[index].offset_bottom = -hint_inset.y


func refresh(simulation: Simulation) -> void:
	var players: Array[Player] = simulation.players
	_refresh_hints(simulation)
	if _tags.size() != players.size():
		_make_tags(players.size())
	for index: int in players.size():
		_tags[index].score = players[index].score
		_tags[index].tank_name = names[index] if index < names.size() else ""


func _refresh_hints(simulation: Simulation) -> void:
	for index: int in _hints.size():
		var ticks_left: int = simulation.take_life_left(index) if own_indices.has(index) else -1
		_hints[index].visible = ticks_left >= 0
		if ticks_left > 0:
			_hints[index].text = "Take a life in %d" % ceili(float(ticks_left) / Engine.physics_ticks_per_second)
		elif ticks_left == 0:
			_hints[index].text = "Fire to take a life"


func _make_tags(count: int) -> void:
	for tag: ScoreTag in _tags:
		tag.free()
	_tags.clear()
	for index: int in count:
		var tag: ScoreTag = TAG.instantiate()
		_scores.add_child(tag)
		tag.icon = player_icons[mini(index, player_icons.size() - 1)]
		_tags.append(tag)
