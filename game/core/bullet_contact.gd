class_name BulletContact
extends RefCounted
## Первое касание снаряда за тик: где и чего он коснулся.

var bullet: Bullet
## Путь до касания. Если касания нет, полный путь за тик.
var distance: int
var surface: GameEvent.Surface = GameEvent.Surface.NONE
## Слой местности, которого коснулся снаряд. Имеет смысл, если задеты кирпич, сталь или база.
var layer: int = -1
var touches_brick: bool = false
var touches_base: bool = false
var steel_cells: PackedInt32Array = []


func _init(p_bullet: Bullet) -> void:
	bullet = p_bullet
	distance = bullet.speed


func add_surface(value: GameEvent.Surface) -> void:
	surface = maxi(surface, value) as GameEvent.Surface


func position() -> Vector2i:
	return bullet.position + Direction.VECTORS[bullet.direction] * distance
