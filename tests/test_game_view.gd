extends "res://tests/support/core_test.gd"
## View. Without a window Godot does not store MultiMesh item transforms, so for terrain
## only the items that the layer considers visible are checked.

const PLACEHOLDER: String = "res://game/assets/themes/placeholder/placeholder.tres"
const DIORAMA: String = "res://game/assets/themes/diorama/diorama.tres"
const BotSource: GDScript = preload("res://tests/support/bot_source.gd")

var view: GameView


func test_bullet_node_follows_bullet_and_disappears() -> void:
	start(Vector2i(10, 10) * HALF, Direction.UP)
	_open()
	await _finish_warm_up()
	for tick: int in 60:
		_step()
	await tree.process_frame
	var nodes: int = view.get_child_count()
	shoot()
	view.refresh()
	check_eq(_nodes_of(view.theme.bullet).size(), 1, "bullet is shown")
	for node: Node3D in _nodes_of(view.theme.bullet):
		check_eq(node.position, GameView.to_world(simulation.bullets[0].position, GameView.BULLET_HEIGHT), "bullet position")
	wait_for_hits()
	view.refresh()
	await tree.process_frame
	check_eq(_nodes_of(view.theme.bullet).size(), 0, "the bullet is gone")
	for tick: int in 60:
		_step()
	await tree.process_frame
	check_eq(view.get_child_count(), nodes, "nothing is left of the shot")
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
	check_eq(_nodes_of(theme.player_tanks[0]).size(), 1, "the player looks different")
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


func test_effects_last_for_their_time() -> void:
	for path: String in [PLACEHOLDER, DIORAMA]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
		_open(path)
		var theme: VisualTheme = view.theme
		# The test moves the player away from where it appeared.
		await _check_effect(theme.spawn_effect, theme.spawn_effect_seconds, [Vector2i(9, 25) * HALF, enemy.center()])
		aim_at(enemy)
		_step()
		await _check_effect(theme.explosion, theme.explosion_seconds, [enemy.center()])
		simulation.bonuses = [Bonus.new(0, Bonus.Type.STAR, simulation.tanks[0].position + Vector2i(0, -100))]
		var center: Vector2i = simulation.bonuses[0].center()
		_step()
		await _check_effect(theme.bonus_pickup, theme.bonus_pickup_seconds, [center])
		add_bullet(Tank.Team.PLAYER, Vector2i(24, 10) * HALF, Direction.RIGHT)
		center = wait_for_hits()[0].position
		view.refresh()
		await _check_effect(theme.bullet_impact, theme.bullet_impact_seconds, [center])
		# The battle is over, but the explosion goes on.
		_hit_base()
		check_eq(simulation.state, Simulation.State.GAME_OVER, "base destroyed")
		await _check_effect(theme.base_explosion, theme.base_explosion_seconds, [Vector2i(13, 25) * HALF])
		await _close()


