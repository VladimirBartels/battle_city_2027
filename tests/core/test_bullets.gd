extends "res://tests/support/core_test.gd"


func test_bullet_starts_at_muzzle_after_turn_and_move() -> void:
	var tank: Tank = start(Vector2i(1280, 1280), Direction.UP)
	drive(Direction.RIGHT, 1, true)
	check_eq(tank.position, Vector2i(1280 + SPEED, 1280), "танк повернул и проехал")
	check_eq(simulation.bullets[0].direction, Direction.RIGHT, "направление после поворота")
	check_eq(simulation.bullets[0].position, Vector2i(1280 + SPEED + TILE + SLOW, 1280 + HALF), "полёт в том же тике")
	check_eq(events_of(GameEvent.Type.SHOT_FIRED).size(), 1, "событие выстрела")


func test_terrain_for_bullet() -> void:
	var expected: Dictionary[String, int] = {
		"B": GameEvent.Surface.BRICK, "S": GameEvent.Surface.STEEL,
		"W": GameEvent.Surface.BORDER, "F": GameEvent.Surface.BORDER, "I": GameEvent.Surface.BORDER,
	}
	for symbol: String in expected:
		for direction: int in 4:
			stage = make_stage()
			put(symbol, 10, 10, 2, 2)
			start(Vector2i(10, 10) * HALF - Direction.VECTORS[direction] * TILE * 3, direction)
			shoot()
			check_eq(surfaces(wait_for_hits()), [expected[symbol]], "%s, направление %d" % [symbol, direction])


func test_strip_is_one_cell_deep_and_four_wide() -> void:
	# Стена 3 × 3 клетки, выстрел в середину со всех сторон.
	for direction: int in 4:
		stage = make_stage()
		put("B", 8, 8, 6, 6)
		start(Vector2i(10, 10) * HALF - Direction.VECTORS[direction] * TILE * 3, direction)
		shoot()
		wait_for_hits()
		check_eq(_removed(16, 16, 12), _strip(direction, 1), "направление %d" % direction)


func test_three_stars_strip_is_two_cells_deep() -> void:
	for direction: int in 4:
		stage = make_stage()
		put("B", 8, 8, 6, 6)
		start(Vector2i(10, 10) * HALF - Direction.VECTORS[direction] * TILE * 3, direction, 3)
		shoot()
		wait_for_hits()
		check_eq(_removed(16, 16, 12), _strip(direction, 2), "направление %d" % direction)


func test_deep_strip_is_cut_by_field_edge() -> void:
	# У каждого края остался только крайний слой кирпича, второй слой полосы был бы за полем.
	for direction: int in 4:
		stage = make_stage()
		for area: Rect2i in [Rect2i(10, 0, 2, 1), Rect2i(25, 10, 1, 2), Rect2i(10, 25, 2, 1), Rect2i(0, 10, 1, 2)]:
			fill(stage, "B", area)
		start(Vector2i(10, 10) * HALF, direction, 3)
		var edge: int = Field.GRID - 1 if Direction.is_forward(direction) else 0
		var inner: int = Field.GRID - 2 if Direction.is_forward(direction) else 1
		for lane: int in range(20, 24):
			simulation.field.remove_brick(Field.layer_cell(inner, lane, direction))
		var expected: PackedByteArray = simulation.field.cells.duplicate()
		for lane: int in range(20, 24):
			expected[Field.layer_cell(edge, lane, direction)] = Field.Terrain.EMPTY
		shoot()
		wait_for_hits()
		check(simulation.field.cells == expected, "снят только крайний слой, направление %d" % direction)


func test_strip_starts_at_first_touched_layer() -> void:
	put("B", 10, 10, 2, 2)
	start(Vector2i(10, 16) * HALF, Direction.UP)
	for tick: int in 2:
		shoot()
		wait_for_hits()
	check_eq(cells(20, 20, 4, 4), PackedStringArray(["BBBB", "BBBB", "....", "...."]), "два слоя за два выстрела")


func test_one_cell_leftover_can_be_shot() -> void:
	# Крайняя ячейка пути танка, мимо неё прошёл бы снаряд шириной 2.
	put("B", 10, 10)
	var tank: Tank = start(Vector2i(10, 16) * HALF, Direction.UP)
	for cell: Vector2i in [Vector2i(21, 20), Vector2i(20, 21), Vector2i(21, 21)]:
		simulation.field.remove_brick(cell.y * Field.GRID + cell.x)
	drive(Direction.UP, 100)
	check_eq(tank.position.y, 10 * HALF + CELL, "остаток мешает танку")
	shoot()
	check_eq(cells(20, 20, 1, 1), PackedStringArray(["."]), "остаток сбит")
	drive(Direction.UP, 200)
	check_eq(tank.position.y, 0, "путь свободен")


