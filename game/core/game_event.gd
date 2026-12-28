class_name GameEvent
extends RefCounted
## Tick event for view, audio and ui.

## TANK_HIT: the tank was damaged and survived. For a player it means one star less, `stars` is what is left. A bullet that stops at a tank without harm gives only BULLET_HIT.
## TANK_STOPPED: the bullet of an ally stopped the tank for a while, together with a BULLET_HIT.
## STAGE_LOST: the base is destroyed and has lives left. Without them it is GAME_OVER.
## LIFE_TAKEN: a player who is out has taken a life of a partner. The position is where the new tank will appear.
enum Type {
	STAGE_STARTED, TANK_SPAWNED, SHOT_FIRED, BULLET_HIT, TANK_HIT, TANK_DESTROYED, BASE_DESTROYED, STAGE_WON, GAME_OVER,
	BONUS_SPAWNED, BONUS_TAKEN, LIFE_GAINED, TANK_STOPPED, STAGE_LOST, LIFE_TAKEN
}
## What the bullet hit. If it hits several targets at once, the one lowest in this list is reported.
enum Surface { NONE, BORDER, BRICK, STEEL, BASE, TANK, BULLET }

var type: Type
## Position in tile units.
var position: Vector2i
## Tank that spawned, fired, was hit, stopped or destroyed, -1 if not relevant to the event. For BULLET_HIT, the tank that fired.
## For BONUS_TAKEN, the tank that took the bonus. LIFE_GAINED has it only if the player has a tank at that moment.
## Its position is where the life was earned. There is one event for every life.
var tank_id: int
## Side, kind and stars of that tank at the moment of the event. Not set for BULLET_HIT.
var team: Tank.Team
var enemy_type: Tank.EnemyType = Tank.EnemyType.NONE
var stars: int = 0
var surface: Surface
## For BULLET_HIT, every tank the bullet touched, and whether one of them was protected.
var hit_tank_ids: PackedInt32Array = []
var hit_protection: bool = false
## For BONUS_SPAWNED and BONUS_TAKEN, null otherwise.
var bonus: Bonus = null
## What a player got for TANK_DESTROYED or BONUS_TAKEN. An enemy gets nothing for a bonus.
var points: int = 0


func _init(
	p_type: Type, p_position: Vector2i = Vector2i.ZERO, p_tank_id: int = -1, p_surface: Surface = Surface.NONE
) -> void:
	type = p_type
	position = p_position
	tank_id = p_tank_id
	surface = p_surface
