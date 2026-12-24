extends Node3D

## Не уже 4:3. В пикселях экрана. В project.godot такой настройки нет.
const MIN_WINDOW_SIZE: Vector2i = Vector2i(960, 720)


func _ready() -> void:
	get_window().min_size = MIN_WINDOW_SIZE