func test_leftover_is_shot_from_unaligned_tank() -> void:
	# Танк между ячейками касается пяти рядов. Любой кирпич на его пути должен сбиваться.
	put("B", 10, 10, 3, 1)
	var tank: Tank = start(Vector2i(10 * HALF + 10, 11 * HALF), Direction.UP)
	shoot()
	shoot()
	drive(Direction.UP, 5)
	check_eq(tank.position, Vector2i(10 * HALF + 10, 11 * HALF - 5 * SPEED), "танк проехал в проделанный проход")


func test_steel_is_removed_only_by_three_stars() -> void:
	for stars: int in 4:
		stage = make_stage()
		put("S", 9, 10, 4, 2)
		start(Vector2i(10, 16) * HALF, Direction.UP, stars)
		shoot()
		check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.STEEL], "звёзд %d" % stars)
		var bottom: String = "SS....SS" if stars == 3 else "SSSSSSSS"
		check_eq(
			cells(18, 20, 8, 4), PackedStringArray(["SSSSSSSS", "SSSSSSSS", bottom, bottom]), "сталь, звёзд %d" % stars
		)


func test_steel_beside_narrow_path_is_not_touched() -> void:
	# Танк стоит со сдвигом в ячейку: сталь задела бы полоса шириной 4, но не 2.
	put("S", 10, 10)
	start(Vector2i(10 * HALF + CELL, 14 * HALF), Direction.UP)
	shoot()
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.BORDER], "снаряд прошёл мимо стали")


func test_mixed_layer_of_brick_and_steel() -> void:
	for stars: int in [0, 3]:
		stage = make_stage()
		put("B", 10, 10)
		put("S", 11, 10)
		start(Vector2i(10, 16) * HALF, Direction.UP, stars)
		shoot()
		check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.STEEL], "одно событие")
		var expected: PackedStringArray = ["BBSS", "..SS"] if stars == 0 else ["....", "...."]
		check_eq(cells(20, 20, 4, 2), expected, "звёзд %d" % stars)


func test_steel_in_second_layer_is_not_touched() -> void:
	put("B", 10, 11, 2, 1)
	put("S", 10, 10, 2, 1)
	start(Vector2i(10, 16) * HALF, Direction.UP, 3)
	for column: int in range(20, 24):
		simulation.field.remove_brick(23 * Field.GRID + column)
	shoot()
	wait_for_hits()
	check_eq(cells(20, 20, 4, 4), PackedStringArray(["SSSS", "SSSS", "....", "...."]), "глубина 2 только для кирпича")


func test_mixed_layer_of_brick_and_base() -> void:
	put("B", 11, 24, 1, 2)
	start(Vector2i(11, 20) * HALF, Direction.DOWN)
	shoot()
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.BASE], "событие базы")
	check_eq(simulation.field.base_alive, false, "база погибла")
	check_eq(cells(22, 48, 4, 2), PackedStringArray(["..EE", "BBEE"]), "кирпич рядом снят")


func test_point_blank_shot_hits_wall() -> void:
	for direction: int in 4:
		stage = make_stage()
		put("B", 8, 8, 6, 6)
		fill(stage, ".", Rect2i(10, 10, 2, 2))
		start(Vector2i(10, 10) * HALF, direction)
		shoot()
		check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.BRICK], "попадание в том же тике")
		check_eq(simulation.bullets.size(), 0, "снаряд не прошёл стену")
		check_eq(_removed(16, 16, 12).size(), 4, "снята ближняя полоса")


func test_point_blank_at_field_edge() -> void:
	start(Vector2i(0, 0), Direction.UP)
	shoot()
	check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.BORDER], "край поля")


func test_fast_bullet_does_not_skip_thin_wall() -> void:
	# Остаток кирпича толщиной в ячейку при любом сдвиге снаряда относительно сетки.
	for offset: int in CELL:
		stage = make_stage()
		put("B", 10, 6, 2, 1)
		start(Vector2i(10 * HALF, 14 * HALF + offset), Direction.UP, 1)
		for column: int in range(20, 24):
			simulation.field.remove_brick(12 * Field.GRID + column)
		shoot()
		check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.BRICK], "сдвиг %d" % offset)


