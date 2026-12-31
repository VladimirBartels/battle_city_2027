class_name TouchControls
extends Control
## Shows the stick or the cross and the fire button, and which of them are pressed. The fingers themselves belong to
## the `TouchSource`; nothing here takes input. How a part looks is up to its `TouchShape`.

## Of the stick: the size of its knob.
const KNOB: float = 0.5
## Of the cross: the width of its arms.
const ARM: float = 0.36

## Shown on the screen.
var source: TouchSource

@onready var _stick: TouchShape = $Stick
@onready var _knob: TouchShape = $Knob
@onready var _cross: TouchShape = $Cross
## By `Direction`.
@onready var _arrows: Array[TouchShape] = [$Cross/Up, $Cross/Right, $Cross/Down, $Cross/Left]
@onready var _fire: TouchShape = $Fire


func _process(_delta: float) -> void:
	if visible and source != null:
		refresh()


func refresh() -> void:
	var layout: TouchLayout = source.layout
	var is_stick: bool = source.steering == TouchSource.Steering.STICK
	_stick.visible = is_stick
	_knob.visible = is_stick
	_cross.visible = not is_stick
	if is_stick:
		var center: Vector2 = source.stick_center if source.is_steering else layout.stick_rest
		_place(_stick, center, layout.stick_radius)
		_place(_knob, source.thumb if source.is_steering else center, layout.stick_radius * KNOB)
		# Without a thumb the stick only shows where to put it.
		_stick.is_pressed = source.is_steering
		_knob.is_pressed = source.is_steering
	else:
		_cross.position = layout.cross.position
		_cross.size = layout.cross.size
		for direction: int in _arrows.size():
			# From the end of an arm to the center of the cross.
			var along: Vector2 = Vector2(Direction.VECTORS[direction]) * layout.cross.size.x / 2.0
			var across: Vector2 = along.orthogonal() * 2.0 * ARM
			var shape: TouchShape = _arrows[direction]
			shape.size = along.abs() + across.abs()
			shape.position = (layout.cross.size + along - shape.size) / 2.0
			shape.is_pressed = source.direction == direction
	_place(_fire, layout.fire_center, layout.fire_radius)
	_fire.is_pressed = source.is_firing


func _place(shape: TouchShape, center: Vector2, radius: float) -> void:
	shape.size = Vector2.ONE * radius * 2.0
	shape.position = center - Vector2.ONE * radius
