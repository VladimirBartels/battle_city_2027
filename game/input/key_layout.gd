class_name KeyLayout
extends RefCounted
## The keys of one human at the keyboard and what the texts call them. Keys are read by physical position, so the
## language of the keyboard does not matter.

## For two humans at this computer, in the order of the players.
static var SHARED: Array[KeyLayout] = [
	KeyLayout.new(
		{KEY_W: Direction.UP, KEY_D: Direction.RIGHT, KEY_S: Direction.DOWN, KEY_A: Direction.LEFT},
		[KEY_SPACE], "W A S D", "Space"
	),
	# The slash is the key left of the right Shift.
	KeyLayout.new(
		{KEY_UP: Direction.UP, KEY_RIGHT: Direction.RIGHT, KEY_DOWN: Direction.DOWN, KEY_LEFT: Direction.LEFT},
		[KEY_SHIFT, KEY_SLASH], "Arrows", "Right Shift"
	),
]
## For the only human at this computer: the keys of both.
static var ALONE: KeyLayout = KeyLayout.new(
	SHARED[0].directions.merged(SHARED[1].directions), SHARED[0].fire_keys + SHARED[1].fire_keys
)

var directions: Dictionary[Key, int]
## `KEY_SHIFT` is only the right one.
var fire_keys: Array[Key]
var drive_name: String
## Of the first fire key.
var fire_name: String


func _init(
	p_directions: Dictionary[Key, int], p_fire_keys: Array[Key], p_drive_name: String = "", p_fire_name: String = ""
) -> void:
	directions = p_directions
	fire_keys = p_fire_keys
	drive_name = p_drive_name
	fire_name = p_fire_name


func is_fire(event: InputEventKey) -> bool:
	if event.physical_keycode == KEY_SHIFT and event.location != KEY_LOCATION_RIGHT:
		return false
	return fire_keys.has(event.physical_keycode)
