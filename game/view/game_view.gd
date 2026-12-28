class_name GameView
extends Node3D
## Shows the simulation state. Updated once per tick, positions between ticks are smoothed by
## Godot's built-in interpolation (physics/common/physics_interpolation), the tracks of the tanks by `TankTracks`.

const BULLET_HEIGHT: float = 0.4
const POPUP_HEIGHT: float = 1.0
## From the points to the sign of a life below them, and from one sign to the next, over the ground.
const POPUP_LINE: float = 1.1
## Under the middle of the field: in front of the camera, but covered by the ground.
const WARM_UP_PLACE: Vector3 = Vector3(6.5, -3.0, 6.5)

@export var theme: VisualTheme

var _simulation: Simulation
var _environment: Node3D
var _tanks: Dictionary[int, Node3D] = {}
## By `Tank.id`, so they go on when a tank changes its look.
var _tracks: Dictionary[int, TankTracks] = {}
var _bullets: Dictionary[int, Node3D] = {}
## Protection around tanks, by `Tank.id`.
var _protections: Dictionary[int, Node3D] = {}
## Ice around frozen tanks, by `Tank.id`.
var _ice: Dictionary[int, Node3D] = {}
## Around tanks stopped by an ally, by `Tank.id`.
var _stops: Dictionary[int, Node3D] = {}
## At most one, by `Bonus.id`.
var _bonuses: Dictionary[int, Node3D] = {}
## Ticks left for every effect on screen.
var _effects: Dictionary[Node3D, int] = {}
## Drawn once at the start and then removed, see `_warm_up`.
var _warm_up_models: Node3D
var _warm_up_frame: int
var _bricks: TerrainLayer
var _steel: TerrainLayer
var _reserve: EnemyReserve
var _player_boards: PlayerBoards
## null in the menu.
var _base_board: BaseBoard
var _base: Node3D
# Terrain currently on screen.
var _shown_cells: PackedByteArray = []
var _shown_base_alive: bool


## Starts showing from scratch: for every new battle and for the menu.
func show_simulation(simulation: Simulation) -> void:
	for child: Node in get_children():
		if child != _environment:
			child.free()
	_show_environment()
	_tanks.clear()
	_tracks.clear()
	_bullets.clear()
	_protections.clear()
	_ice.clear()
	_stops.clear()
	_bonuses.clear()
	_effects.clear()
	_simulation = simulation
	var field: Field = simulation.field
	_shown_cells = field.cells.duplicate()
	# The shovel can put steel and brick around the base where there is none now.
	var wall_cells: Array[Vector2i] = []
	for place: Vector2i in simulation.wall:
		for index: int in Field.half_tile_cells(place):
			wall_cells.append(Vector2i(index % Field.GRID, index / Field.GRID))
	_bricks = TerrainLayer.new(
		theme.brick, _find_places(Field.Terrain.BRICK, 1), 0.25, theme.brick_colors, wall_cells
	)
	add_child(_bricks)
	_steel = _add_layer(theme.steel, Field.Terrain.STEEL, simulation.wall)
	_add_layer(theme.water, Field.Terrain.WATER)
	_add_layer(theme.forest, Field.Terrain.FOREST)
	_add_layer(theme.ice, Field.Terrain.ICE)
	_show_base()
	_reserve = EnemyReserve.new(theme, simulation, _to_ticks(theme.reserve_shrink_seconds))
	add_child(_reserve)
	_player_boards = PlayerBoards.new(theme, simulation.players)
	add_child(_player_boards)
	_base_board = null
	if not simulation.players.is_empty():
		_base_board = BaseBoard.new(theme, simulation)
		add_child(_base_board)
	refresh()


