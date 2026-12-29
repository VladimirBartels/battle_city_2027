class_name ShiftKeys
extends RefCounted
## Both Shift keys at once. On macOS Godot 4.8 only knows that one of them has changed and whether any of them is down.
## So it reports the release of one as a press while the other one is held, and a tank would fire on forever.

## By `InputEventKey.location`.
var _down: Dictionary[int, bool] = {}


## Turns a wrong press into the release it is. Needs every key event, also those that mean nothing to the game.
func correct(event: InputEventKey) -> void:
	if event.physical_keycode != KEY_SHIFT:
		if not event.shift_pressed:
			_down.clear()
	elif not event.pressed:
		# On macOS none is down any more. Elsewhere the other one may be, but there no press is ever wrong.
		_down.clear()
	elif not event.echo:
		if _down.has(event.location):
			event.pressed = false
			_down.erase(event.location)
		else:
			_down[event.location] = true


## Needed when the window loses focus: key releases do not arrive then.
func forget() -> void:
	_down.clear()
