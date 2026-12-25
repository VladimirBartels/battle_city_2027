class_name Hud
extends Control
## Numbers during the battle: lives and score of every player, enemies left. And the pause button.

signal pause_chosen

## The button works only while there is something to pause. It stays visible, so that the numbers beside it do not move.
var can_pause: bool:
	get:
		return not _pause.disabled
	set(value):
		_pause.disabled = not value

@onready var _lives: Label = $Numbers/Lives
@onready var _score: Label = $Numbers/Score
@onready var _enemies: Label = $Right/Enemies
@onready var _pause: Button = $Right/Pause


func _ready() -> void:
	_pause.pressed.connect(pause_chosen.emit)


func refresh(simulation: Simulation) -> void:
	_lives.text = list(simulation, "Lives", func(player: Player) -> int: return player.lives)
	_score.text = score(simulation)
	_enemies.text = "Enemies: %d" % simulation.enemies_left()


static func score(simulation: Simulation) -> String:
	return list(simulation, "Score", func(player: Player) -> int: return player.score)


## One line per player. A single player needs no number.
static func list(simulation: Simulation, title: String, value: Callable) -> String:
	var lines: PackedStringArray = []
	for index: int in simulation.players.size():
		var player_title: String = title if simulation.players.size() == 1 else "%s P%d" % [title, index + 1]
		lines.append("%s: %d" % [player_title, value.call(simulation.players[index])])
	return "\n".join(lines)
