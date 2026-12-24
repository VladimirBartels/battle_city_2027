class_name VisualTheme
extends Resource
## Набор оформления. Каждая сцена: центр основания в начале координат, «вперёд» −Z, клетка = 1 м.
## Для местности из сцены берутся только `MeshInstance3D`: они рисуются через MultiMesh.

@export var player_tank: PackedScene
@export var bullet: PackedScene

@export_group("Местность")
## Одна ячейка, четверть клетки.
@export var brick: PackedScene
## Оттенки кирпичей, умножаются на цвет вершин материала.
@export var brick_colors: PackedColorArray
## Дальше одна полуклетка.
@export var steel: PackedScene
@export var water: PackedScene
@export var forest: PackedScene
@export var ice: PackedScene

@export_group("База, одна клетка")
@export var base_intact: PackedScene
@export var base_destroyed: PackedScene
