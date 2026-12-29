class_name Ceremony
extends MenuWindow
## The end of the whole campaign, in place of the outcome window: the tanks on a podium, fireworks, then two buttons.
## The picture is a scene of its own with its own camera, light and timeline. ART_DIRECTION.md, "Ceremony", says what it
## offers to the code.

## The player does not want to wait for the end.
signal skipped
signal play_again_chosen
signal main_menu_chosen

## The player who sits here, alone or in a game with a friend.
const YOU: String = "You"
const PLACES: Array[String] = ["First", "Second", "FirstLeft", "FirstRight"]
## A player who is still shooting must not skip it, in seconds of the timeline.
const SKIP_AFTER: float = 1.0
## For so long after the end the buttons do not work: the press may be meant for the skip.
const BUTTON_LOCK_SECONDS: float = 0.5
## The loop after the end.
const CALM: StringName = &"calm"

## From `open` to the end or a skip. There is nothing to choose yet.
var is_running: bool = false
## Whether the buttons are there and work.
var can_choose: bool:
	get:
		return visible and not is_running and not is_locked

## Under the caption: at the lower edge of the screen it would cover the buttons. The frame around it has the shape of
## the one in the scene.
@onready var waiting_sign: WaitingSign = $Frame/Area/WaitingSign
@onready var _scene: Node3D = $Scene
@onready var _interface: Control = $Scene/Interface
@onready var _camera: Camera3D = $Scene/Camera
@onready var _timeline: AnimationPlayer = $Scene/%Timeline
@onready var _caption: Label = $Scene/%Caption
@onready var _play_again: Button = $Scene/%PlayAgain
@onready var _main_menu: Button = $Scene/%MainMenu


func _ready() -> void:
	super()
	_play_again.pressed.connect(play_again_chosen.emit)
	_main_menu.pressed.connect(main_menu_chosen.emit)
	_timeline.animation_finished.connect(_on_animation_finished)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


## `players`: as they are at the end. `names`: in their order, what each of them is called on this computer.
## `own_index`: of the player who sits here, -1 if nobody is "You". `visual_theme` has the tanks.
func open(visual_theme: VisualTheme, players: Array[Player], names: Array[String], own_index: int) -> void:
	var animation: StringName = &"solo"
	var places: Array[String] = ["First"]
	var order: Array[int] = [0]
	_caption.text = "Campaign complete!"
	if players.size() > 1 and players[0].score == players[1].score:
		animation = &"draw"
		places = ["FirstLeft", "FirstRight"]
		order = [0, 1]
		_caption.text = "Draw!"
	elif players.size() > 1:
		animation = &"ranked"
		places = ["First", "Second"]
		var winner: int = 0 if players[0].score > players[1].score else 1
		order = [winner, 1 - winner]
		_caption.text = "You win!" if winner == own_index else "%s wins!" % _fit(names[winner])
	_remove_tanks()
	for rank: int in places.size():
		var player: Player = players[order[rank]]
		var stars: int = player.tank.stars if player.tank != null else 0
		_place(places[rank]).add_child(visual_theme.player_tank(order[rank], stars).instantiate())
		_label(places[rank] + "Name").text = _fit(names[order[rank]])
		_label(places[rank] + "Score").text = str(player.score)
	is_running = true
	show()
	_camera.make_current()
	_timeline.play(animation)
	# Everything in its place before the first picture, whatever the last ceremony has left.
	_timeline.seek(0.0, true)


# Repeats of keys held since the battle do not get here, `Main` stops them.
func _unhandled_input(event: InputEvent) -> void:
	if not is_running or not _is_skip(event) or _timeline.current_animation_position < SKIP_AFTER:
		return
	get_viewport().set_input_as_handled()
	_timeline.seek(_timeline.current_animation_length, true)
	_finish()
	skipped.emit()


static func _is_skip(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	var key_event: InputEventKey = event as InputEventKey
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	if mouse_event != null:
		return mouse_event.button_index == MOUSE_BUTTON_LEFT
	return (
		event is InputEventScreenTouch or event.is_action(&"ui_accept")
		or (key_event != null and key_event.physical_keycode == KEY_ESCAPE)
	)


func _on_animation_finished(_animation: StringName) -> void:
	if is_running:
		_finish()


func _finish() -> void:
	is_running = false
	_timeline.play(CALM)
	_show_with(_play_again)
	lock(BUTTON_LOCK_SECONDS)


# What is inside a 3D scene does not hide with this window.
func _on_visibility_changed() -> void:
	_scene.visible = visible
	_interface.visible = visible
	if not visible:
		is_running = false
		waiting_sign.hide()
		_timeline.stop()
		_remove_tanks()


func _remove_tanks() -> void:
	for place: String in PLACES:
		for tank: Node in _place(place).get_children():
			tank.free()


func _place(place: String) -> Node3D:
	return _scene.get_node("%" + place)


func _label(label: String) -> Label:
	return _scene.get_node("%" + label)


func _fit(text: String) -> String:
	return ShortName.fit(text, _label("FirstName"))
