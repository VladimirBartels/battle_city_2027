extends "res://tests/support/core_test.gd"
## View. Without a window Godot does not store MultiMesh item transforms, so for terrain
## only the items that the layer considers visible are checked.

var view: GameView


func test_bullet_node_follows_bullet_and_disappears() -> void:
	start(Vector2i(10, 10) * HALF, Direction.UP)
	_open()
	var nodes: int = view.get_child_count()
	shoot()
	view.refresh()
	check_eq(_nodes_of(view.theme.bullet).size(), 1, "bullet is shown")
	for node: Node3D in _nodes_of(view.theme.bullet):
		check_eq(node.position, GameView.to_world(simulation.bullets[0].position, GameView.BULLET_HEIGHT), "bullet position")
	wait_for_hits()
	view.refresh()
	await tree.process_frame
	check_eq(view.get_child_count(), nodes, "bullet node removed")
	await _close()


func test_destroyed_base_replaces_intact() -> void:
	start(Vector2i(8, 24) * HALF, Direction.RIGHT)
	_open()
	check_eq(_nodes_of(view.theme.base_intact).size(), 1, "intact base")
	check_eq(_nodes_of(view.theme.base_destroyed).size(), 0, "no destroyed base yet")
	shoot()
	wait_for_hits()
	view.refresh()
	check_eq(_nodes_of(view.theme.base_intact).size(), 0, "no intact base any more")
	var destroyed: Array[Node3D] = _nodes_of(view.theme.base_destroyed)
	check_eq(destroyed.size(), 1, "destroyed base")
	for node: Node3D in destroyed:
		check_eq(node.position, Vector3(6.5, 0.0, 12.5), "base position")
	await _close()


func test_destroyed_terrain_is_hidden() -> void:
	put("B", 10, 10)
	put("S", 11, 10)
	put("B", 4, 4, 2, 2)
	start(Vector2i(10, 16) * HALF, Direction.UP, 3)
	_open()
	_check_terrain("before the shot")
	shoot()
	wait_for_hits()
	view.refresh()
	check_eq(cells(20, 20, 4, 2), PackedStringArray(["....", "...."]), "the shot removed brick and steel")
	_check_terrain("after the shot")
	await _close()


func test_every_enemy_type_has_own_look() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	for index: int in 4:
		add_enemy(Vector2i(index * 4, 10) * HALF, Direction.DOWN, index as Tank.EnemyType)
	_open()
	var theme: VisualTheme = view.theme
	var scenes: Array[PackedScene] = [theme.enemy_basic, theme.enemy_fast, theme.enemy_rapid_fire, theme.enemy_armored[3]]
	for index: int in 4:
		var nodes: Array[Node3D] = _nodes_of(scenes[index])
		check_eq(nodes.size(), 1, "one tank of type %d" % index)
		check_eq(nodes[0].position, GameView.to_world(simulation.tanks[index + 1].center()), "its place")
	check_eq(_nodes_of(theme.player_tank).size(), 1, "the player looks different")
	await _close()


func test_armored_tank_shows_hits_left() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.LEFT, Tank.EnemyType.ARMORED)
	_open()
	for hits: int in [4, 3, 2, 1]:
		check_eq(enemy.hits_left, hits, "hits left")
		for index: int in 4:
			var shown: Array[Node3D] = _nodes_of(view.theme.enemy_armored[index])
			check_eq(shown.size(), 1 if index == hits - 1 else 0, "look %d with %d hits left" % [index, hits])
			for node: Node3D in shown:
				check_eq(node.position, GameView.to_world(enemy.center()), "place")
				check(is_zero_approx(angle_difference(node.rotation.y, PI / 2.0)), "direction")
		aim_at(enemy)
		wait(1)
		view.refresh()
		await tree.process_frame
	check_eq(_nodes_of(view.theme.enemy_armored[0]).size(), 0, "destroyed")
	await _close()


func test_effects_appear_and_end() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
	_open()
	check_eq(_nodes_of(view.theme.spawn_effect).size(), 2, "both tanks have just appeared")
	aim_at(enemy)
	wait(1)
	view.refresh()
	var explosions: Array[Node3D] = _nodes_of(view.theme.explosion)
	check_eq(explosions.size(), 1, "explosion")
	check_eq(explosions[0].position, GameView.to_world(enemy.center()), "its place")
	for tick: int in 60:
		wait(1)
		view.refresh()
	await tree.process_frame
	check_eq(_nodes_of(view.theme.explosion).size(), 0, "the explosion is over")
	check_eq(_nodes_of(view.theme.spawn_effect).size(), 0, "the spawn effect is over")
	await _close()


func test_protection_is_visible_while_it_lasts() -> void:
	simulation = Simulation.new(stage, balance)
	_open()
	for tick: int in balance.protection_time:
		check_eq(_nodes_of(view.theme.protection).size(), 1, "protected before tick %d" % tick)
		drive(Direction.UP)
		view.refresh()
	for node: Node3D in _nodes_of(view.theme.protection):
		check(node.is_queued_for_deletion(), "protection is over")
	await tree.process_frame
	check_eq(_nodes_of(view.theme.protection).size(), 0, "protection is removed")
	await _close()


func _open() -> void:
	view = GameView.new()
	view.theme = load("res://game/assets/themes/placeholder/placeholder.tres")
	tree.root.add_child(view)
	view.show_simulation(simulation)


func _close() -> void:
	view.queue_free()
	await tree.process_frame


func _nodes_of(scene: PackedScene) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for child: Node in view.get_children():
		if child.scene_file_path == scene.resource_path:
			result.append(child as Node3D)
	return result


## Visible brick and steel must match the field at every place.
func _check_terrain(title: String) -> void:
	var bricks: TerrainLayer = view.get("_bricks")
	var steel: TerrainLayer = view.get("_steel")
	for row: int in Field.GRID:
		for column: int in Field.GRID:
			var terrain: Field.Terrain = simulation.field.terrain_at(column, row)
			var place: Vector2i = Vector2i(column, row)
			if bricks.has(place) != (terrain == Field.Terrain.BRICK):
				check(false, "%s: brick in cell %s" % [title, place])
			if steel.has(place / 2) != (terrain == Field.Terrain.STEEL):
				check(false, "%s: steel in cell %s" % [title, place])
