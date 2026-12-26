class_name Bullet
extends RefCounted
## Bullet. Position is the front tip on the line of fire. Properties are taken from the tank when it fires.

## Half the width against brick and against everything else.
const BRICK_HALF_WIDTH: int = 2 * Field.CELL
const HALF_WIDTH: int = Field.CELL
const LENGTH: int = Field.CELL

var id: int
var owner_id: int
var team: Tank.Team
## Gets the points for what the bullet destroys, null if an enemy fired it.
var player: Player = null
var position: Vector2i
var direction: int
var speed: int
var brick_depth: int
var pierces_steel: bool


## Area the bullet will occupy after flying `distance`. Used for bullet collisions.
func body(distance: int) -> Rect2i:
	var forward: Vector2i = Direction.VECTORS[direction]
	var tip: Vector2i = position + forward * distance
	var side: Vector2i = Vector2i(absi(forward.y), absi(forward.x)) * HALF_WIDTH
	var tail: Vector2i = tip - forward * LENGTH
	# The tip is part of the bullet, so bullets that meet tip to tip already touch.
	return Rect2i(tip.min(tail) - side, (tip - tail).abs() + side * 2 + forward.abs())


## Everything but the player, see `Simulation.state_numbers`.
func state_numbers() -> PackedInt64Array:
	return [id, owner_id, team, position.x, position.y, direction, speed, brick_depth, int(pierces_steel)]
