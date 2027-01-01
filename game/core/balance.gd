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
## Lives of the base for the whole game, including the one on the field.
@export var base_lives: int
## From the loss of a tank to the next one.
@export var respawn_delay: int
## From the loss of the last tank until its player may take a life of a partner.
@export var take_life_delay: int
## How long a new player tank cannot be harmed.
@export var protection_time: int
## How long a tank stands still after the bullet of an ally.
@export var ally_stop_time: int
## Lives in the next stage for a player who is out when the stage is won.
@export var comeback_lives: int
@export var bonus_points: int
## A player gets a life for every multiple of this score.
@export var extra_life_score: int

@export_group("Enemies")
## By `Tank.EnemyType`.
@export var enemies: Array[EnemyStats]
## Most enemies on the field at once in a battle of one player.
@export var enemy_limit: int
## So many more of them for every further player of the battle, also while that player is out.
@export var enemy_limit_per_ally: int
## Shortest time between two arrivals.
@export var enemy_interval: int
## How long the battle goes on after the last enemy is destroyed.
@export var victory_delay: int
@export var enemy_behavior: EnemyBehavior

@export_group("Bonuses")
## Which enemies flash and bring a bonus, by order of arrival, counted from 1.
@export var flashing_enemies: PackedInt32Array
## By `Bonus.Type`. The share of a type is its weight out of the sum of all.
@export var bonus_weights: PackedInt32Array
## How long a bonus can still be taken after the next flashing enemy has arrived. At least 1.
@export var old_bonus_time: int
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

@export_group("Partner")
## How the computer plays as the second player.
@export var partner_behavior: PartnerBehavior
