class_name ShiftKeys
extends RefCounted
## Both Shift keys at once. On macOS Godot 4.8 only knows that one of them has changed and whether any of them is down.
## So it reports the release of one as a press while the other one is held, and a tank would fire on forever.

## By `InputEventKey.location`.
var _down: Dictionary[int, bool] = {}


## Turns a wrong press into the release it is. Needs every key event, also those that mean nothing to the game.
func correct(event: InputEventKey) -> void:
	if event.physical_keycode != KEY_SHIFT:
		# A release may have been lost while the window had no focus.
		if not event.shift_pressed:
			_down.clear()
	elif not event.echo:
		if event.pressed and _down.has(event.location):
			event.pressed = false
		if event.pressed:
			_down[event.location] = true
		else:
			_down.erase(event.location)
