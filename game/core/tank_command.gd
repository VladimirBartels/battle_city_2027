class_name TankCommand
extends RefCounted
## Команда танку на один тик: куда ехать (`Direction`) и стрелять ли.

var direction: int
var fire: bool


func _init(p_direction: int = Direction.NONE, p_fire: bool = false) -> void:
	direction = p_direction
	fire = p_fire
