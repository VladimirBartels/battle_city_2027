class_name TankCommand
extends RefCounted
## Command to a tank for one tick: where to drive (`Direction`) and whether to fire.

var direction: int
var fire: bool


func _init(p_direction: int = Direction.NONE, p_fire: bool = false) -> void:
	direction = p_direction
	fire = p_fire
