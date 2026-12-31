class_name TouchSource
extends CommandSource
## One human at a touch screen: a stick or a cross for one thumb, a fire button for the other. A finger belongs to the
## control it touched first, until it is lifted. Knows nothing about drawing: `TouchControls` shows what it says.

enum Steering { STICK, CROSS }

const TITLES: Dictionary[Steering, String] = {Steering.STICK: "Stick", Steering.CROSS: "Cross"}
const NO_FINGER: int = -1
## Of the radius of the stick or half the cross: in the middle the tank stands.
const DEAD_ZONE: float = 0.2
## The present direction is kept until the thumb is this many times farther along the other axis, so 8 degrees beyond the
## diagonal.
const KEEPING: float = 1.33

var steering: Steering = Steering.STICK:
	set(value):
		if steering != value:
			steering = value
			release_all()
## A new one lets go of all fingers.
var layout: TouchLayout = TouchLayout.new():
	set(value):
		layout = value
		release_all()

## `Direction` of the thumb.
var direction: int:
	get:
		return _direction
var is_steering: bool:
	get:
		return _steering_finger != NO_FINGER
var is_firing: bool:
	get:
		return not _fire_fingers.is_empty()
## Of the stick, while there is a thumb.
var stick_center: Vector2:
	get:
		return _center
var thumb: Vector2:
	get:
		return _thumb

var _steering_finger: int = NO_FINGER
var _direction: int = Direction.NONE
var _center: Vector2
var _thumb: Vector2
var _fire_fingers: Dictionary[int, bool] = {}
# A touch shorter than a tick must still fire a shot.
var _fire_tapped: bool = false


## Only touches count. The mouse events Godot makes from them are of no interest here.
func handle_event(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if touch != null:
		# A new touch with the number of an old one: the release of that one was lost.
		_lift(touch.index)
		if touch.canceled:
			# The system has taken the finger for a gesture of its own.
			_fire_tapped = false
		elif touch.pressed:
			_put_down(touch.index, touch.position)
	elif drag != null and drag.index == _steering_finger:
		_steer(drag.position)


## Fingers that are still there count for nothing until they touch the screen again.
func release_all() -> void:
	_lift(_steering_finger)
	_fire_fingers.clear()
	_fire_tapped = false


## At the beginning of a battle: a tap before it fires nothing, but fingers that are still there count.
func forget_tap() -> void:
	_fire_tapped = false


func next_command() -> TankCommand:
	var command: TankCommand = TankCommand.new(_direction, _fire_tapped or is_firing)
	_fire_tapped = false
	return command


func _put_down(finger: int, place: Vector2) -> void:
	if layout.fire_area.has_point(place):
		_fire_fingers[finger] = true
		_fire_tapped = true
	elif not is_steering and (layout.stick_area if steering == Steering.STICK else layout.cross_area).has_point(place):
		_steering_finger = finger
		_center = place if steering == Steering.STICK else layout.cross.get_center()
		_steer(place)


func _lift(finger: int) -> void:
	_fire_fingers.erase(finger)
	if finger == _steering_finger:
		_steering_finger = NO_FINGER
		_direction = Direction.NONE


func _steer(place: Vector2) -> void:
	_thumb = place
	var radius: float = layout.cross.size.x / 2.0
	if steering == Steering.STICK:
		radius = layout.stick_radius
		_center = place - (place - _center).limit_length(radius)
	var offset: Vector2 = place - _center
	_direction = Direction.NONE if offset.length() <= radius * DEAD_ZONE else _nearest(offset, _direction)


static func _nearest(offset: Vector2, present: int) -> int:
	if present != Direction.NONE:
		var axis: Vector2 = Vector2(Direction.VECTORS[present])
		if offset.dot(axis) * KEEPING >= absf(offset.cross(axis)):
			return present
	if absf(offset.x) > absf(offset.y):
		return Direction.RIGHT if offset.x > 0.0 else Direction.LEFT
	return Direction.DOWN if offset.y > 0.0 else Direction.UP
