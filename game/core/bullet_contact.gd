class_name BulletContact
extends RefCounted
## First contact of a bullet within a tick: where it happened and what was touched.

var bullet: Bullet
## Distance to the contact, or the full distance per tick if there is none.
var distance: int
var surface: GameEvent.Surface = GameEvent.Surface.NONE
## Terrain layer the bullet touched. Meaningful only if brick, steel or the base was hit.
var layer: int = -1
var touches_brick: bool = false
var touches_base: bool = false
var steel_cells: PackedInt32Array = []
## Every tank the bullet touched at `distance`.
var tanks: Array[Tank] = []


func _init(p_bullet: Bullet) -> void:
	bullet = p_bullet
	distance = bullet.speed


func add_surface(value: GameEvent.Surface) -> void:
	surface = maxi(surface, value) as GameEvent.Surface


## Moves the contact to a nearer place, where none of the previous targets is touched.
func shorten(p_distance: int) -> void:
	distance = p_distance
	surface = GameEvent.Surface.NONE
	touches_brick = false
	touches_base = false
	steel_cells.clear()
	tanks.clear()


func position() -> Vector2i:
	return bullet.position + Direction.VECTORS[bullet.direction] * distance
