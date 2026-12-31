class_name SafeArea
extends RefCounted
## The part of a touch screen without a notch, rounded corners and the bar at the lower edge, and the height of the
## keyboard on the screen. Both come from the system in pixels of the screen, the interface needs units of its viewport.

## Gives a `Rect2i` in pixels. Tests and pictures put a function of their own here.
static var read_area: Callable = DisplayServer.get_display_safe_area
## Gives an `int`, likewise.
static var read_keyboard_height: Callable = _keyboard_height


## `view`: the size of the viewport, which fills the `window`. The whole of it if the system knows no safe area.
static func in_view(area: Rect2, window: Rect2, view: Vector2) -> Rect2:
	var whole: Rect2 = Rect2(Vector2.ZERO, view)
	var visible: Rect2 = area.intersection(window)
	if not window.has_area() or not visible.has_area():
		return whole
	var scale: Vector2 = view / window.size
	return Rect2((visible.position - window.position) * scale, visible.size * scale)


## In the viewport of this node.
static func of(node: Node) -> Rect2:
	var window: Window = node.get_window()
	return in_view(Rect2(read_area.call() as Rect2i), Rect2(window.position, window.size), _view_size(node))


## In the viewport of this node, 0 without a keyboard.
static func keyboard_height(node: Node) -> float:
	return (read_keyboard_height.call() as int) * _view_size(node).y / node.get_window().size.y


## Shrinks a control that fills its viewport to the `area`.
static func fit(control: Control, area: Rect2, view: Vector2) -> void:
	control.offset_left = area.position.x
	control.offset_top = area.position.y
	control.offset_right = area.end.x - view.x
	control.offset_bottom = area.end.y - view.y


static func _view_size(node: Node) -> Vector2:
	return node.get_viewport().get_visible_rect().size


static func _keyboard_height() -> int:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0
	return DisplayServer.virtual_keyboard_get_height()
