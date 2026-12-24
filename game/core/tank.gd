class_name Tank
extends RefCounted
## Tank. Position is the top left corner in tile units.

enum Team { PLAYER, ENEMY }

const MAX_STARS: int = 3

var id: int
var team: Team
var position: Vector2i
var direction: int
## Tile units per tick.
var speed: int
## Star level from 0 to MAX_STARS.
var stars: int = 0
## Whether there was a movement command in the last tick.
var is_driving: bool = false
## Remaining slide distance on ice.
var slide_left: int = 0


func _init(p_id: int, p_team: Team, p_position: Vector2i, p_direction: int, p_speed: int) -> void:
	id = p_id
	team = p_team
	position = p_position
	direction = p_direction
	speed = p_speed


func center() -> Vector2i:
	return position + Vector2i.ONE * Field.HALF_TILE


## Middle of the front edge.
func muzzle() -> Vector2i:
	return center() + Direction.VECTORS[direction] * Field.HALF_TILE


func rect() -> Rect2i:
	return Rect2i(position, Vector2i.ONE * Field.TILE)