## Called once after every simulation tick: the events of a tick start effects.
func refresh() -> void:
	var cells: PackedByteArray = _cells_to_show()
	if _shown_cells != cells:
		_update_cells(cells)
	if _shown_base_alive != _simulation.field.base_alive:
		_base.free()
		_show_base()
	# The frame after the one it was added in has been drawn for certain.
	if is_instance_valid(_warm_up_models) and Engine.get_process_frames() > _warm_up_frame + 1:
		_warm_up_models.free()
	_update_effects()
	_reserve.refresh(_simulation.remaining_order())
	_player_boards.refresh()
	if _base_board != null:
		_base_board.refresh()
	var tank_ids: Array[int] = []
	var protected_ids: Array[int] = []
	var frozen_ids: Array[int] = []
	var stopped_ids: Array[int] = []
	for tank: Tank in _simulation.tanks:
		tank_ids.append(tank.id)
		var place: Vector3 = to_world(tank.center())
		_place(_tanks, tank.id, _tank_scene(tank), place, tank.direction)
		_set_overlay(_tanks[tank.id], _tank_overlay(tank))
		_set_material(_tanks[tank.id], theme.enemy_material(tank))
		if not _tracks.has(tank.id):
			_tracks[tank.id] = TankTracks.new(tank)
		_tracks[tank.id].refresh(tank, _tanks[tank.id])
		if tank.protection_left > 0:
			protected_ids.append(tank.id)
			_place(_protections, tank.id, theme.protection, place, tank.direction)
		if _simulation.is_frozen(tank):
			frozen_ids.append(tank.id)
			_place(_ice, tank.id, theme.frozen, place, tank.direction)
		if tank.stopped_left > 0:
			stopped_ids.append(tank.id)
			_place(_stops, tank.id, theme.stopped, place, tank.direction)
	_remove_missing(_tanks, tank_ids)
	for id: int in _tracks.keys():
		if not _tanks.has(id):
			_tracks.erase(id)
	_remove_missing(_protections, protected_ids)
	_remove_missing(_ice, frozen_ids)
	_remove_missing(_stops, stopped_ids)
	var bullet_ids: Array[int] = []
	for bullet: Bullet in _simulation.bullets:
		bullet_ids.append(bullet.id)
		_place(_bullets, bullet.id, theme.bullet, to_world(bullet.position, BULLET_HEIGHT), bullet.direction)
	_remove_missing(_bullets, bullet_ids)
	var bonus: Bonus = _simulation.bonus
	var bonus_ids: Array[int] = []
	if bonus != null:
		bonus_ids.append(bonus.id)
		_place(_bonuses, bonus.id, theme.bonus(bonus.type), to_world(bonus.center()), Direction.UP)
	_remove_missing(_bonuses, bonus_ids)


func _process(_delta: float) -> void:
	for id: int in _tracks:
		_tracks[id].show_frame()


static func to_world(point: Vector2i, height: float = 0.0) -> Vector3:
	return Vector3(float(point.x) / Field.TILE, height, float(point.y) / Field.TILE)


func _place(nodes: Dictionary[int, Node3D], id: int, scene: PackedScene, place: Vector3, direction: int) -> void:
	var is_new: bool = not nodes.has(id)
	if is_new:
		nodes[id] = scene.instantiate()
	elif nodes[id].scene_file_path != scene.resource_path:
		# A tank changes its look with every hit or star.
		nodes[id] = _replace(nodes[id], scene)
	var node: Node3D = nodes[id]
	node.position = place
	node.rotation.y = -direction * PI / 2.0
	if is_new:
		# Already in place, so there is no motion smoothing from the origin.
		add_child(node)


# The new node starts where the old one was in the previous tick, so motion smoothing goes on.
func _replace(old: Node3D, scene: PackedScene) -> Node3D:
	var node: Node3D = scene.instantiate()
	node.transform = old.transform
	old.free()
	add_child(node)
	node.reset_physics_interpolation()
	return node


func _tank_scene(tank: Tank) -> PackedScene:
	if tank.team == Tank.Team.PLAYER:
		return theme.player_tank(_simulation.player_index(tank), tank.stars)
	return theme.enemy_tank(tank.enemy_type, tank.hits_left)


# A tank has one overlay: a frozen one that brings a bonus goes on flashing, the ice around it shows the other state.
func _tank_overlay(tank: Tank) -> Material:
	if tank.is_flashing:
		return theme.flashing_overlay
	return theme.frozen_overlay if _simulation.is_frozen(tank) else null


# Remembered on the node: a tank that changes its look gets a new node.
func _set_overlay(node: Node3D, overlay: Material) -> void:
	var current: Material = node.get_meta("overlay") if node.has_meta("overlay") else null
	if current == overlay:
		return
	node.set_meta("overlay", overlay)
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = overlay