func test_opposing_bullets_destroy_each_other() -> void:
	# Все сдвиги за один тик встречного движения и обе скорости.
	for enemy_stars: int in 2:
		for gap: int in SLOW + FAST + 1:
			start(Vector2i(0, 1280), Direction.RIGHT)
			add_enemy(Vector2i(TILE * 5 + gap, 1280), Direction.LEFT, enemy_stars)
			shoot([0, 1])
			check_eq(
				surfaces(wait_for_hits()), [GameEvent.Surface.BULLET, GameEvent.Surface.BULLET],
				"зазор %d, звёзд %d" % [gap, enemy_stars]
			)


func test_opposing_point_blank_bullets_destroy_each_other() -> void:
	for gap: int in 5:
		start(Vector2i(0, 1280), Direction.RIGHT, 1)
		add_enemy(Vector2i(TILE + gap, 1280), Direction.LEFT, 1)
		shoot([0, 1])
		var hits: Array = surfaces(events_of(GameEvent.Type.BULLET_HIT))
		check_eq(hits, [GameEvent.Surface.BULLET, GameEvent.Surface.BULLET], "зазор %d" % gap)


func test_cancelled_bullet_does_not_reach_base() -> void:
	# Без встречного снаряда первый долетел бы до базы в этом же тике: до неё 56 долей из 64.
	for with_enemy: bool in [false, true]:
		start(Vector2i(0, 0), Direction.UP)
		_add_bullet(Tank.Team.PLAYER, Vector2i(1480, 3200), Direction.RIGHT)
		if with_enemy:
			_add_bullet(Tank.Team.ENEMY, Vector2i(1456, 3126), Direction.DOWN)
		simulation.tick({})
		var hits: Array = surfaces(events_of(GameEvent.Type.BULLET_HIT))
		if with_enemy:
			check_eq(hits, [GameEvent.Surface.BULLET, GameEvent.Surface.BULLET], "снаряды сбили друг друга")
		else:
			check_eq(hits, [GameEvent.Surface.BASE], "одиночный снаряд долетел")
		check_eq(simulation.field.base_alive, with_enemy, "база")


func test_own_bullet_is_not_caught_after_turn() -> void:
	# Выравнивание при повороте сдвигает танк вперёд дальше, чем успел уйти медленный снаряд.
	for direction: int in 4:
		for turn: int in [(direction + 1) % 4, (direction + 3) % 4]:
			for offset: int in HALF:
				start(Vector2i(1280, 1280) + Direction.VECTORS[direction] * offset, direction)
				drive(direction, 1, true)
				var origin: Vector2i = simulation.bullets[0].position
				drive(turn)
				var title: String = "направление %d, поворот %d, сдвиг %d" % [direction, turn, offset]
				check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [], title)
				if simulation.bullets.size() == 1:
					check_eq(simulation.bullets[0].position, origin + Direction.VECTORS[direction] * SLOW, title)


func test_opposing_bullets_on_far_lines_pass() -> void:
	start(Vector2i(0, 1280), Direction.RIGHT)
	add_enemy(Vector2i(TILE * 8, 1280 + 2 * Bullet.HALF_WIDTH), Direction.LEFT)
	shoot([0, 1])
	check(not surfaces(wait_for_hits()).has(GameEvent.Surface.BULLET), "линии разошлись на ширину снаряда")


func test_wall_between_bullets_protects_them() -> void:
	put("S", 10, 10, 1, 2)
	start(Vector2i(8, 10) * HALF, Direction.RIGHT)
	add_enemy(Vector2i(11, 10) * HALF, Direction.LEFT)
	shoot([0, 1])
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.STEEL, GameEvent.Surface.STEEL], "оба попали в стену")


func test_bullets_of_one_team_pass_each_other() -> void:
	start(Vector2i(0, 1280), Direction.RIGHT, 0, 2)
	simulation.tanks[1].position = Vector2i(TILE * 8, 1280 + HALF)
	simulation.tanks[1].direction = Direction.LEFT
	shoot([0, 1])
	check(not surfaces(wait_for_hits()).has(GameEvent.Surface.BULLET), "снаряды своей команды не сталкиваются")


