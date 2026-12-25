class_name Outcome
extends MenuWindow
## Victory or defeat with the reason and the score.

signal play_again_chosen
signal main_menu_chosen

@onready var _title: Label = $Center/Plate/Items/Title
@onready var _reason: Label = $Center/Plate/Items/Reason
@onready var _score: Label = $Center/Plate/Items/Score
@onready var _play_again: Button = $Center/Plate/Items/PlayAgain
@onready var _main_menu: Button = $Center/Plate/Items/MainMenu
## A player who is still shooting must not skip the result.
@onready var _delay: Timer = $Delay


func _ready() -> void:
	super()
	_play_again.pressed.connect(play_again_chosen.emit)
	_main_menu.pressed.connect(main_menu_chosen.emit)
	_delay.timeout.connect(_set_enabled.bind(true))


## `simulation` has ended.
func open(simulation: Simulation) -> void:
	_score.text = Hud.score(simulation)
	if simulation.state == Simulation.State.WON:
		_title.text = "Victory"
		_reason.text = "All enemies destroyed"
	else:
		_title.text = "Defeat"
		_reason.text = "No lives left" if simulation.field.base_alive else "Base destroyed"
	_set_enabled(false)
	_delay.start()
	_show_with(_play_again)


func _set_enabled(is_enabled: bool) -> void:
	for button: Button in [_play_again, _main_menu]:
		button.disabled = not is_enabled
		if is_enabled:
			# A disabled button still remembers a press, and its release would count now. Disabling it anew forgets that.
			button.disabled = true
			button.disabled = false
