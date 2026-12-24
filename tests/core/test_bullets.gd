extends "res://tests/support/core_test.gd"


func test_bullet_starts_at_muzzle_after_turn_and_move() -> void:
	var tank: Tank = start(Vector2i(1280, 1280), Direction.UP)
	drive(Direction.RIGHT, 1, true)
	check_eq(tank.position, Vector2i(1280 + SPEED, 1280), "tank turned and moved")
	check_eq(simulation.bullets[0].direction, Direction.RIGHT, "direction after the turn")
	check_eq(simulation.bullets[0].position, Vector2i(1280 + SPEED + TILE + SLOW, 1280 + HALF), "flies in the same tick")
	check_eq(events_of(GameEvent.Type.SHOT_FIRED).size(), 1, "shot event")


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
			check_eq(surfaces(wait_for_hits()), [expected[symbol]], "%s, direction %d" % [symbol, direction])


func test_strip_is_one_cell_deep_and_four_wide() -> void:
	# A wall of 3 × 3 tiles, shot in the middle from every side.
	for direction: int in 4:
		stage = make_stage()
		put("B", 8, 8, 6, 6)
		start(Vector2i(10, 10) * HALF - Direction.VECTORS[direction] * TILE * 3, direction)
		shoot()
		wait_for_hits()
		check_eq(_removed(16, 16, 12), _strip(direction, 1), "direction %d" % direction)


func test_three_stars_strip_is_two_cells_deep() -> void:
	for direction: int in 4:
		stage = make_stage()
		put("B", 8, 8, 6, 6)
		start(Vector2i(10, 10) * HALF - Direction.VECTORS[direction] * TILE * 3, direction, 3)
		shoot()
		wait_for_hits()
		check_eq(_removed(16, 16, 12), _strip(direction, 2), "direction %d" % direction)


func test_deep_strip_is_cut_by_field_edge() -> void:
	# Only the outermost brick layer is left at each border, the second strip layer would be off the field.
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
		check(simulation.field.cells == expected, "only the outermost layer removed, direction %d" % direction)


func test_strip_starts_at_first_touched_layer() -> void:
	put("B", 10, 10, 2, 2)
	start(Vector2i(10, 16) * HALF, Direction.UP)
	for tick: int in 2:
		shoot()
		wait_for_hits()
	check_eq(cells(20, 20, 4, 4), PackedStringArray(["BBBB", "BBBB", "....", "...."]), "two layers with two shots")


func test_one_cell_leftover_can_be_shot() -> void:
	# The outermost cell of the tank's path, a bullet of width 2 would miss it.
	put("B", 10, 10)
	var tank: Tank = start(Vector2i(10, 16) * HALF, Direction.UP)
	for cell: Vector2i in [Vector2i(21, 20), Vector2i(20, 21), Vector2i(21, 21)]:
		simulation.field.remove_brick(cell.y * Field.GRID + cell.x)
	drive(Direction.UP, 100)
	check_eq(tank.position.y, 10 * HALF + CELL, "the remainder blocks the tank")
	shoot()
	check_eq(cells(20, 20, 1, 1), PackedStringArray(["."]), "the remainder is shot away")
	drive(Direction.UP, 200)
	check_eq(tank.position.y, 0, "the path is clear")


func test_leftover_is_shot_from_unaligned_tank() -> void:
	# A tank between cells touches five lanes. Any brick in its path must be shot away.
	put("B", 10, 10, 3, 1)
	var tank: Tank = start(Vector2i(10 * HALF + 10, 11 * HALF), Direction.UP)
	shoot()
	shoot()
	drive(Direction.UP, 5)
	check_eq(tank.position, Vector2i(10 * HALF + 10, 11 * HALF - 5 * SPEED), "tank drove into the opened passage")


func test_steel_is_removed_only_by_three_stars() -> void:
	for stars: int in 4:
		stage = make_stage()
		put("S", 9, 10, 4, 2)
		start(Vector2i(10, 16) * HALF, Direction.UP, stars)
		shoot()
		check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.STEEL], "star level %d" % stars)
		var bottom: String = "SS....SS" if stars == 3 else "SSSSSSSS"
		check_eq(
			cells(18, 20, 8, 4), PackedStringArray(["SSSSSSSS", "SSSSSSSS", bottom, bottom]), "steel, star level %d" % stars
		)


func test_steel_beside_narrow_path_is_not_touched() -> void:
	# The tank is offset by one cell: a strip of width 4 would touch the steel, width 2 does not.
	put("S", 10, 10)
	start(Vector2i(10 * HALF + CELL, 14 * HALF), Direction.UP)
	shoot()
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.BORDER], "bullet missed the steel")


func test_mixed_layer_of_brick_and_steel() -> void:
	for stars: int in [0, 3]:
		stage = make_stage()
		put("B", 10, 10)
		put("S", 11, 10)
		start(Vector2i(10, 16) * HALF, Direction.UP, stars)
		shoot()
		check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.STEEL], "one event")
		var expected: PackedStringArray = ["BBSS", "..SS"] if stars == 0 else ["....", "...."]
		check_eq(cells(20, 20, 4, 2), expected, "star level %d" % stars)