func test_bullet_impact_by_surface() -> void:
	put("B", 10, 10, 2, 2)
	put("S", 14, 10, 2, 2)
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var armored: Tank = add_enemy(Vector2i(20, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	var guarded: Tank = add_enemy(Vector2i(20, 14) * HALF, Direction.UP)
	guarded.protection_left = 1000
	_open(DIORAMA)
	view.refresh()
	for case: Array in [
		[GameEvent.Surface.BRICK, Vector2i(9, 11)], [GameEvent.Surface.STEEL, Vector2i(13, 11)],
		[GameEvent.Surface.BORDER, Vector2i(25, 2)],
		[GameEvent.Surface.TANK, Vector2i(19, 11)], [GameEvent.Surface.TANK, Vector2i(19, 15)],
	]:
		add_bullet(Tank.Team.PLAYER, case[1] * HALF, Direction.RIGHT)
		var hits: Array[GameEvent] = wait_for_hits()
		check_eq(surfaces(hits), [case[0]], "surface")
		_check_impacts(hits.map(func(hit: GameEvent) -> Vector2i: return hit.position), "surface %d" % case[0])
	add_bullet(Tank.Team.PLAYER, Vector2i(4, 2) * HALF, Direction.RIGHT)
	add_bullet(Tank.Team.ENEMY, Vector2i(8, 2) * HALF, Direction.LEFT)
	var pair: Array[GameEvent] = wait_for_hits()
	check_eq(surfaces(pair), [GameEvent.Surface.BULLET, GameEvent.Surface.BULLET], "bullets meet")
	_check_impacts(pair.map(func(hit: GameEvent) -> Vector2i: return hit.position), "bullets")
	check_eq(armored.hits_left, 3, "the armored tank survived")
	_hit_base()
	check_eq(events_of(GameEvent.Type.BULLET_HIT)[0].surface, GameEvent.Surface.BASE, "the base is hit")
	_check_impacts([], "base")
	await _close()


func test_destroyed_tank_has_no_impact() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	_open(DIORAMA)
	view.refresh()
	# In the same tick: a bullet from every side at one enemy, and one more at another enemy that survives.
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
	var armored: Tank = add_enemy(Vector2i(13, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	for direction: int in 4:
		# Off the center as far as a bullet still touches the tank.
		var aside: Vector2i = Direction.VECTORS[(direction + 1) % 4] * (HALF + Bullet.HALF_WIDTH - 1)
		add_bullet(Tank.Team.PLAYER, enemy.center() - Direction.VECTORS[direction] * HALF + aside, direction)
	add_bullet(Tank.Team.PLAYER, armored.center() + Vector2i(HALF, 0), Direction.LEFT)
	wait(1)
	check_eq(events_of(GameEvent.Type.TANK_DESTROYED).size(), 1, "one tank is destroyed")
	check_eq(events_of(GameEvent.Type.BULLET_HIT).size(), 5, "all bullets hit")
	_check_impacts([armored.center() + Vector2i(HALF, 0)], "only at the other tank")
	await _close()


## The tanks stand side by side, and both bullets stop on the line between them.
func test_impact_at_tank_next_to_destroyed_one() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	_open(DIORAMA)
	view.refresh()
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
	var guarded: Tank = add_enemy(Vector2i(12, 10) * HALF, Direction.UP)
	guarded.protection_left = 1000
	var border: Vector2i = Vector2i(12 * HALF, 12 * HALF)
	add_bullet(Tank.Team.PLAYER, border - Vector2i(Bullet.HALF_WIDTH, 0), Direction.UP)
	add_bullet(Tank.Team.PLAYER, border + Vector2i(Bullet.HALF_WIDTH, 0), Direction.UP)
	wait(1)
	check_eq(events_of(GameEvent.Type.TANK_DESTROYED).map(func(event: GameEvent) -> int: return event.tank_id), [enemy.id], "one tank")
	_check_impacts([border + Vector2i(Bullet.HALF_WIDTH, 0)], "at the protected tank")
	await _close()


func test_protection_is_visible_while_it_lasts() -> void:
	simulation = Simulation.new(stage, balance, make_generator())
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


func test_player_tank_shows_stars() -> void:
	var player: Tank = start(Vector2i(4, 10) * HALF, Direction.RIGHT)
	_open(DIORAMA)
	var nodes: int = view.get_child_count()
	for stars: int in [0, 1, 2, 3, 1]:
		player.stars = stars
		drive(Direction.RIGHT)
		view.refresh()
		for level: int in 4:
			var shown: Array[Node3D] = _nodes_of(view.theme.player_tanks[level])
			check_eq(shown.size(), 1 if level == stars else 0, "look of level %d with %d stars" % [level, stars])
			for node: Node3D in shown:
				check_eq(node.position, GameView.to_world(player.center()), "place with %d stars" % stars)
				check(is_zero_approx(angle_difference(node.rotation.y, -PI / 2.0)), "direction with %d stars" % stars)
		check_eq(view.get_child_count(), nodes, "no extra nodes with %d stars" % stars)
	await _close()


## Every hit shows: the look of the lower level and an impact, but no explosion.
func test_hit_takes_a_star_from_the_look() -> void:
	var player: Tank = start(Vector2i(4, 10) * HALF, Direction.RIGHT, 3)
	_open(DIORAMA)
	for left: int in [2, 1, 0]:
		aim_at(player)
		wait(1)
		view.refresh()
		for level: int in 4:
			check_eq(_nodes_of(view.theme.player_tanks[level]).size(), 1 if level == left else 0, "look %d with %d stars left" % [level, left])
		check_eq(_nodes_of(view.theme.bullet_impact).size(), 3 - left, "impacts with %d stars left" % left)
		check(_nodes_of(view.theme.explosion).is_empty(), "no explosion with %d stars left" % left)
	await _close()


func test_respawned_player_has_first_look() -> void:
	var player: Tank = start(Vector2i(4, 10) * HALF, Direction.RIGHT)
	_open(DIORAMA)
	player.stars = 3
	wait(1)
	view.refresh()
	check_eq(_nodes_of(view.theme.player_tanks[3]).size(), 1, "3 stars")
	player.stars = 0
	aim_at(player)
	for tick: int in balance.respawn_delay + 3:
		wait(1)
		view.refresh()
	await tree.process_frame
	check(simulation.players[0].tank != null and simulation.players[0].tank != player, "a new tank")
	check_eq(_nodes_of(view.theme.player_tanks[3]).size(), 0, "the old tank is gone")
	check_eq(_nodes_of(view.theme.player_tanks[0]).size(), 1, "no stars")
	check_eq(_nodes_of(view.theme.protection).size(), 1, "protected")
	await _close()


func test_new_look_keeps_smooth_motion() -> void:
	var player: Tank = start(Vector2i(0, 10) * HALF, Direction.RIGHT)
	player.protection_left = 1000
	_open(DIORAMA)
	# Protection moves together with the tank and is never replaced, so it shows where the tank must be.
	var protection: Node3D = _nodes_of(view.theme.protection)[0]
	var between_ticks: int = 0
	for step: int in 12:
		await tree.physics_frame
		var before: Vector3 = protection.position
		player.stars = step % 4
		player.position.x += TILE
		player.direction = step % 2
		view.refresh()
		await tree.process_frame
		var shown: Transform3D = protection.get_global_transform_interpolated()
		if not shown.origin.is_equal_approx(before) and not shown.origin.is_equal_approx(protection.position):
			between_ticks += 1
		var tank: Node3D = _nodes_of(view.theme.player_tanks[player.stars])[0]
		check(tank.get_global_transform_interpolated().is_equal_approx(shown), "no jump in step %d" % step)
		check_eq(_nodes_of(view.theme.protection), [protection] as Array[Node3D], "the same protection in step %d" % step)
	check(between_ticks > 0, "frames between ticks were checked")
	await _close()


func test_every_bonus_has_own_look() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	_open()
	wait(1)
	await _finish_warm_up()
	var theme: VisualTheme = view.theme
	var scenes: Array[PackedScene] = [
		theme.bonus_star, theme.bonus_grenade, theme.bonus_clock, theme.bonus_shovel, theme.bonus_tank, theme.bonus_helmet,
	]
	var nodes: int = view.get_child_count()
	for type: int in Bonus.Type.size():
		simulation.bonuses = [Bonus.new(type, type as Bonus.Type, Vector2i(10, type) * HALF)]
		view.refresh()
		await tree.process_frame
		check_eq(view.get_child_count(), nodes + 1, "the one before is gone")
		var shown: Array[Node3D] = _nodes_of(scenes[type])
		check_eq(shown.size(), 1, "look of bonus %d" % type)
		check_eq(shown[0].position, GameView.to_world(simulation.bonuses[0].center()), "its place")
	simulation.bonuses.clear()
	view.refresh()
	await tree.process_frame
	check_eq(view.get_child_count(), nodes, "the bonus is gone")
	await _close()


## Two of the same kind among them. Taking one leaves the nodes of the others alone.
func test_all_bonuses_are_shown() -> void:
	for path: String in [PLACEHOLDER, DIORAMA]:
		var tank: Tank = start(Vector2i(0, 24) * HALF, Direction.UP)
		_open(path)
		simulation.bonuses = [
			Bonus.new(0, Bonus.Type.STAR, Vector2i(4, 4) * HALF), Bonus.new(1, Bonus.Type.CLOCK, Vector2i(10, 4) * HALF),
			Bonus.new(2, Bonus.Type.STAR, Vector2i(16, 4) * HALF), Bonus.new(3, Bonus.Type.TANK, Vector2i(18, 4) * HALF),
		]
		_step()
		await _finish_warm_up()
		var stars: Array[Node3D] = _nodes_of(view.theme.bonus_star)
		check_eq(stars.map(func(node: Node3D) -> Vector3: return node.position), [
			GameView.to_world(Vector2i(5, 5) * HALF), GameView.to_world(Vector2i(17, 5) * HALF),
		], "both stars: " + path)
		var others: Array[Node3D] = [_nodes_of(view.theme.bonus_clock)[0], _nodes_of(view.theme.bonus_tank)[0]]
		tank.position = Vector2i(4, 4) * HALF
		_step()
		await tree.process_frame
		check_eq(_nodes_of(view.theme.bonus_star), [stars[1]] as Array[Node3D], "the other star is the same node: " + path)
		check_eq([_nodes_of(view.theme.bonus_clock), _nodes_of(view.theme.bonus_tank)], [[others[0]], [others[1]]], "so are the others: " + path)
		# Two at once: an effect and points for each.
		tank.position = Vector2i(17, 4) * HALF
		_step()
		await tree.process_frame
		check_eq([_nodes_of(view.theme.bonus_star).size(), _nodes_of(view.theme.bonus_tank).size()], [0, 0], "both are gone: " + path)
		check_eq(_nodes_of(view.theme.bonus_clock), [others[0]] as Array[Node3D], "only the clock is left: " + path)
		check_eq(_nodes_of(view.theme.bonus_pickup).size(), 3, "an effect for every one taken: " + path)
		check_eq(_nodes_of(view.theme.points_popup).size(), 3, "points for every one taken: " + path)
		await _close()


func test_points_are_shown_where_they_are_gained() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP, Tank.EnemyType.FAST)
	_open()
	aim_at(enemy)
	simulation.bullets[0].player = simulation.players[0]
	simulation.bonuses = [Bonus.new(0, Bonus.Type.GRENADE, simulation.players[0].tank.position)]
	add_enemy(Vector2i(20, 10) * HALF, Direction.UP)
	wait(1)
	view.refresh()
	var popups: Array[Node3D] = _nodes_of(view.theme.points_popup)
	check_eq(popups.map(func(popup: Label3D) -> String: return popup.text), ["+200", "+500"], "nothing for the grenade")
	check_eq(popups[0].position, GameView.to_world(enemy.center(), GameView.POPUP_HEIGHT), "at the enemy")
	for tick: int in 60:
		wait(1)
		view.refresh()
	await tree.process_frame
	check_eq(_nodes_of(view.theme.points_popup).size(), 0, "gone after a while")
	await _close()


## Under the points, one sign for every life, from the tank bonus as well. The life for the player who is out is seen, too.
func test_sign_of_a_life() -> void:
	for theme: String in [PLACEHOLDER, DIORAMA]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var player: Player = simulation.players[0]
		player.score = balance.extra_life_score - 700
		_open(theme)
		var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP, Tank.EnemyType.FAST)
		aim_at(enemy)
		simulation.bullets[0].player = player
		simulation.bonuses = [Bonus.new(0, Bonus.Type.TANK, player.tank.position)]
		_step()
		var texts: Array = _nodes_of(view.theme.points_popup).map(func(popup: Label3D) -> Array: return [popup.text, popup.position])
		var at_enemy: Vector3 = GameView.to_world(enemy.center(), GameView.POPUP_HEIGHT)
		var at_player: Vector3 = GameView.to_world(player.tank.center(), GameView.POPUP_HEIGHT)
		var line: Vector3 = Vector3(0, 0, GameView.POPUP_LINE)
		check_eq(texts, [
			["+200", at_enemy], ["+500", at_player],
		], "the points")
		var signs: Array[Node3D] = _nodes_of(view.theme.life_popup)
		check_eq(signs.map(func(popup: Node3D) -> Vector3: return popup.position), [at_player + line, at_player + line * 2], "one for the points, one for the bonus")
		check((signs[0].get_node("Heart") as Sprite3D).texture != null and (signs[0].get_node("Text") as Label3D).text == "+1", "a heart and +1")
		for tick: int in 95:
			_step()
		await tree.process_frame
		check_eq(_nodes_of(view.theme.life_popup).size(), 0, "the signs are gone after a while")
		check_eq(_nodes_of(view.theme.points_popup).size(), 0, "gone after a while")
		await _close()


func test_flashing_and_frozen_enemies() -> void:
	for path: String in [PLACEHOLDER, DIORAMA]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var carrier: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
		carrier.is_flashing = true
		var usual: Tank = add_enemy(Vector2i(20, 10) * HALF, Direction.LEFT)
		_open(path)
		var theme: VisualTheme = view.theme
		var player: Tank = simulation.players[0].tank
		_check_state(carrier, theme.flashing_overlay, false, "carrier: " + path)
		_check_state(usual, null, false, "usual: " + path)
		simulation.freeze_left = 3
		_step()
		_check_state(carrier, theme.flashing_overlay, true, "frozen carrier: " + path)
		_check_state(usual, theme.frozen_overlay, true, "frozen: " + path)
		_check_state(player, null, false, "the player: " + path)
		await tree.process_frame
		aim_at(carrier)
		_step()
		check_eq(carrier.hits_left, 3, "the carrier is hit")
		_check_state(carrier, theme.frozen_overlay, true, "frozen, new model: " + path)
		_step()
		check_eq(simulation.freeze_left, 0, "the clock is over")
		_check_state(carrier, null, false, "usual again: " + path)
		_check_state(usual, null, false, "thawed: " + path)
		await tree.process_frame
		check_eq(_nodes_of(theme.frozen).size(), 0, "no ice left: " + path)
		await _close()


func test_state_survives_new_model() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	_open(DIORAMA)
	var theme: VisualTheme = view.theme
	enemy.is_flashing = true
	for hits: int in [4, 3, 2, 1]:
		enemy.hits_left = hits
		view.refresh()
		_check_state(enemy, theme.flashing_overlay, false, "flashing with %d hits left" % hits)
	enemy.is_flashing = false
	simulation.freeze_left = 1000
	for hits: int in [4, 3, 2, 1]:
		enemy.hits_left = hits
		view.refresh()
		_check_state(enemy, theme.frozen_overlay, true, "frozen with %d hits left" % hits)
	await _close()


## The red stays through hits, flashing and ice.
func test_improved_enemy_is_red() -> void:
	for path: String in [PLACEHOLDER, DIORAMA]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var armored: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
		var rapid: Tank = add_enemy(Vector2i(20, 10) * HALF, Direction.UP, Tank.EnemyType.RAPID_FIRE)
		armored.is_flashing = true
		_open(path)
		var reds: Array[Material] = view.theme.enemy_star_materials
		for tank: Tank in [armored, rapid]:
			check(not _materials(tank).any(func(material: Material) -> bool: return reds.has(material)), "gray at first: " + path)
		for case: Array in [[armored, [0, 1, 2, 2]], [rapid, [1, 2, 2]]]:
			for index: int in case[1]:
				simulation.bonuses = [Bonus.new(0, Bonus.Type.STAR, (case[0] as Tank).position)]
				_step()
				for material: Material in _materials(case[0]):
					check(material == reds[index], "red %d of type %d: %s" % [index + 1, (case[0] as Tank).enemy_type, path])
		_check_state(armored, view.theme.flashing_overlay, false, "still flashing: " + path)
		simulation.freeze_left = 1000
		for hits: int in [3, 2, 1]:
			aim_at(armored)
			_step()
			simulation.bonuses.clear()
			check_eq(armored.hits_left, hits, "hit")
			for material: Material in _materials(armored):
				check(material == reds[2], "red with %d hits left: %s" % [hits, path])
			_check_state(armored, view.theme.frozen_overlay, true, "frozen: " + path)
		var reserve: EnemyReserve = view.get("_reserve")
		for mesh: MultiMeshInstance3D in reserve.find_children("*", "MultiMeshInstance3D", true, false):
			check(not reds.has(mesh.material_override), "the reserve stays gray: " + path)
		await _close()


## Taken by an enemy: the pickup effect without points, ice around the players, protection around the enemy.
func test_bonuses_of_enemies_are_shown() -> void:
	for path: String in [PLACEHOLDER, DIORAMA]:
		start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
		var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
		_open(path)
		simulation.bonuses = [Bonus.new(0, Bonus.Type.CLOCK, enemy.position)]
		_step()
		check_eq(_nodes_of(view.theme.bonus_pickup).size(), 1, "pickup effect: " + path)
		check_eq(_nodes_of(view.theme.points_popup).size(), 0, "no points: " + path)
		for player: Player in simulation.players:
			_check_state(player.tank, view.theme.frozen_overlay, true, "frozen player: " + path)
		_check_state(enemy, null, false, "the enemy moves: " + path)
		while simulation.players_freeze_left > 0:
			_step()
		_check_state(simulation.players[0].tank, null, false, "free again: " + path)
		simulation.bonuses = [Bonus.new(1, Bonus.Type.HELMET, enemy.position)]
		_step()
		check_eq(_nodes_of(view.theme.protection).map(func(node: Node3D) -> Vector3: return node.position), [GameView.to_world(enemy.center())], "helmet: " + path)
		simulation.players[0].tank.stars = 2
		simulation.bonuses = [Bonus.new(2, Bonus.Type.GRENADE, enemy.position)]
		_step()
		var boards: Array[Node3D] = (view.get("_player_boards") as PlayerBoards).get("_boards")
		check_eq(boards.map(func(board: Node3D) -> String: return (board.get_node("Lives") as Label3D).text), ["3", "2"], "lives on the boards: " + path)
		check_eq((boards[0].get_node("Stars/Star2") as Node3D).visible, false, "a star less on the board: " + path)
		await _close()


## Gone at once, blinks before the end, then complete except under a tank.
func test_wall_is_gone_and_comes_back() -> void:
	put("B", 11, 23, 4, 3)
	put("E", 12, 24, 2, 2)
	balance.open_wall_time = 200
	start(Vector2i(4, 10) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 4) * HALF, Direction.UP)
	_open()
	simulation.bonuses = [Bonus.new(0, Bonus.Type.SHOVEL, enemy.position)]
	_step()
	_check_terrain("no wall")
	var bricks: TerrainLayer = view.get("_bricks")
	check(not bricks.has(Vector2i(22, 46)), "hidden")
	# On the corner of the wall.
	enemy.position = Vector2i(10, 22) * HALF
	var changes: int = 0
	var was_shown: bool = false
	while simulation.open_wall_left > 1:
		_step()
		var is_shown: bool = bricks.has(Vector2i(28, 46))
		if simulation.open_wall_left > ceili(view.theme.wall_warning_seconds * 60):
			check(not is_shown, "steady with %d ticks left" % simulation.open_wall_left)
		elif is_shown != was_shown:
			changes += 1
		was_shown = is_shown
		check(not bricks.has(Vector2i(22, 46)), "nothing appears in the tank")
	check(changes >= 4, "blinks before the end: %d changes" % changes)
	_step()
	check_eq(cells(22, 46, 8, 1), PackedStringArray(["..BBBBBB"]), "back, but not under the tank")
	_check_terrain("wall is back")
	await _close()


func test_ice_goes_with_destroyed_tank() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
	_open()
	simulation.freeze_left = 1000
	_step()
	check_eq(_nodes_of(view.theme.frozen).size(), 1, "ice")
	aim_at(enemy)
	_step()
	await tree.process_frame
	check_eq(_nodes_of(view.theme.frozen).size(), 0, "no ice without a tank")
	await _close()


func test_steel_wall_blinks_and_turns_into_brick() -> void:
	put("B", 11, 23, 4, 3)
	put("E", 12, 24, 2, 2)
	balance.shovel_time = 200
	start(Vector2i(4, 10) * HALF, Direction.UP)
	# Broken before the battle is shown: the view has to know the wall anyway.
	simulation.field.fill(Vector2i(11, 23), Field.Terrain.EMPTY)
	_open()
	_check_terrain("broken wall")
	simulation.field.remove_brick(47 * Field.GRID + 28)
	view.refresh()
	simulation.bonuses = [Bonus.new(0, Bonus.Type.SHOVEL, simulation.players[0].tank.position)]
	wait(1)
	view.refresh()
	check_eq(cells(22, 46, 2, 2), PackedStringArray(["SS", "SS"]), "steel wall")
	_check_terrain("steel wall")
	var steel: TerrainLayer = view.get("_steel")
	var bricks: TerrainLayer = view.get("_bricks")
	var warning: int = ceili(view.theme.wall_warning_seconds * 60)
	var changes: int = 0
	var was_steel: bool = true
	while simulation.steel_wall_left > 1:
		wait(1)
		view.refresh()
		var shows_steel: bool = steel.has(Vector2i(11, 23))
		check(shows_steel != bricks.has(Vector2i(22, 46)), "either steel or brick")
		if simulation.steel_wall_left > warning:
			check(shows_steel, "steady with %d ticks left" % simulation.steel_wall_left)
		elif shows_steel != was_steel:
			changes += 1
		was_steel = shows_steel
	check(changes >= 4, "blinks before the end: %d changes" % changes)
	wait(1)
	view.refresh()
	check_eq(cells(22, 46, 2, 2), PackedStringArray(["BB", "BB"]), "brick again")
	_check_terrain("restored brick")
	await _close()


func test_restored_items_get_their_place_back() -> void:
	# The dummy renderer keeps no transforms, so the layer's own list is checked.
	var theme: VisualTheme = load(PLACEHOLDER)
	var layer: TerrainLayer = TerrainLayer.new(theme.steel, [Vector2i(1, 2)], 0.5, [], [Vector2i(1, 2), Vector2i(3, 4)])
	check(layer.has(Vector2i(1, 2)) and not layer.has(Vector2i(3, 4)), "a spare place is hidden at first")
	layer.restore(Vector2i(3, 4))
	layer.remove(Vector2i(1, 2))
	check(layer.has(Vector2i(3, 4)) and not layer.has(Vector2i(1, 2)), "shown and hidden")
	var transforms: Array[Transform3D] = layer.get("_transforms")
	var place: Transform3D = transforms[1]
	check_eq([place.origin.x, place.origin.z], [1.75, 2.25], "place of the spare item")
	layer.free()


func test_restart_in_battle_leaves_nothing() -> void:
	put("B", 10, 10, 2, 2)
	put("B", 11, 23, 4, 3)
	put("E", 12, 24, 2, 2)
	var player: Tank = start(Vector2i(10, 16) * HALF, Direction.UP, 2)
	_open(DIORAMA)
	var fresh: Simulation = Simulation.new(stage, balance, make_generator())
	view.show_simulation(fresh)
	var origin: Array[String] = _looks()
	view.show_simulation(simulation)
	var environment: Node3D = _nodes_of(view.theme.environment)[0]
	var armored: Tank = add_enemy(Vector2i(20, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	var basic: Tank = add_enemy(Vector2i(20, 14) * HALF, Direction.UP)
	player.protection_left = 1000
	shoot()
	wait_for_hits()
	view.refresh()
	aim_at(armored)
	aim_at(basic)
	wait(1)
	view.refresh()
	simulation.bonuses = [Bonus.new(0, Bonus.Type.SHOVEL, player.position)]
	add_enemy(Vector2i(20, 18) * HALF, Direction.UP).is_flashing = true
	simulation.freeze_left = 1000
	wait(1)
	view.refresh()
	simulation.bonuses = [Bonus.new(1, Bonus.Type.STAR, Vector2i(2, 2) * HALF)]
	add_bullet(Tank.Team.ENEMY, Vector2i(14, 25) * HALF, Direction.LEFT)
	shoot()
	view.refresh()
	for scene: PackedScene in [
		view.theme.spawn_effect, view.theme.base_explosion, view.theme.bullet_impact, view.theme.bonus_pickup, view.theme.frozen,
		view.theme.player_tanks[2], view.theme.enemy_armored[2], view.theme.explosion, view.theme.protection,
		view.theme.bullet, view.theme.base_destroyed, view.theme.points_popup, view.theme.bonus_star,
	]:
		check(not _nodes_of(scene).is_empty(), "in the battle: " + scene.resource_path)
	fresh = Simulation.new(stage, balance, make_generator())
	view.show_simulation(fresh)
	check_eq(_looks(), origin, "the same nodes as in a new battle")
	check_eq(_nodes_of(view.theme.environment), [environment] as Array[Node3D], "the environment stays")
	simulation = fresh
	_check_terrain("after the restart")
	await _close()


func test_long_battle_leaves_nothing() -> void:
	balance = load("res://game/data/balance.tres")
	stage = load("res://game/data/stages/stage_01.tres")
	var seen: Dictionary[String, bool] = {}
	for path: String in [DIORAMA, PLACEHOLDER]:
		simulation = Simulation.new(stage, balance, make_generator(2))
		_open(path)
		var theme: VisualTheme = view.theme
		var bot: BotSource = BotSource.new(simulation)
		var commands: BattleCommands = BattleCommands.new(simulation, [bot], balance.enemy_behavior, make_generator(1))
		var ticks: int = 0
		while simulation.state == Simulation.State.PLAYING and ticks < 20000:
			simulation.tick(commands.next_commands())
			view.refresh()
			ticks += 1
			# Every type in turn, whatever chance brings.
			if ticks % 400 == 0 and simulation.players[0].tank != null:
				var type: Bonus.Type = (ticks / 400 % Bonus.Type.size()) as Bonus.Type
				simulation.bonuses.append(Bonus.new(1000 + ticks, type, simulation.players[0].tank.position))
			if ticks % 20 == 0:
				await tree.process_frame
				for look: String in _looks():
					seen[look] = true
		check(simulation.state != Simulation.State.PLAYING, "the battle ended")
		# After the outcome nothing happens any more, only the effects end.
		for tick: int in 200:
			_step()
		await tree.process_frame
		var expected: Array[String] = ["", "", "", "", "", "", "", "", theme.environment.resource_path]
		expected.append((theme.base_intact if simulation.field.base_alive else theme.base_destroyed).resource_path)
		for tank: Tank in simulation.tanks:
			expected.append((view.call("_tank_scene", tank) as PackedScene).resource_path)
			if tank.protection_left > 0:
				expected.append(theme.protection.resource_path)
			if simulation.is_frozen(tank):
				expected.append(theme.frozen.resource_path)
		for bullet: Bullet in simulation.bullets:
			expected.append(theme.bullet.resource_path)
		for bonus: Bonus in simulation.bonuses:
			expected.append(theme.bonus(bonus.type).resource_path)
		expected.sort()
		check_eq(_looks(), expected, "only what is in the simulation: " + path)
		for scene: PackedScene in [theme.explosion, theme.bullet_impact, theme.bonus_pickup, theme.frozen, theme.protection]:
			check(seen.has(scene.resource_path), "it was in the battle: " + scene.resource_path)
		await _close()


func test_warm_up_is_hidden_and_ends() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	for path: String in [PLACEHOLDER, DIORAMA]:
		_open(path)
		var theme: VisualTheme = view.theme
		var models: Node3D = view.get("_warm_up_models")
		var overlays: Array[Material] = []
		var materials: Array[Material] = []
		var looks: Array[String] = []
		for model: Node3D in models.get_children():
			looks.append(model.scene_file_path)
			for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				var top: AABB = mesh.global_transform * mesh.get_aabb().merge(mesh.custom_aabb)
				check(top.end.y < 0.0, "under the ground: %s in %s" % [mesh.name, model.name])
				if mesh.material_overlay != null and not overlays.has(mesh.material_overlay):
					overlays.append(mesh.material_overlay)
				materials.append(mesh.material_override)
			if model is Label3D:
				check_eq([(model as Label3D).modulate.a, (model as Label3D).outline_modulate.a], [0.0, 0.0], "invisible text")
		check_eq(overlays, [theme.flashing_overlay, theme.frozen_overlay] as Array[Material], "overlays")
		check(materials.has(theme.enemy_star_materials[0]), "red of an improved enemy")
		for index: int in 2:
			check(looks.has(theme.player_tank(index, 0).resource_path), "a frozen player %d" % index)
		for scene: PackedScene in [theme.bullet, theme.bullet_impact, theme.protection, theme.bonus_star, theme.frozen, theme.stopped, theme.player_board, theme.points_popup, theme.life_popup]:
			check(looks.has(scene.resource_path), "warmed up: " + scene.resource_path)
		view.refresh()
		check(is_instance_valid(models), "stays until it is drawn")
		await _finish_warm_up()
		check(not is_instance_valid(models), "removed")
		view.show_simulation(simulation)
		check(not is_instance_valid(view.get("_warm_up_models")), "not again after a restart")
		await _close()


func test_theme_brings_its_environment() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	_open(PLACEHOLDER)
	var placeholder: VisualTheme = view.theme
	var diorama: VisualTheme = load(DIORAMA)
	check_eq(_nodes_of(placeholder.environment).size(), 1, "environment of the first theme")
	view.theme = diorama
	view.show_simulation(simulation)
	check_eq(_nodes_of(placeholder.environment).size(), 0, "the first one is removed")
	check_eq(_nodes_of(diorama.environment).size(), 1, "environment of the second theme")
	check_eq(view.find_children("*", "WorldEnvironment", true, false).size(), 1, "one sky")
	check_eq(view.find_children("*", "DirectionalLight3D", true, false).size(), 1, "one sun")
	for look: String in _looks():
		check(not look.contains("placeholder"), "left behind: " + look)
	await _close()


## In every frame the tracks are as far as the tank on the screen, also between two ticks and when the distance begins again.
func test_tracks_run_with_the_tank() -> void:
	for direction: int in 4:
		start(Vector2i(12, 12) * HALF, direction)
		_open(DIORAMA)
		var from: Vector3 = GameView.to_world(simulation.tanks[0].center())
		var forward: Vector2i = Direction.VECTORS[direction]
		var between_ticks: int = 0
		for tick: int in 50:
			await _play({0: TankCommand.new(direction, false)})
			var place: Vector3 = _tank_node(0).get_global_transform_interpolated().origin
			var driven: float = (place - from).dot(Vector3(forward.x, 0, forward.y))
			_check_shift(0, driven, "tick %d in direction %d" % [tick, direction])
			if not place.is_equal_approx(_tank_node(0).position):
				between_ticks += 1
		check(simulation.tanks[0].position == Vector2i(12, 12) * HALF + forward * SPEED * 50, "it drove more than 2 tiles")
		check(between_ticks > 5, "frames between ticks were checked")
		await _close()


func test_tracks_stand_when_nothing_drives_them() -> void:
	put("I", 0, 0, 26, 4)
	put("S", 10, 10, 2, 2)
	var player: Tank = start(Vector2i(4, 0) * HALF, Direction.RIGHT)
	var enemy: Tank = add_enemy(Vector2i(20, 14) * HALF, Direction.LEFT)
	_open(DIORAMA)
	var right: Dictionary[int, TankCommand] = {0: TankCommand.new(Direction.RIGHT, false)}
	await _play(right, 10)
	await _pass_tick()
	var driven: float = 10.0 * SPEED / TILE
	_check_shift(0, driven, "driving on ice")
	var place: Vector2i = player.position
	await _play({}, 5)
	await _pass_tick()
	check(player.position.x >= place.x + 4 * SPEED, "it slides")
	_check_shift(0, driven, "sliding")
	await _play({}, 40)
	place = player.position
	await _play({}, 5)
	check_eq(player.position, place, "it stands")
	_check_shift(0, driven, "standing")
	player.stopped_left = 6
	await _play(right, 5)
	await _pass_tick()
	check_eq(player.position, place, "stopped by an ally")
	_check_shift(0, driven, "stopped")
	player.stopped_left = 0
	await _play(right)
	await _pass_tick()
	driven += float(SPEED) / TILE
	_check_shift(0, driven, "it goes on where it was")
	# While it drives, not from a stop.
	place = player.position
	simulation.players_freeze_left = 6
	await _play(right, 5)
	await _pass_tick()
	check(player.is_driving and player.position == place, "frozen")
	_check_shift(0, driven, "frozen")
	simulation.players_freeze_left = 0
	player.position = Vector2i(8, 10) * HALF
	await _play({})
	await _play(right, 5)
	await _pass_tick()
	check(player.is_driving and player.position == Vector2i(8, 10) * HALF, "blocked by steel")
	_check_shift(0, driven, "blocked")
	_check_shift(enemy.id, 0.0, "a tank that has never driven")
	await _close()


func test_tracks_do_not_jump_in_a_turn() -> void:
	# From the direction, to the direction. In a turn to the side the tank snaps to the grid.
	for case: Array in [
		[Direction.RIGHT, Direction.UP, 50], [Direction.RIGHT, Direction.DOWN, 100], [Direction.DOWN, Direction.LEFT, 50],
		[Direction.UP, Direction.RIGHT, 100], [Direction.LEFT, Direction.RIGHT, 0],
	]:
		var player: Tank = start(Vector2i(12, 12) * HALF, case[0])
		player.position += Direction.VECTORS[case[0]].abs() * (case[2] as int)
		_open(DIORAMA)
		var place: Vector2i = player.position
		for tick: int in 3:
			await _play({0: TankCommand.new(case[1], false)})
			for shift: float in _shifts(0):
				check(shift <= (tick + 1.0) * SPEED / TILE + 0.0001, "no jump in %s: %s" % [case, shift])
		await _pass_tick()
		var moved: Vector2i = player.position - place
		var forward: Vector2i = Direction.VECTORS[case[1]]
		check_eq(moved * forward.abs(), forward * SPEED * 3, "driven in %s" % [case])
		check_eq(moved * (Vector2i.ONE - forward.abs()) != Vector2i.ZERO, case[2] != 0, "snapped in %s" % [case])
		_check_shift(0, 3.0 * SPEED / TILE, "after the turn %s" % [case])
		await _close()


func test_tracks_go_on_with_a_new_model() -> void:
	var player: Tank = start(Vector2i(4, 10) * HALF, Direction.RIGHT)
	var enemy: Tank = add_enemy(Vector2i(20, 14) * HALF, Direction.LEFT, Tank.EnemyType.ARMORED)
	_open(DIORAMA)
	var both: Dictionary[int, TankCommand] = {
		player.id: TankCommand.new(Direction.RIGHT, false), enemy.id: TankCommand.new(Direction.LEFT, false),
	}
	await _play(both, 7)
	await _pass_tick()
	var driven: float = 7.0 * SPEED / TILE
	var models: Array[Node3D] = [_tank_node(player.id), _tank_node(enemy.id)]
	# At first standing: nothing but the change can set the value.
	for commands: Dictionary[int, TankCommand] in [{} as Dictionary[int, TankCommand], both]:
		await tree.physics_frame
		player.stars += 1
		aim_at(enemy)
		simulation.tick(commands)
		view.refresh()
		for index: int in 2:
			check(_tank_node([player.id, enemy.id][index]) != models[index], "a new model of tank %d" % index)
			models[index] = _tank_node([player.id, enemy.id][index])
			_check_shift([player.id, enemy.id][index], driven, "right after the change of tank %d" % index)
		await _pass_tick()
		driven += float(SPEED) / TILE if not commands.is_empty() else 0.0
		for id: int in [player.id, enemy.id]:
			_check_shift(id, driven, "after the change of tank %d" % id)
	await _close()


func test_tracks_begin_anew_in_a_new_battle() -> void:
	var command: Dictionary[int, TankCommand] = {0: TankCommand.new(Direction.UP, false)}
	start(Vector2i(4, 20) * HALF, Direction.UP)
	_open(DIORAMA)
	await _play(command, 7)
	# Another place with the same id is no driving.
	start(Vector2i(4, 10) * HALF, Direction.UP)
	view.show_simulation(simulation)
	check_eq((view.get("_tracks") as Dictionary).keys(), [0], "only the new tank")
	_check_shift(0, 0.0, "a new tank")
	await _play(command, 2)
	await _pass_tick()
	_check_shift(0, 2.0 * SPEED / TILE, "from the start")
	simulation.tanks.clear()
	view.refresh()
	check((view.get("_tracks") as Dictionary).is_empty(), "nothing is left of a tank that is gone")
	await _close()


## Without ticks, as in a pause, there is nothing between two ticks either.
func test_tracks_stand_without_ticks() -> void:
	start(Vector2i(4, 20) * HALF, Direction.UP)
	_open(DIORAMA)
	await _play({0: TankCommand.new(Direction.UP, false)}, 7)
	await tree.physics_frame
	for frame: int in 10:
		await _end_of_frame()
		_check_shift(0, 7.0 * SPEED / TILE, "frame %d" % frame)
	await _close()


## Materials without tracks do not mind.
func test_tracks_in_theme_without_them() -> void:
	start(Vector2i(4, 20) * HALF, Direction.UP)
	_open(PLACEHOLDER)
	await _play({0: TankCommand.new(Direction.UP, false)}, 7)
	await _pass_tick()
	_check_shift(0, 7.0 * SPEED / TILE, "set all the same")
	await _close()


func _finish_warm_up() -> void:
	for frame: int in 3:
		await tree.process_frame
	view.refresh()


func _step() -> void:
	wait(1)
	view.refresh()


## Ticks of the battle, each in a tick of the engine, up to the end of the first frame after the last one.
func _play(commands: Dictionary[int, TankCommand], ticks: int = 1) -> void:
	for tick: int in ticks:
		await tree.physics_frame
		simulation.tick(commands)
		view.refresh()
	await _end_of_frame()


## A tick of the engine without one of the battle: everything has arrived where it belongs.
func _pass_tick() -> void:
	await tree.physics_frame
	await _end_of_frame()


## After `_process` of all nodes. Timers come after them.
func _end_of_frame() -> void:
	await tree.create_timer(0.0).timeout


func _tank_node(id: int) -> Node3D:
	return (view.get("_tanks") as Dictionary[int, Node3D])[id]


## How far the tracks have run, for every mesh of the tank.
func _shifts(id: int) -> Array[float]:
	var meshes: Array[Node] = _tank_node(id).find_children("*", "MeshInstance3D", true, false)
	check(not meshes.is_empty(), "the tank has meshes")
	var result: Array[float] = []
	for mesh: MeshInstance3D in meshes:
		# null if nothing was set and the material does not know it.
		var shift: Variant = mesh.get_instance_shader_parameter(&"track_shift")
		result.append(shift if shift != null else 0.0)
	return result


## `driven` in tiles since the start.
func _check_shift(id: int, driven: float, title: String) -> void:
	for value: float in _shifts(id):
		check(value >= 0.0 and value < TankTracks.WRAP, "%f is within the length: %s" % [value, title])
		var error: float = fposmod(value - driven + TankTracks.WRAP / 2.0, TankTracks.WRAP) - TankTracks.WRAP / 2.0
		check(absf(error) < 0.0001, "%f after %f tiles: %s" % [value, driven, title])


## A bullet hits the base from the right.
func _hit_base() -> void:
	add_bullet(Tank.Team.ENEMY, Vector2i(15, 25) * HALF, Direction.LEFT)
	while not simulation.bullets.is_empty():
		_step()


## The effect has just appeared at these places and nowhere else, and it goes on for `seconds`.
func _check_effect(scene: PackedScene, seconds: float, centers: Array[Vector2i]) -> void:
	var nodes: Array[Node3D] = _nodes_of(scene)
	check_eq(
		nodes.map(func(node: Node3D) -> Vector3: return node.position),
		centers.map(func(center: Vector2i) -> Vector3: return GameView.to_world(center)), "places of " + scene.resource_path
	)
	for tick: int in roundi(seconds * 60) - 1:
		_step()
	await tree.process_frame
	check_eq(_nodes_of(scene), nodes, "goes on to the end: " + scene.resource_path)
	_step()
	await tree.process_frame
	check_eq(_nodes_of(scene).size(), 0, "is over: " + scene.resource_path)


## The impacts of this tick stand on the ground at `points`. Removes them.
func _check_impacts(points: Array, title: String) -> void:
	view.refresh()
	var nodes: Array[Node3D] = _nodes_of(view.theme.bullet_impact)
	var expected: Array = points.map(func(point: Vector2i) -> Vector3: return GameView.to_world(point))
	check_eq(nodes.map(func(node: Node3D) -> Vector3: return node.position), expected, "impacts: " + title)
	for tick: int in 60:
		_step()
	for node: Node3D in _nodes_of(view.theme.bullet_impact):
		check(node.is_queued_for_deletion(), "the impact is over: " + title)
		node.free()


## `overlay` is on the tank and nowhere else, the ice stands exactly where the tank does.
func _check_state(tank: Tank, overlay: Material, is_icy: bool, title: String) -> void:
	var tanks: Dictionary[int, Node3D] = view.get("_tanks")
	var node: Node3D = tanks[tank.id]
	var body: MeshInstance3D = node.get_node_or_null("Body")
	check(body != null or view.theme.resource_path == PLACEHOLDER, "the model has a body: " + title)
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		check(mesh.material_overlay == overlay, "overlay of %s: %s" % [mesh.name, title])
	var ice: Array[Node3D] = _nodes_of(view.theme.frozen).filter(func(other: Node3D) -> bool:
		return not other.is_queued_for_deletion() and other.transform.is_equal_approx(node.transform))
	check_eq(ice.size(), 1 if is_icy else 0, "ice: " + title)


## `material_override` of every mesh of the tank.
func _materials(tank: Tank) -> Array[Material]:
	var result: Array[Material] = []
	var tanks: Dictionary[int, Node3D] = view.get("_tanks")
	for mesh: MeshInstance3D in tanks[tank.id].find_children("*", "MeshInstance3D", true, false):
		result.append(mesh.material_override)
	check(not result.is_empty(), "the tank has meshes")
	return result


func _open(theme_path: String = PLACEHOLDER) -> void:
	view = GameView.new()
	view.theme = load(theme_path)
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


## Source scenes of all nodes in the view, sorted. Terrain layers have no scene.
func _looks() -> Array[String]:
	var result: Array[String] = []
	for child: Node in view.get_children():
		result.append(child.scene_file_path)
	result.sort()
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
