class_name Outcome
extends MenuWindow
## The end of a stage: victory or defeat with the reason and the score, a lost life of the base.
## The victory on the last stage has a `Ceremony` instead.

signal next_stage_chosen
signal stage_again_chosen
signal play_again_chosen
signal main_menu_chosen

## Who plays, in the order of the players, unless `open` is told otherwise.
const NAMES: Array[String] = ["Player 1", "Computer"]
## Of two players at this computer.
const SHARED_NAMES: Array[String] = ["Player 1", "Player 2"]
## The flag of a lost life of the base is only a shadow.
const LOST_FLAG: Color = Color(0.0, 0.0, 0.0, 0.18)

@onready var _title: Label = $Center/Plate/Items/Title
@onready var _stage: Label = $Center/Plate/Items/Stage
@onready var _reason: Label = $Center/Plate/Items/Reason
@onready var _flags: HBoxContainer = $Center/Plate/Items/Score/Flags
@onready var _score: Label = $Center/Plate/Items/Score
@onready var _next_stage: Button = $Center/Plate/Items/NextStage
@onready var _stage_again: Button = $Center/Plate/Items/StageAgain
@onready var _play_again: Button = $Center/Plate/Items/PlayAgain
@onready var _main_menu: ConfirmButton = $Center/Plate/Items/MainMenu
## A player who is still shooting must not skip the result.
@onready var _delay: Timer = $Delay


func _ready() -> void:
	super()
	_next_stage.pressed.connect(next_stage_chosen.emit)
	_stage_again.pressed.connect(stage_again_chosen.emit)
	_play_again.pressed.connect(play_again_chosen.emit)
	_main_menu.confirmed.connect(main_menu_chosen.emit)
	_delay.timeout.connect(_set_enabled.bind(true))


# The fire key presses nothing here, however late: a player who is still shooting must not skip the result. The built-in
# action of the buttons compares the character, the tank the place of the key. The other fire keys never press a button,
# and `ShiftKeys` needs every event of the Shift.
func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not is_visible_in_tree():
		return
	if key_event.physical_keycode == KEY_SPACE or key_event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()


## `simulation` has ended.
func open(simulation: Simulation, stage_number: int, names: Array[String] = NAMES) -> void:
	var is_won: bool = simulation.state == Simulation.State.WON
	var is_stage_again: bool = simulation.state == Simulation.State.BASE_LOST
	_stage.text = "Stage %d" % stage_number
	_score.text = _scores(simulation.players, names.map(ShortName.fit.bind(_score)))
	if is_won:
		_title.text = "Victory"
		_reason.text = "All enemies destroyed"
	elif is_stage_again:
		_title.text = "Base destroyed"
		_reason.text = "No tanks left to defend it"
		# The points of this stage are gone, so there is no score to show.
		_score.text = "Lives of the base left: %d" % simulation.base_lives
	else:
		_title.text = "Defeat"
		_reason.text = "No lives left" if simulation.are_all_out() else "Base destroyed"
	_reason.visible = not is_stage_again or simulation.are_all_out()
	_flags.visible = is_stage_again
	# Room for the flags above the text.
	_score.custom_minimum_size.y = 122.0 if is_stage_again else 0.0
	for index: int in _flags.get_child_count():
		(_flags.get_child(index) as TextureRect).self_modulate = Color.WHITE if index < simulation.base_lives else LOST_FLAG
	var next: Button = _next_stage if is_won else _stage_again if is_stage_again else _play_again
	for button: Button in [_next_stage, _stage_again, _play_again]:
		button.visible = button == next
	_main_menu.asks = next != _play_again
	_set_enabled(false)
	_delay.start()
	_show_with(next)


# A single player needs no name.
static func _scores(players: Array[Player], names: Array) -> String:
	if players.size() == 1:
		return "Score: %d" % players[0].score
	var lines: PackedStringArray = []
	for index: int in players.size():
		lines.append("%s: %d" % [names[index], players[index].score])
	return "\n".join(lines)


func _set_enabled(is_enabled: bool) -> void:
	for button: Button in [_next_stage, _stage_again, _play_again, _main_menu]:
		enable(button, is_enabled)
