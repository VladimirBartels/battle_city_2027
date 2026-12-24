class_name Bullet
extends RefCounted
## Снаряд. Положение: передний конец на линии выстрела. Свойства берутся у танка в момент выстрела.

## Половина ширины для кирпича и для всего остального.
const BRICK_HALF_WIDTH: int = 2 * Field.CELL
const HALF_WIDTH: int = Field.CELL
const LENGTH: int = Field.CELL

var id: int
var owner_id: int
var team: Tank.Team
var position: Vector2i
var direction: int
var speed: int
var brick_depth: int
var pierces_steel: bool


## Место, которое займёт снаряд, пролетев `distance`. Нужно для столкновения снарядов.
func body(distance: int) -> Rect2i:
	var forward: Vector2i = Direction.VECTORS[direction]
	var tip: Vector2i = position + forward * distance
	var side: Vector2i = Vector2i(absi(forward.y), absi(forward.x)) * HALF_WIDTH
	var tail: Vector2i = tip - forward * LENGTH
	# Передний конец входит в снаряд, поэтому снаряды, встретившиеся концами, уже соприкасаются.
	return Rect2i(tip.min(tail) - side, (tip - tail).abs() + side * 2 + forward.abs())
