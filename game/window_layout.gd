class_name WindowLayout
extends RefCounted
## Size and place of the game window at startup. DEFAULT_SIZE and MIN_SIZE are for a screen of scale 1.

## Two windows beside each other, to try out a game with a friend on one computer.
enum Half { NONE, LEFT, RIGHT }

const DEFAULT_SIZE: Vector2i = Vector2i(900, 563)
## No narrower than 4:3. project.godot has no such setting.
const MIN_SIZE: Vector2i = Vector2i(640, 480)


## Fits the window to its screen. Does nothing where the size is not ours to choose.
static func apply(window: Window, half: Half = Half.NONE) -> void:
	if (
		DisplayServer.get_name() == "headless" or OS.has_feature("mobile") or Engine.is_embedded_in_editor()
		or window.mode != Window.MODE_WINDOWED
	):
		return
	# macOS measures all screens by the largest scale among them, so the scale of the window's own screen
	# would be wrong on a regular monitor next to a Retina display.
	var scale: float = DisplayServer.screen_get_max_scale()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(window.current_screen)
	usable = half_of(usable, half)
	var frame: Rect2i = Rect2i(window.get_position_with_decorations(), window.get_size_with_decorations())
	var content: Rect2i = fit(usable, window.position - frame.position, frame.size - window.size, scale)
	window.min_size = min_size(usable.size - (frame.size - window.size), scale)
	window.size = content.size
	window.position = content.position


## The part of the `usable` area that a window may take.
static func half_of(usable: Rect2i, half: Half) -> Rect2i:
	if half == Half.NONE:
		return usable
	var size: Vector2i = Vector2i(usable.size.x / 2, usable.size.y)
	return Rect2i(usable.position + (Vector2i(size.x, 0) if half == Half.RIGHT else Vector2i.ZERO), size)


## Place of the window without its frame, centered together with the frame in the `usable` area of the screen.
## `frame_offset`: from the corner of the frame to the content, `frame_size`: what the frame adds to the content.
static func fit(
	usable: Rect2i, frame_offset: Vector2i, frame_size: Vector2i, scale: float,
	default: Vector2i = DEFAULT_SIZE, minimum: Vector2i = MIN_SIZE
) -> Rect2i:
	var available: Vector2i = usable.size - frame_size
	var wanted: Vector2 = Vector2(default) * scale
	var shrink: float = minf(1.0, minf(available.x / wanted.x, available.y / wanted.y))
	var size: Vector2i = Vector2i((wanted * shrink).round()).max(min_size(available, scale, minimum))
	return Rect2i(usable.position + (available - size) / 2 + frame_offset, size)


## The smallest allowed window: smaller than usual only if the screen has no room for it.
static func min_size(available: Vector2i, scale: float, minimum: Vector2i = MIN_SIZE) -> Vector2i:
	return Vector2i(Vector2(minimum) * scale).min(available)
