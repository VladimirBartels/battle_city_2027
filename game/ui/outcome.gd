class_name Outcome
extends CanvasLayer
## Message about victory or defeat with the reason and the score. Hidden during the battle.

@onready var _title: Label = $Plate/Lines/Title
@onready var _reason: Label = $Plate/Lines/Reason
@onready var _score: Label = $Plate/Lines/Score


func refresh(simulation: Simulation) -> void:
	visible = simulation.state != Simulation.State.PLAYING
	_score.text = Hud.score(simulation)
	if simulation.state == Simulation.State.WON:
		_title.text = "Victory"
		_reason.text = "All enemies destroyed"
	elif simulation.state == Simulation.State.GAME_OVER:
		_title.text = "Defeat"
		_reason.text = "No lives left" if simulation.field.base_alive else "Base destroyed"
