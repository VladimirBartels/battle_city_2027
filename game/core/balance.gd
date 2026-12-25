class_name Balance
extends Resource
## Balance numbers. Distances are in tile units (tile = 256), speeds in tile units per tick (1/60 s),
## times in ticks.

@export var player_speed: int
## How far a tank slides on ice after the direction is released.
@export var slide_distance: int

@export_group("Lives and score")
## The tank in play counts as one of them.
@export var start_lives: int
## From the loss of a tank to the next one.
@export var respawn_delay: int
## How long a new player tank cannot be harmed.
@export var protection_time: int
@export var bonus_points: int
## A player who reaches this score gets a life, once per game.
@export var extra_life_score: int

@export_group("Enemies")
## By `Tank.EnemyType`.
@export var enemies: Array[EnemyStats]
## Most enemies on the field at once.
@export var enemy_limit: int
## Shortest time between two arrivals.
@export var enemy_interval: int
@export var enemy_behavior: EnemyBehavior

@export_group("Bonuses")
## Which enemies flash and bring a bonus, by order of arrival, counted from 1.
@export var flashing_enemies: PackedInt32Array
## How long the enemies stand still.
@export var clock_time: int
## How long the wall around the base is made of steel.
@export var shovel_time: int
## How long a helmet protects.
@export var helmet_time: int
## The same bonuses taken by an enemy. How long the players stand still.
@export var players_clock_time: int
## How long the wall around the base is gone.
@export var open_wall_time: int
## How long the helmet protects the enemy.
@export var enemy_helmet_time: int

@export_group("By star level, 0 to 3")
@export var bullet_speed: PackedInt32Array
@export var bullet_limit: PackedInt32Array
## Shortest time between two shots while the first bullet is still in flight.
@export var shot_pause: int
## Depth of the removed brick strip, in cells.
@export var brick_depth: PackedInt32Array
@export var pierces_steel: Array[bool]
