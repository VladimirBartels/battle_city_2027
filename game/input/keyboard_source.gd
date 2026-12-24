class_name KeyboardSource
extends CommandSource
## Клавиатура: стрелки или WASD, пробел. Клавиши берутся по месту, поэтому раскладка не важна.

const DIRECTION_KEYS: Dictionary[Key, int] = {
	KEY_UP: Direction.UP, KEY_W: Direction.UP,
	KEY_RIGHT: Direction.RIGHT, KEY_D: Direction.RIGHT,
	KEY_DOWN: Direction.DOWN, KEY_S: Direction.DOWN,
	KEY_LEFT: Direction.LEFT, KEY_A: Direction.LEFT,
}
const FIRE_KEY: Key = KEY_SPACE

# Зажатые клавиши направлений в порядке нажатия.
var _held: Array[Key] = []
var _fire_held: bool = false
# Нажатие короче тика тоже должно дать выстрел.
var _fire_tapped: bool = false


func handle_event(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or key_event.echo:
		return
	var key: Key = key_event.physical_keycode
	if key == FIRE_KEY:
		_fire_held = key_event.pressed
		_fire_tapped = _fire_tapped or key_event.pressed
	elif DIRECTION_KEYS.has(key):
		_held.erase(key)
		if key_event.pressed:
			_held.append(key)


## Нужен при потере фокуса окном: отпускание клавиш тогда не приходит.
func release_all() -> void:
	_held.clear()
	_fire_held = false
	_fire_tapped = false


func next_command() -> TankCommand:
	var direction: int = Direction.NONE if _held.is_empty() else DIRECTION_KEYS[_held.back()]
	var command: TankCommand = TankCommand.new(direction, _fire_held or _fire_tapped)
	_fire_tapped = false
	return command