func test_steel_in_second_layer_is_not_touched() -> void:
	put("B", 10, 11, 2, 1)
	put("S", 10, 10, 2, 1)
	start(Vector2i(10, 16) * HALF, Direction.UP, 3)
	for column: int in range(20, 24):
		simulation.field.remove_brick(23 * Field.GRID + column)
	shoot()
	wait_for_hits()
	check_eq(cells(20, 20, 4, 4), PackedStringArray(["SSSS", "SSSS", "....", "...."]), "depth 2 applies to brick only")


func test_mixed_layer_of_brick_and_base() -> void:
	put("B", 11, 24, 1, 2)
	start(Vector2i(11, 20) * HALF, Direction.DOWN)
	shoot()
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.BASE], "base event")
	check_eq(simulation.field.base_alive, false, "base destroyed")
	check_eq(cells(22, 48, 4, 2), PackedStringArray(["..EE", "BBEE"]), "brick beside it removed")


func test_point_blank_shot_hits_wall() -> void:
	for direction: int in 4:
		stage = make_stage()
		put("B", 8, 8, 6, 6)
		fill(stage, ".", Rect2i(10, 10, 2, 2))
		start(Vector2i(10, 10) * HALF, direction)
		shoot()
		check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.BRICK], "hit in the same tick")
		check_eq(simulation.bullets.size(), 0, "bullet did not pass the wall")
		check_eq(_removed(16, 16, 12).size(), 4, "nearest strip removed")


func test_point_blank_at_field_edge() -> void:
	start(Vector2i(0, 0), Direction.UP)
	shoot()
	check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.BORDER], "field border")


func test_fast_bullet_does_not_skip_thin_wall() -> void:
	# A brick remainder one cell thick, at every bullet offset from the grid.
	for offset: int in CELL:
		stage = make_stage()
		put("B", 10, 6, 2, 1)
		start(Vector2i(10 * HALF, 14 * HALF + offset), Direction.UP, 1)
		for column: int in range(20, 24):
			simulation.field.remove_brick(12 * Field.GRID + column)
		shoot()
		check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.BRICK], "offset %d" % offset)


func test_opposing_bullets_destroy_each_other() -> void:
	# Every offset within one tick of head-on movement, and both speeds.
	for enemy_stars: int in 2:
		for gap: int in SLOW + FAST + 1:
			start(Vector2i(0, 1280), Direction.RIGHT)
			add_enemy(Vector2i(TILE * 5 + gap, 1280), Direction.LEFT, enemy_stars)
			shoot([0, 1])
			check_eq(
				surfaces(wait_for_hits()), [GameEvent.Surface.BULLET, GameEvent.Surface.BULLET],
				"gap %d, star level %d" % [gap, enemy_stars]
			)


func test_opposing_point_blank_bullets_destroy_each_other() -> void:
	for gap: int in 5:
		start(Vector2i(0, 1280), Direction.RIGHT, 1)
		add_enemy(Vector2i(TILE + gap, 1280), Direction.LEFT, 1)
		shoot([0, 1])
		var hits: Array = surfaces(events_of(GameEvent.Type.BULLET_HIT))
		check_eq(hits, [GameEvent.Surface.BULLET, GameEvent.Surface.BULLET], "gap %d" % gap)


func test_cancelled_bullet_does_not_reach_base() -> void:
	# Without the opposing bullet the first one would reach the base in this tick: it is 56 units away out of 64.
	for with_enemy: bool in [false, true]:
		start(Vector2i(0, 0), Direction.UP)
		_add_bullet(Tank.Team.PLAYER, Vector2i(1480, 3200), Direction.RIGHT)
		if with_enemy:
			_add_bullet(Tank.Team.ENEMY, Vector2i(1456, 3126), Direction.DOWN)
		simulation.tick({})
		var hits: Array = surfaces(events_of(GameEvent.Type.BULLET_HIT))
		if with_enemy:
			check_eq(hits, [GameEvent.Surface.BULLET, GameEvent.Surface.BULLET], "bullets destroyed each other")
		else:
			check_eq(hits, [GameEvent.Surface.BASE], "single bullet reached the base")
		check_eq(simulation.field.base_alive, with_enemy, "base")


func test_own_bullet_is_not_caught_after_turn() -> void:
	# Snapping on a turn moves the tank forward further than a slow bullet has flown.
	for direction: int in 4:
		for turn: int in [(direction + 1) % 4, (direction + 3) % 4]:
			for offset: int in HALF:
				start(Vector2i(1280, 1280) + Direction.VECTORS[direction] * offset, direction)
				drive(direction, 1, true)
				var origin: Vector2i = simulation.bullets[0].position
				drive(turn)
				var title: String = "direction %d, turn %d, offset %d" % [direction, turn, offset]
				check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [], title)
				if simulation.bullets.size() == 1:
					check_eq(simulation.bullets[0].position, origin + Direction.VECTORS[direction] * SLOW, title)


