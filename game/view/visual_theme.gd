class_name VisualTheme
extends Resource
## Visual theme. Every scene: base center at the origin, forward is −Z, tile = 1 m.
## For terrain only `MeshInstance3D` nodes are taken from the scene: they are drawn through MultiMesh.

## Light, sky and everything around the field, in field coordinates.
@export var environment: PackedScene
## The player's tank by star level: the first scene is for a tank without stars.
@export var player_tanks: Array[PackedScene]
## The same for the second player.
@export var player_2_tanks: Array[PackedScene]
@export var bullet: PackedScene

## Beside the field, in field coordinates: a node `Slots` with a `Marker3D` for every enemy of the stage, `Slot01`,
## `Slot02` and so on in order of arrival. Each of them gives the place, turn and scale of the enemy's model.
@export var reserve: PackedScene
## How long the model of a destroyed enemy takes to shrink.
@export var reserve_shrink_seconds: float
## Beside the field, in field coordinates: `Board1` and so on, the places of the players' boards.
@export var player_boards: PackedScene
## The board of a player, the origin is its top left corner. `Tank`: place, turn and scale of the tank model,
## `Lives`: a `Label3D` for the number, `Stars/Star1` to `Star3`, `Out`: shown when the player has no lives left.
@export var player_board: PackedScene
## Beside the field, in field coordinates, with a flag for every life of the base: `Flag1` to `Flag3`.
@export var base_board: PackedScene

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
@export var base_explosion: PackedScene
@export var base_explosion_seconds: float
## Where a bullet stops. Like every effect it stands on the ground, the height of the bullet is part of the scene.
@export var bullet_impact: PackedScene
@export var bullet_impact_seconds: float
@export var bonus_pickup: PackedScene
@export var bonus_pickup_seconds: float
## Shown around a tank for as long as it cannot be harmed.
@export var protection: PackedScene
## Ice around a tank for as long as a clock stops it.
@export var frozen: PackedScene
## Shown around a tank for as long as the bullet of an ally stops it.
@export var stopped: PackedScene
## Text that shows points where they are gained: the root is a `Label3D`, `view` sets its text.
@export var points_popup: PackedScene
@export var points_popup_seconds: float
## Sign that shows where a life was earned. It is drawn over everything.
@export var life_popup: PackedScene
@export var life_popup_seconds: float

@export_group("Bonuses, one tile")
@export var bonus_star: PackedScene
@export var bonus_grenade: PackedScene
@export var bonus_clock: PackedScene
@export var bonus_shovel: PackedScene
@export var bonus_tank: PackedScene
@export var bonus_helmet: PackedScene

@export_group("Special states")
## Instead of the material of an enemy that has taken a star, by star level: the first one is for one star.
@export var enemy_star_materials: Array[Material]
## Overlay materials are drawn over all meshes of a tank.
## An enemy that brings a bonus. The rhythm of the flashing is part of the material.
@export var flashing_overlay: Material
## Tanks stopped by a clock.
@export var frozen_overlay: Material
## The wall around the base blinks for this long before steel turns into brick, and before a missing wall comes back:
## the wall as it is and the brick to come take turns, each lasts for `wall_blink_seconds`.
@export var wall_warning_seconds: float
@export var wall_blink_seconds: float


## `index` as in `Simulation.players`. Players beyond the second one look like that one.
func player_tank(index: int, stars: int) -> PackedScene:
	return player_tanks[stars] if index == 0 else player_2_tanks[stars]


func enemy_tank(type: Tank.EnemyType, hits_left: int) -> PackedScene:
	match type:
		Tank.EnemyType.FAST: return enemy_fast
		Tank.EnemyType.RAPID_FIRE: return enemy_rapid_fire
		Tank.EnemyType.ARMORED: return enemy_armored[hits_left - 1]
	return enemy_basic


## null keeps the materials of the model.
func enemy_material(tank: Tank) -> Material:
	return enemy_star_materials[tank.stars - 1] if tank.is_improved else null


func undamaged_enemy_tank(type: Tank.EnemyType) -> PackedScene:
	return enemy_tank(type, enemy_armored.size())


func bonus(type: Bonus.Type) -> PackedScene:
	match type:
		Bonus.Type.GRENADE: return bonus_grenade
		Bonus.Type.CLOCK: return bonus_clock
		Bonus.Type.SHOVEL: return bonus_shovel
		Bonus.Type.TANK: return bonus_tank
		Bonus.Type.HELMET: return bonus_helmet
	return bonus_star
