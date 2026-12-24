class_name Balance
extends Resource
## Balance numbers. Distances are in tile units (tile = 256), speeds in tile units per tick (1/60 s).

@export var player_speed: int
## How far a tank slides on ice after the direction is released.
@export var slide_distance: int

@export_group("By star level, 0 to 3")
@export var bullet_speed: PackedInt32Array
@export var bullet_limit: PackedInt32Array
## Depth of the removed brick strip, in cells.
@export var brick_depth: PackedInt32Array
@export var pierces_steel: Array[bool]
