class_name GameView
extends Node3D
## Показывает состояние симуляции. Обновляется раз в тик, между тиками положение сглаживает
## встроенная интерполяция Godot (physics/common/physics_interpolation).

const BULLET_HEIGHT: float = 0.4

@export var theme: VisualTheme

var _simulation: Simulation
var _tanks: Dictionary[int, Node3D] = {}
var _bullets: Dictionary[int, Node3D] = {}
var _bricks: TerrainLayer
var _steel: TerrainLayer
var _base: Node3D
# Местность, которая сейчас на экране.
var _shown_cells: PackedByteArray = []
var _shown_base_alive: bool


## Начинает показ с нуля: для новой игры и для перезапуска.
func show_simulation(simulation: Simulation) -> void:
	for child: Node in get_children():
		child.free()
	_tanks.clear()
	_bullets.clear()
	_simulation = simulation
	var field: Field = simulation.field
	_shown_cells = field.cells.duplicate()
	_bricks = TerrainLayer.new(theme.brick, _find_places(Field.Terrain.BRICK, 1), 0.25, theme.brick_colors)
	add_child(_bricks)
	_steel = _add_layer(theme.steel, Field.Terrain.STEEL)
	_add_layer(theme.water, Field.Terrain.WATER)
	_add_layer(theme.forest, Field.Terrain.FOREST)
	_add_layer(theme.ice, Field.Terrain.ICE)
	_show_base()
	refresh()


## Вызывается после каждого тика симуляции.
func refresh() -> void:
	if _shown_cells != _simulation.field.cells:
		_remove_destroyed_cells()
	if _shown_base_alive != _simulation.field.base_alive:
		_base.free()
		_show_base()
	var tank_ids: Array[int] = []
	for tank: Tank in _simulation.tanks:
		tank_ids.append(tank.id)
		_place(_tanks, tank.id, theme.player_tank, to_world(tank.center()), tank.direction)
	_remove_missing(_tanks, tank_ids)
	var bullet_ids: Array[int] = []
	for bullet: Bullet in _simulation.bullets:
		bullet_ids.append(bullet.id)
		_place(_bullets, bullet.id, theme.bullet, to_world(bullet.position, BULLET_HEIGHT), bullet.direction)
	_remove_missing(_bullets, bullet_ids)


static func to_world(point: Vector2i, height: float = 0.0) -> Vector3:
	return Vector3(float(point.x) / Field.TILE, height, float(point.y) / Field.TILE)


func _place(nodes: Dictionary[int, Node3D], id: int, scene: PackedScene, place: Vector3, direction: int) -> void:
	var is_new: bool = not nodes.has(id)
	if is_new:
		nodes[id] = scene.instantiate()
		add_child(nodes[id])
	var node: Node3D = nodes[id]
	node.position = place
	node.rotation.y = -direction * PI / 2.0
	if is_new:
		# Иначе новый объект приехал бы из начала координат.
		node.reset_physics_interpolation()


func _remove_missing(nodes: Dictionary[int, Node3D], present: Array[int]) -> void:
	for id: int in nodes.keys():
		if not present.has(id):
			nodes[id].queue_free()
			nodes.erase(id)


func _add_layer(scene: PackedScene, terrain: Field.Terrain) -> TerrainLayer:
	var layer: TerrainLayer = TerrainLayer.new(scene, _find_places(terrain, 2), 0.5)
	add_child(layer)
	return layer


# Места местности с шагом `cells_per_step` ячеек.
func _find_places(terrain: Field.Terrain, cells_per_step: int) -> Array[Vector2i]:
	var places: Array[Vector2i] = []
	for row: int in range(0, Field.GRID, cells_per_step):
		for column: int in range(0, Field.GRID, cells_per_step):
			if _simulation.field.terrain_at(column, row) == terrain:
				places.append(Vector2i(column, row) / cells_per_step)
	return places


func _remove_destroyed_cells() -> void:
	var cells: PackedByteArray = _simulation.field.cells
	for index: int in cells.size():
		if cells[index] != _shown_cells[index]:
			var place: Vector2i = Vector2i(index % Field.GRID, index / Field.GRID)
			if _shown_cells[index] == Field.Terrain.BRICK:
				_bricks.remove(place)
			else:
				_steel.remove(place / 2)
	_shown_cells = cells.duplicate()


func _show_base() -> void:
	_shown_base_alive = _simulation.field.base_alive
	var scene: PackedScene = theme.base_intact if _shown_base_alive else theme.base_destroyed
	_base = scene.instantiate()
	_base.position = to_world(_simulation.field.base_position + Vector2i.ONE * Field.HALF_TILE)
	add_child(_base)
	_base.reset_physics_interpolation()