func test_tank_stops_bullet() -> void:
	put("B", 10, 10, 2, 2)
	start(Vector2i(2, 10) * HALF, Direction.RIGHT)
	add_enemy(Vector2i(8, 10) * HALF, Direction.UP)
	shoot()
	var hits: Array[GameEvent] = wait_for_hits()
	check_eq(surfaces(hits), [GameEvent.Surface.TANK], "попадание в танк")
	check_eq(hits[0].position, Vector2i(8 * HALF, 11 * HALF), "на его кромке")
	check_eq(_removed(20, 20, 4).size(), 0, "кирпич за танком цел")


func test_enemy_bullet_stops_at_another_enemy() -> void:
	put("B", 10, 10, 2, 2)
	start(Vector2i(0, 0), Direction.UP)
	var shooter: Tank = add_enemy(Vector2i(2, 10) * HALF, Direction.RIGHT)
	var target: Tank = add_enemy(Vector2i(8, 10) * HALF, Direction.UP)
	shoot([shooter.id])
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.TANK], "снаряд остановился о другого врага")
	check(simulation.tanks.has(target), "танк не пострадал")
	check_eq(_removed(20, 20, 4).size(), 0, "кирпич за танком цел")


func test_nearer_tank_protects_wall_beside_it() -> void:
	# В шестом тике до танка справа от линии 16 долей, до кирпича слева 32: оба в пределах одного тика.
	put("B", 10, 10)
	start(Vector2i(10 * HALF, 14 * HALF - 32), Direction.UP, 1)
	add_enemy(Vector2i(11 * HALF + 32, 11 * HALF + 16 - TILE), Direction.UP)
	shoot()
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.TANK], "попадание в танк")
	check_eq(cells(20, 20, 2, 2), PackedStringArray(["BB", "BB"]), "кирпич цел")


func test_bullet_limit_by_stars() -> void:
	for stars: int in 4:
		start(Vector2i(0, 12) * HALF, Direction.RIGHT, stars)
		drive(Direction.NONE, 5, true)
		check_eq(simulation.bullets.size(), 1 if stars < 2 else 2, "звёзд %d" % stars)


func test_bullet_speed_by_stars() -> void:
	for stars: int in 4:
		start(Vector2i(0, 12) * HALF, Direction.RIGHT, stars)
		shoot()
		check_eq(simulation.bullets[0].position.x, TILE + (SLOW if stars == 0 else FAST), "звёзд %d" % stars)


func test_next_shot_is_possible_on_tick_after_hit() -> void:
	put("S", 4, 12, 2, 2)
	# До стали 64 доли: снаряд долетает во втором тике и касается её в третьем.
	start(Vector2i(4 * HALF - TILE - CELL, 12 * HALF), Direction.RIGHT)
	var shots: Array[int] = []
	var hit_ticks: Array[int] = []
	for tick: int in 6:
		shoot()
		if not events_of(GameEvent.Type.SHOT_FIRED).is_empty():
			shots.append(tick)
		if not events_of(GameEvent.Type.BULLET_HIT).is_empty():
			hit_ticks.append(tick)
	check_eq(hit_ticks, [2, 5] as Array[int], "тики попаданий")
	check_eq(shots, [0, 3] as Array[int], "выстрел в тике сразу после попадания, не раньше")


## Быстрый снаряд, чей танк уже не на поле.
func _add_bullet(team: Tank.Team, position: Vector2i, direction: int) -> void:
	var bullet: Bullet = Bullet.new()
	bullet.id = simulation.bullets.size()
	bullet.owner_id = -1
	bullet.team = team
	bullet.position = position
	bullet.direction = direction
	bullet.speed = FAST
	bullet.brick_depth = 1
	simulation.bullets.append(bullet)


## Снятые ячейки кирпича в квадрате, который был заполнен целиком.
func _removed(column: int, row: int, size: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in range(row, row + size):
		for x: int in range(column, column + size):
			if simulation.field.terrain_at(x, y) == Field.Terrain.EMPTY and stage.rows[y >> 1][x >> 1] == "B":
				result.append(Vector2i(x, y))
	return result


## Полоса на краю стены 16..27 напротив её середины 20..23.
func _strip(direction: int, depth: int) -> Array[Vector2i]:
	var area: Rect2i
	match direction:
		Direction.UP: area = Rect2i(20, 28 - depth, 4, depth)
		Direction.RIGHT: area = Rect2i(16, 20, depth, 4)
		Direction.DOWN: area = Rect2i(20, 16, 4, depth)
		Direction.LEFT: area = Rect2i(28 - depth, 20, depth, 4)
	var result: Array[Vector2i] = []
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			result.append(Vector2i(x, y))
	return result
