class_name Tank
extends RefCounted
## Tank. Position is the top left corner in tile units.

enum Team { PLAYER, ENEMY }
## The order matches Stage.ENEMY_SYMBOLS and Balance.enemies.
enum EnemyType { NONE = -1, BASIC, FAST, RAPID_FIRE, ARMORED }

const MAX_STARS: int = 3

var id: int
var team: Team
## NONE for a player.
var enemy_type: EnemyType = EnemyType.NONE
## Index in `Simulation.enemy_order`, -1 for a player and for an enemy added outside of the order.
var order_index: int = -1
var position: Vector2i
var direction: int
## Tile units per tick.
var speed: int
## Star level from 0 to MAX_STARS. A hit takes a star from a player, and only without stars it counts in `hits_left`.
## For an enemy it is only a rank, no armor.
var stars: int = 0
## An enemy that has taken a star.
var is_improved: bool = false
## Hits until the tank is destroyed, for a player after its stars are gone.
var hits_left: int = 1
## Ticks during which bullets stop at the tank without harm.
var protection_left: int = 0
## Ticks during which the tank stands still because the bullet of an ally has hit it.
var stopped_left: int = 0
## The first hit on a flashing enemy creates a bonus.
var is_flashing: bool = false
## Ticks until the pause after the last shot is over. It matters only while a bullet of the tank is in flight.
var shot_pause_left: int = 0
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


## Everything that matters for the rest of the battle, see `Simulation.state_numbers`.
func state_numbers() -> PackedInt64Array:
	return [
		id, team, enemy_type, order_index, position.x, position.y, direction, speed, stars, int(is_improved), hits_left,
		protection_left, stopped_left, int(is_flashing), shot_pause_left, int(is_driving), slide_left,
	]
