class_name Balance
extends Resource
## Числа баланса. Расстояния в долях клетки (клетка = 256), скорости в долях клетки за тик (1/60 с).

@export var player_speed: int
## Сколько танк проезжает по льду после отпускания направления.
@export var slide_distance: int

@export_group("По числу звёзд, от 0 до 3")
@export var bullet_speed: PackedInt32Array
@export var bullet_limit: PackedInt32Array
## Глубина снимаемой полосы кирпича в ячейках.
@export var brick_depth: PackedInt32Array
@export var pierces_steel: Array[bool]
