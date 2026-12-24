class_name Balance
extends Resource
## Balance numbers. Distances are in tile units (tile = 256), speeds in tile units per tick (1/60 s),
## times in ticks.

@export var player_speed: int
## How far a tank slides on ice after the direction is released.
@export var slide_distance: int

@export_group("Lives")
## The tank in play counts as one of them.
@export var start_lives: int
## From the loss of a tank to the next one.
@export var respawn_delay: int
## How long a new player tank cannot be harmed.
@export var protection_time: int

@export_group("Enemies")
## By `Tank.EnemyType`.
@export var enemies: Array[EnemyStats]
## Most enemies on the field at once.
@export var enemy_limit: int
## Shortest time between two arrivals.
@export var enemy_interval: int
@export var enemy_behavior: EnemyBehavior

@export_group("By star level, 0 to 3")
@export var bullet_speed: PackedInt32Array
@export var bullet_limit: PackedInt32Array
## Depth of the removed brick strip, in cells.
@export var brick_depth: PackedInt32Array
@export var pierces_steel: Array[bool]
