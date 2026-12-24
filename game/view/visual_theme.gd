class_name VisualTheme
extends Resource
## Visual theme. Every scene: base center at the origin, forward is −Z, tile = 1 m.
## For terrain only `MeshInstance3D` nodes are taken from the scene: they are drawn through MultiMesh.

## Light, sky and everything around the field, in field coordinates.
@export var environment: PackedScene
## The player's tank by star level: the first scene is for a tank without stars.
@export var player_tanks: Array[PackedScene]
@export var bullet: PackedScene

@export_group("Terrain")
## One cell, a quarter tile.
@export var brick: PackedScene
## Brick tints, multiplied by the material's vertex color. Empty: the brick material colors itself.
@export var brick_colors: PackedColorArray
## From here on, one half tile.
@export var steel: PackedScene
@export var water: PackedScene
@export var forest: PackedScene
@export var ice: PackedScene

@export_group("Base, one tile")
@export var base_intact: PackedScene
@export var base_destroyed: PackedScene

@export_group("Enemies")
@export var enemy_basic: PackedScene
@export var enemy_fast: PackedScene
@export var enemy_rapid_fire: PackedScene
## The same tank by hits left: the first scene is for the last hit.
@export var enemy_armored: Array[PackedScene]

## An effect starts by itself when it enters the scene tree, `view` removes it after the given time.
@export_group("Effects")
@export var spawn_effect: PackedScene
@export var spawn_effect_seconds: float
@export var explosion: PackedScene
@export var explosion_seconds: float
## Shown around a tank for as long as it cannot be harmed.
@export var protection: PackedScene


func player_tank(stars: int) -> PackedScene:
	return player_tanks[stars]


func enemy_tank(type: Tank.EnemyType, hits_left: int) -> PackedScene:
	match type:
		Tank.EnemyType.FAST: return enemy_fast
		Tank.EnemyType.RAPID_FIRE: return enemy_rapid_fire
		Tank.EnemyType.ARMORED: return enemy_armored[hits_left - 1]
	return enemy_basic
