class_name Direction
extends RefCounted
## Направления движения. Столбцы растут вправо, строки вниз.

enum { NONE = -1, UP, RIGHT, DOWN, LEFT }

const VECTORS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


static func is_horizontal(direction: int) -> bool:
	return direction == RIGHT or direction == LEFT


## true, если координата вдоль направления растёт.
static func is_forward(direction: int) -> bool:
	return direction == RIGHT or direction == DOWN
