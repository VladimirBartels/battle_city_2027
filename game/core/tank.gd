class_name Tank
extends RefCounted
## Танк. Положение: левый верхний угол в долях клетки.

enum Team { PLAYER, ENEMY }

const MAX_STARS: int = 3

var id: int
var team: Team
var position: Vector2i
var direction: int
## Доли клетки за тик.
var speed: int
## Уровень от 0 до MAX_STARS.
var stars: int = 0
## Была ли команда движения в последнем тике.
var is_driving: bool = false
## Сколько ещё скользить по льду.
var slide_left: int = 0


func _init(p_id: int, p_team: Team, p_position: Vector2i, p_direction: int, p_speed: int) -> void:
	id = p_id
	team = p_team
	position = p_position
	direction = p_direction
	speed = p_speed


func center() -> Vector2i:
	return position + Vector2i.ONE * Field.HALF_TILE


## Середина передней кромки.
func muzzle() -> Vector2i:
	return center() + Direction.VECTORS[direction] * Field.HALF_TILE


func rect() -> Rect2i:
	return Rect2i(position, Vector2i.ONE * Field.TILE)
