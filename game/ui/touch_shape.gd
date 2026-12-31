class_name TouchShape
extends Control
## The picture of one part of the touch controls. It takes no input.

@export var texture: Texture2D
## With a finger on it. Empty: the same as without.
@export var texture_pressed: Texture2D

var is_pressed: bool = false:
	set(value):
		if is_pressed != value:
			is_pressed = value
			queue_redraw()


func _draw() -> void:
	var picture: Texture2D = texture_pressed if is_pressed and texture_pressed != null else texture
	draw_texture_rect(picture, Rect2(Vector2.ZERO, size), false)