# Never taken back: an enemy does not lose its stars. Remembered on the node like the overlay.
func _set_material(node: Node3D, material: Material) -> void:
	if material == null or (node.has_meta("material") and node.get_meta("material") == material):
		return
	node.set_meta("material", material)
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material


# Blinking: phases of the given length take turns.
func _is_second_phase(ticks: int, seconds: float) -> bool:
	return ticks / _to_ticks(seconds) % 2 == 1


static func _to_ticks(seconds: float) -> int:
	return ceili(seconds * Engine.physics_ticks_per_second)


func _update_effects() -> void:
	for effect: Node3D in _effects.keys():
		_effects[effect] -= 1
		if _effects[effect] <= 0:
			_effects.erase(effect)
			effect.queue_free()
	# Signs of lives by place.
	var lines: Dictionary[Vector2i, int] = {}
	for event: GameEvent in _simulation.events:
		match event.type:
			GameEvent.Type.TANK_SPAWNED:
				_add_effect(theme.spawn_effect, theme.spawn_effect_seconds, event.position)
			GameEvent.Type.TANK_DESTROYED:
				_add_effect(theme.explosion, theme.explosion_seconds, event.position)
			GameEvent.Type.BASE_DESTROYED:
				_add_effect(theme.base_explosion, theme.base_explosion_seconds, event.position)
			GameEvent.Type.BONUS_TAKEN:
				_add_effect(theme.bonus_pickup, theme.bonus_pickup_seconds, event.position)
			GameEvent.Type.BULLET_HIT:
				if _has_impact(event):
					_add_effect(theme.bullet_impact, theme.bullet_impact_seconds, event.position)
		if event.points > 0:
			var popup: Label3D = _add_effect(theme.points_popup, theme.points_popup_seconds, event.position, POPUP_HEIGHT)
			popup.text = "+%d" % event.points
		if event.type == GameEvent.Type.LIFE_GAINED:
			# Under the points: above them it could get behind the score tags.
			lines[event.position] = lines.get(event.position, 0) + 1
			var sign_of_life: Node3D = _add_effect(theme.life_popup, theme.life_popup_seconds, event.position, POPUP_HEIGHT)
			sign_of_life.position.z += lines[event.position] * POPUP_LINE


# The base and a destroyed tank have an explosion of their own.
func _has_impact(hit: GameEvent) -> bool:
	if hit.surface == GameEvent.Surface.TANK:
		return not _simulation.events.any(func(event: GameEvent) -> bool:
			return event.type == GameEvent.Type.TANK_DESTROYED and hit.hit_tank_ids.has(event.tank_id))
	return hit.surface != GameEvent.Surface.NONE and hit.surface != GameEvent.Surface.BASE


func _add_effect(scene: PackedScene, seconds: float, point: Vector2i, height: float = 0.0) -> Node3D:
	var effect: Node3D = scene.instantiate()
	effect.position = to_world(point, height)
	_effects[effect] = _to_ticks(seconds)
	add_child(effect)
	return effect


func _remove_missing(nodes: Dictionary[int, Node3D], present: Array[int]) -> void:
	for id: int in nodes.keys():
		if not present.has(id):
			nodes[id].queue_free()
			nodes.erase(id)


func _add_layer(
	scene: PackedScene, terrain: Field.Terrain, spare_places: Array[Vector2i] = []
) -> TerrainLayer:
	var layer: TerrainLayer = TerrainLayer.new(scene, _find_places(terrain, 2), 0.5, [], spare_places)
	add_child(layer)
	return layer


# Terrain places with a step of `cells_per_step` cells.
func _find_places(terrain: Field.Terrain, cells_per_step: int) -> Array[Vector2i]:
	var places: Array[Vector2i] = []
	for row: int in range(0, Field.GRID, cells_per_step):
		for column: int in range(0, Field.GRID, cells_per_step):
			if _simulation.field.terrain_at(column, row) == terrain:
				places.append(Vector2i(column, row) / cells_per_step)
	return places


