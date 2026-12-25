class_name Hud
extends Control
## During the battle: the score of every player and the pause button.

signal pause_chosen

const TAG: PackedScene = preload("res://game/ui/score_tag.tscn")

## Pictures of the tanks in the order of the players. Players beyond the list get the last one.
@export var player_icons: Array[Texture2D]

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
@onready var _pause: Button = $Pause


func _ready() -> void:
	_pause.pressed.connect(pause_chosen.emit)


func refresh(simulation: Simulation) -> void:
	var players: Array[Player] = simulation.players
	if _tags.size() != players.size():
		_make_tags(players.size())
	for index: int in players.size():
		_tags[index].score = players[index].score


## For the outcome: one line per player. A single player needs no number.
static func score(simulation: Simulation, name: String) -> String:
	var lines: PackedStringArray = []
	for index: int in simulation.players.size():
		var title: String = name if simulation.players.size() == 1 else "%s P%d" % [name, index + 1]
		lines.append("%s: %d" % [title, simulation.players[index].score])
	return "\n".join(lines)


func _make_tags(count: int) -> void:
	for tag: ScoreTag in _tags:
		tag.free()
	_tags.clear()
	for index: int in count:
		var tag: ScoreTag = TAG.instantiate()
		_scores.add_child(tag)
		tag.icon = player_icons[mini(index, player_icons.size() - 1)]
		_tags.append(tag)
