class_name Hud
extends CanvasLayer
## Numbers during the battle: lives of every player and enemies left.

@onready var _lives: Label = $Lives
@onready var _enemies: Label = $Enemies


func refresh(simulation: Simulation) -> void:
	var lines: PackedStringArray = []
	for index: int in simulation.players.size():
		var title: String = "Lives" if simulation.players.size() == 1 else "Lives P%d" % (index + 1)
		lines.append("%s: %d" % [title, simulation.players[index].lives])
	_lives.text = "\n".join(lines)
	_enemies.text = "Enemies: %d" % simulation.enemies_left()
