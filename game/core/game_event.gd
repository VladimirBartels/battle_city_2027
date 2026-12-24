class_name GameEvent
extends RefCounted
## Событие тика для view, audio и ui.

enum Type { STAGE_STARTED, TANK_SPAWNED, SHOT_FIRED, BULLET_HIT, BASE_DESTROYED, GAME_OVER }
## Во что попал снаряд. Если за раз задето несколько целей, сообщается та, что ниже в списке.
enum Surface { NONE, BORDER, BRICK, STEEL, BASE, TANK, BULLET }

var type: Type
## Место в долях клетки.
var position: Vector2i
## Танк, который появился или выстрелил, -1 если события это не касается.
var tank_id: int
var surface: Surface


func _init(
	p_type: Type, p_position: Vector2i = Vector2i.ZERO, p_tank_id: int = -1, p_surface: Surface = Surface.NONE
) -> void:
	type = p_type
	position = p_position
	tank_id = p_tank_id
	surface = p_surface