# The field as it is, only the wall blinks as brick before steel turns into it or a missing wall comes back.
func _cells_to_show() -> PackedByteArray:
	var is_open: bool = _simulation.open_wall_left > 0
	var left: int = _simulation.open_wall_left if is_open else _simulation.steel_wall_left
	if left == 0 or left > _to_ticks(theme.wall_warning_seconds) or _is_second_phase(left, theme.wall_blink_seconds):
		return _simulation.field.cells
	var cells: PackedByteArray = _simulation.field.cells.duplicate()
	for place: Vector2i in _simulation.free_wall() if is_open else _simulation.wall:
		for index: int in Field.half_tile_cells(place):
			if is_open or cells[index] == Field.Terrain.STEEL:
				cells[index] = Field.Terrain.BRICK
	return cells


func _update_cells(cells: PackedByteArray) -> void:
	for index: int in cells.size():
		if cells[index] != _shown_cells[index]:
			var place: Vector2i = Vector2i(index % Field.GRID, index / Field.GRID)
			if _shown_cells[index] == Field.Terrain.BRICK:
				_bricks.remove(place)
			elif _shown_cells[index] == Field.Terrain.STEEL:
				_steel.remove(place / 2)
			if cells[index] == Field.Terrain.BRICK:
				_bricks.restore(place)
			elif cells[index] == Field.Terrain.STEEL:
				_steel.restore(place / 2)
	_shown_cells = cells.duplicate()


# Survives a restart, only another theme replaces it.
func _show_environment() -> void:
	if _environment != null:
		if _environment.scene_file_path == theme.environment.resource_path:
			return
		_environment.free()
	_environment = theme.environment.instantiate()
	add_child(_environment)
	_warm_up()


# The first time a material is drawn takes several frames. So everything that appears later in the battle is drawn
# once under the ground while the game starts.
func _warm_up() -> void:
	_warm_up_models = Node3D.new()
	_warm_up_models.position = WARM_UP_PLACE
	_warm_up_frame = Engine.get_process_frames()
	for scene: PackedScene in [
		theme.bullet, theme.bullet_impact, theme.protection, theme.bonus_star, theme.frozen, theme.stopped,
	]:
		_warm_up_models.add_child(scene.instantiate())
	for overlay: Material in [theme.flashing_overlay, theme.frozen_overlay]:
		var enemy: Node3D = theme.enemy_basic.instantiate()
		_warm_up_models.add_child(enemy)
		_set_overlay(enemy, overlay)
	var improved: Node3D = theme.enemy_basic.instantiate()
	_warm_up_models.add_child(improved)
	_set_material(improved, theme.enemy_star_materials[0])
	# The models of players and enemies differ in what their vertices hold.
	for index: int in 2:
		var player: Node3D = theme.player_tank(index, 0).instantiate()
		_warm_up_models.add_child(player)
		_set_overlay(player, theme.frozen_overlay)
	# With everything that is hidden at first.
	var board: Node3D = theme.player_board.instantiate()
	for part: Node3D in board.find_children("*", "Node3D", true, false):
		part.show()
	_warm_up_models.add_child(board)
	var lives: Label3D = board.get_node("Lives")
	lives.text = "0123456789"
	lives.modulate.a = 0.0
	lives.outline_modulate.a = 0.0
	# This text is drawn over everything, so it is made transparent. All of them, because letters are prepared one by one.
	var popup: Label3D = theme.points_popup.instantiate()
	popup.text = "+0123456789"
	popup.modulate.a = 0.0
	popup.outline_modulate.a = 0.0
	_warm_up_models.add_child(popup)
	var sign_of_life: Node3D = theme.life_popup.instantiate()
	for part: Node3D in sign_of_life.find_children("*", "SpriteBase3D", true, false) + sign_of_life.find_children("*", "Label3D", true, false):
		part.set("modulate", Color.TRANSPARENT)
		part.set("outline_modulate", Color.TRANSPARENT)
	_warm_up_models.add_child(sign_of_life)
	add_child(_warm_up_models)


func _show_base() -> void:
	_shown_base_alive = _simulation.field.base_alive
	var scene: PackedScene = theme.base_intact if _shown_base_alive else theme.base_destroyed
	_base = scene.instantiate()
	_base.position = to_world(_simulation.field.base_position + Vector2i.ONE * Field.HALF_TILE)
	add_child(_base)
