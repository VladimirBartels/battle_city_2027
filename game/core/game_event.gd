class_name GameEvent
extends RefCounted
## Tick event for view, audio and ui.

## TANK_HIT: the tank was damaged and survived. A bullet that stops at a tank without harm gives only BULLET_HIT.
enum Type {
	STAGE_STARTED, TANK_SPAWNED, SHOT_FIRED, BULLET_HIT, TANK_HIT, TANK_DESTROYED, BASE_DESTROYED, STAGE_WON, GAME_OVER
}
## What the bullet hit. If it hits several targets at once, the one lowest in this list is reported.
enum Surface { NONE, BORDER, BRICK, STEEL, BASE, TANK, BULLET }

var type: Type
## Position in tile units.
var position: Vector2i
## Tank that spawned, fired, was hit or destroyed, -1 if not relevant to the event. For BULLET_HIT, the tank that fired.
var tank_id: int
var surface: Surface


func _init(
	p_type: Type, p_position: Vector2i = Vector2i.ZERO, p_tank_id: int = -1, p_surface: Surface = Surface.NONE
) -> void:
	type = p_type
	position = p_position
	tank_id = p_tank_id
	surface = p_surface
