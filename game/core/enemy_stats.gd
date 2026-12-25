class_name EnemyStats
extends Resource
## Balance numbers of one enemy type. Units are the same as in `Balance`.

@export var speed: int
@export var bullet_speed: int
@export var bullet_limit: int
## Depth of the removed brick strip, in cells.
@export var brick_depth: int
## Hits needed to destroy the tank.
@export var hits: int
## For the player whose bullet destroys the tank.
@export var points: int
## Star level on arrival. A star taken later raises it, and the tank then shoots at least as well as a player with
## that level. Until then only the values above count.
@export var stars: int = 0