func test_opposing_bullets_on_far_lines_pass() -> void:
	start(Vector2i(0, 1280), Direction.RIGHT)
	add_enemy(Vector2i(TILE * 8, 1280 + 2 * Bullet.HALF_WIDTH), Direction.LEFT)
	shoot([0, 1])
	check(not surfaces(wait_for_hits()).has(GameEvent.Surface.BULLET), "lines are a bullet width apart")


func test_wall_between_bullets_protects_them() -> void:
	put("S", 10, 10, 1, 2)
	start(Vector2i(8, 10) * HALF, Direction.RIGHT)
	add_enemy(Vector2i(11, 10) * HALF, Direction.LEFT)
	shoot([0, 1])
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.STEEL, GameEvent.Surface.STEEL], "both hit the wall")


func test_bullets_of_one_team_pass_each_other() -> void:
	start(Vector2i(0, 1280), Direction.RIGHT, 0, 2)
	simulation.tanks[1].position = Vector2i(TILE * 8, 1280 + HALF)
	simulation.tanks[1].direction = Direction.LEFT
	shoot([0, 1])
	check(not surfaces(wait_for_hits()).has(GameEvent.Surface.BULLET), "bullets of the same team do not collide")


func test_tank_stops_bullet() -> void:
	put("B", 10, 10, 2, 2)
	start(Vector2i(2, 10) * HALF, Direction.RIGHT)
	add_enemy(Vector2i(8, 10) * HALF, Direction.UP)
	shoot()
	var hits: Array[GameEvent] = wait_for_hits()
	check_eq(surfaces(hits), [GameEvent.Surface.TANK], "tank hit")
	check_eq(hits[0].position, Vector2i(8 * HALF, 11 * HALF), "at its edge")
	check_eq(_removed(20, 20, 4).size(), 0, "brick behind the tank is intact")


func test_enemy_bullet_stops_at_another_enemy() -> void:
	put("B", 10, 10, 2, 2)
	start(Vector2i(0, 0), Direction.UP)
	var shooter: Tank = add_enemy(Vector2i(2, 10) * HALF, Direction.RIGHT)
	var target: Tank = add_enemy(Vector2i(8, 10) * HALF, Direction.UP)
	shoot([shooter.id])
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.TANK], "bullet stopped at another enemy")
	check(simulation.tanks.has(target), "tank is unharmed")
	check_eq(_removed(20, 20, 4).size(), 0, "brick behind the tank is intact")


func test_nearer_tank_protects_wall_beside_it() -> void:
	# In the sixth tick the tank right of the line is 16 units away, the brick on the left 32: both within one tick.
	put("B", 10, 10)
	start(Vector2i(10 * HALF, 14 * HALF - 32), Direction.UP, 1)
	add_enemy(Vector2i(11 * HALF + 32, 11 * HALF + 16 - TILE), Direction.UP)
	shoot()
	check_eq(surfaces(wait_for_hits()), [GameEvent.Surface.TANK], "tank hit")
	check_eq(cells(20, 20, 2, 2), PackedStringArray(["BB", "BB"]), "brick is intact")


func test_bullet_limit_by_stars() -> void:
	for stars: int in 4:
		start(Vector2i(0, 12) * HALF, Direction.RIGHT, stars)
		drive(Direction.NONE, 5, true)
		check_eq(simulation.bullets.size(), 1 if stars < 2 else 2, "star level %d" % stars)


func test_bullet_speed_by_stars() -> void:
	for stars: int in 4:
		start(Vector2i(0, 12) * HALF, Direction.RIGHT, stars)
		shoot()
		check_eq(simulation.bullets[0].position.x, TILE + (SLOW if stars == 0 else FAST), "star level %d" % stars)


func test_next_shot_is_possible_on_tick_after_hit() -> void:
	put("S", 4, 12, 2, 2)
	# The steel is 64 units away: the bullet reaches it in the second tick and touches it in the third.
	start(Vector2i(4 * HALF - TILE - CELL, 12 * HALF), Direction.RIGHT)
	var shots: Array[int] = []
	var hit_ticks: Array[int] = []
	for tick: int in 6:
		shoot()
		if not events_of(GameEvent.Type.SHOT_FIRED).is_empty():
			shots.append(tick)
		if not events_of(GameEvent.Type.BULLET_HIT).is_empty():
			hit_ticks.append(tick)
	check_eq(hit_ticks, [2, 5] as Array[int], "hit ticks")
	check_eq(shots, [0, 3] as Array[int], "shot in the tick right after the hit, not earlier")


## A fast bullet whose tank is no longer on the field.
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


## Removed brick cells in a square that was completely filled.
func _removed(column: int, row: int, size: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in range(row, row + size):
		for x: int in range(column, column + size):
			if simulation.field.terrain_at(x, y) == Field.Terrain.EMPTY and stage.rows[y >> 1][x >> 1] == "B":
				result.append(Vector2i(x, y))
	return result


## Strip at the edge of the wall 16..27, opposite its middle 20..23.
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
