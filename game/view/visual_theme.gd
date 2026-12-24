class_name VisualTheme
extends Resource
## Visual theme. Every scene: base center at the origin, forward is −Z, tile = 1 m.
## For terrain only `MeshInstance3D` nodes are taken from the scene: they are drawn through MultiMesh.

@export var player_tank: PackedScene
@export var bullet: PackedScene

@export_group("Terrain")
## One cell, a quarter tile.
@export var brick: PackedScene
## Brick tints, multiplied by the material's vertex color.
@export var brick_colors: PackedColorArray
## From here on, one half tile.
@export var steel: PackedScene
@export var water: PackedScene
@export var forest: PackedScene
@export var ice: PackedScene

@export_group("Base, one tile")
@export var base_intact: PackedScene
@export var base_destroyed: PackedScene
