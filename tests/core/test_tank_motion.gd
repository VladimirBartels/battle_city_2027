extends "res://tests/support/core_test.gd"


func test_moves_by_speed_in_every_direction() -> void:
	for direction: int in 4:
		var origin: Vector2i = Vector2i(10, 10) * HALF
		var tank: Tank = start(origin, direction)
		drive(direction, 3)
		check_eq(tank.position, origin + Direction.VECTORS[direction] * SPEED * 3, "direction %d" % direction)
		drive(Direction.NONE, 2)
		check_eq(tank.position, origin + Direction.VECTORS[direction] * SPEED * 3, "tank stands still without a command")


func test_stops_exactly_at_field_edges() -> void:
	var last: int = Field.SIZE - TILE
	var expected: Array[Vector2i] = [Vector2i(1280, 0), Vector2i(last, 1280), Vector2i(1280, last), Vector2i(0, 1280)]
	for direction: int in 4:
		var tank: Tank = start(Vector2i(1280, 1280), direction)
		drive(direction, 300)
		check_eq(tank.position, expected[direction], "border, direction %d" % direction)


func test_terrain_blocks_or_passes() -> void:
	for symbol: String in ["B", "S", "W", "F", "I"]:
		for direction: int in 4:
			stage = make_stage()
			put(symbol, 10, 10, 2, 2)
			var target: Vector2i = Vector2i(10, 10) * HALF
			var tank: Tank = start(target - Direction.VECTORS[direction] * TILE * 2, direction)
			drive(direction, 60)
			var before: Vector2i = target - Direction.VECTORS[direction] * TILE
			if symbol in ["B", "S", "W"]:
				check_eq(tank.position, before, "%s stops the tank, direction %d" % [symbol, direction])
			else:
				check_eq(tank.position, target + Direction.VECTORS[direction] * (60 * SPEED - 2 * TILE), "%s lets the tank through" % symbol)


func test_base_blocks_tank_intact_and_destroyed() -> void:
	var tank: Tank = start(Vector2i(8, 24) * HALF, Direction.RIGHT)
	drive(Direction.RIGHT, 60)
	check_eq(tank.position, Vector2i(10, 24) * HALF, "intact base")
	simulation.field.base_alive = false
	check_eq(simulation.field.free_distance(tank.position, Direction.RIGHT, SPEED), 0, "destroyed base")


func test_single_brick_cell_blocks_tank() -> void:
	put("B", 10, 10)
	var tank: Tank = start(Vector2i(8, 10) * HALF, Direction.RIGHT)
	# Of the four cells only the bottom right one remains.
	for cell: Vector2i in [Vector2i(20, 20), Vector2i(21, 20), Vector2i(20, 21)]:
		simulation.field.remove_brick(cell.y * Field.GRID + cell.x)
	drive(Direction.RIGHT, 60)
	check_eq(tank.position, Vector2i(8 * HALF + CELL, 10 * HALF), "tank is blocked by a single cell")


func test_tanks_do_not_overlap() -> void:
	var tank: Tank = start(Vector2i(1000, 1280), Direction.RIGHT)
	var other: Tank = add_enemy(Vector2i(1300, 1280 + TILE - 1), Direction.UP)
	drive(Direction.RIGHT, 20)
	check_eq(tank.position.x, 1300 - TILE, "an overlap of one unit stops the tank")
	other.position.y += 1
	drive(Direction.RIGHT, 1)
	check_eq(tank.position.x, 1300 - TILE + SPEED, "the way is clear when side by side")


func test_turn_aligns_to_nearest_half_tile() -> void:
	# Row: initial x, previous direction, expected x.
	for case: Array in [
		[1280 + 63, Direction.RIGHT, 1280], [1280 + 65, Direction.RIGHT, 1280 + HALF],
		[1280 + 63, Direction.LEFT, 1280], [1280 + 65, Direction.LEFT, 1280 + HALF],
		[1280 + 64, Direction.RIGHT, 1280], [1280 + 64, Direction.LEFT, 1280 + HALF],
	]:
		var x: int = case[0]
		var facing: int = case[1]
		var expected: int = case[2]
		var tank: Tank = start(Vector2i(x, 1280), facing)
		drive(Direction.UP)
		check_eq(tank.position, Vector2i(expected, 1280 - SPEED), "x=%d, direction %d" % [x, facing])
		tank = start(Vector2i(1280, x), Direction.DOWN if facing == Direction.RIGHT else Direction.UP)
		drive(Direction.RIGHT)
		check_eq(tank.position, Vector2i(1280 + SPEED, expected), "y=%d, direction %d" % [x, facing])


func test_turn_takes_second_half_when_nearest_is_occupied() -> void:
	# A wall remainder one cell wide on the left occupies position 1280, only 1408 is free.
	put("B", 10, 10)
	var tank: Tank = start(Vector2i(1280 + CELL, 1280), Direction.RIGHT)
	for row: int in [20, 21]:
		simulation.field.remove_brick(row * Field.GRID + 21)
	drive(Direction.UP)
	check_eq(tank.position, Vector2i(1280 + HALF, 1280 - SPEED), "the second half tile is taken")


func test_turn_without_alignment_when_both_halves_are_occupied() -> void:
	# Corridor 1344..1600: exactly one tank, offset by a cell from the half tile.
	put("B", 10, 10, 1, 2)
	put("B", 12, 10, 1, 2)
	var tank: Tank = start(Vector2i(1280 + CELL, 1280), Direction.RIGHT)
	for row: int in range(20, 24):
		simulation.field.remove_brick(row * Field.GRID + 21)
		simulation.field.remove_brick(row * Field.GRID + 24)
	drive(Direction.UP)
	check_eq(tank.direction, Direction.UP, "tank turned")
	check_eq(tank.position, Vector2i(1280 + CELL, 1280 - SPEED), "coordinate unchanged")


func test_neighbour_tank_prevents_alignment() -> void:
	var tank: Tank = start(Vector2i(1280 + 50, 1280), Direction.RIGHT)
	add_enemy(Vector2i(1280 + 40 - TILE, 1280), Direction.UP)
	drive(Direction.UP)
	check_eq(tank.position.x, 1280 + HALF, "neighbor on the left: right half tile taken")
	tank = start(Vector2i(1280 + 50, 1280), Direction.RIGHT)
	add_enemy(Vector2i(1280 + 40 - TILE, 1280), Direction.UP)
	add_enemy(Vector2i(1280 + 60 + TILE, 1280), Direction.UP)
	drive(Direction.UP)
	check_eq(tank.position.x, 1280 + 50, "neighbors on both sides: no snapping")


func test_all_tanks_turn_before_any_moves() -> void:
	var tank: Tank = start(Vector2i(1280 - TILE - 4, 1280), Direction.RIGHT)
	var other: Tank = add_enemy(Vector2i(1280 + 10, 1280), Direction.RIGHT)
	simulation.tick({0: TankCommand.new(Direction.RIGHT), 1: TankCommand.new(Direction.UP)})
	check_eq(other.position.x, 1280, "the second snapped before the first took the place")
	check_eq(tank.position.x, 1280 - TILE, "the first drove up to the snapped second")


func test_alignment_stays_inside_field() -> void:
	var last: int = Field.SIZE - TILE
	var tank: Tank = start(Vector2i(last - 10, 1280), Direction.RIGHT)
	drive(Direction.UP)
	check_eq(tank.position.x, last, "right border")


func test_two_players_move_independently() -> void:
	start(Vector2i(8, 24) * HALF, Direction.UP, 0, 2)
	check_eq(simulation.tanks.size(), 2, "two tanks")
	check_eq(simulation.tanks[1].position, Vector2i(16, 24) * HALF, "second player's position")
	simulation.tick({0: TankCommand.new(Direction.UP), 1: TankCommand.new(Direction.RIGHT, true)})
	check_eq(simulation.tanks[0].position, Vector2i(8 * HALF, 24 * HALF - SPEED), "the first drives up")
	check_eq(simulation.tanks[1].position, Vector2i(16 * HALF + SPEED, 24 * HALF), "the second drives right")
	check_eq(simulation.bullets.size(), 1, "one bullet")
	check_eq(simulation.bullets[0].owner_id, 1, "the second fired")
	# Each has their own bullet limit.
	simulation.tick({0: TankCommand.new(Direction.UP, true), 1: TankCommand.new(Direction.RIGHT, true)})
	check_eq(simulation.bullets.size(), 2, "another player's bullet does not block the first")


func test_ice_slide_goes_set_distance() -> void:
	put("I", 0, 8, 26, 4)
	var tank: Tank = start(Vector2i(4 * HALF, 9 * HALF), Direction.RIGHT)
	drive(Direction.RIGHT, 2)
	check_eq(tank.slide_left, 0, "no slide while there is a command")
	drive(Direction.NONE)
	check_eq(tank.position.x, 4 * HALF + 3 * SPEED, "the slide starts in the release tick")
	drive(Direction.NONE, 100)
	check_eq(tank.position.x, 4 * HALF + 2 * SPEED + TILE, "exactly the given distance")


func test_no_slide_when_center_is_off_ice() -> void:
	put("I", 10, 8, 2, 4)
	var tank: Tank = start(Vector2i(10 * HALF - TILE, 9 * HALF), Direction.RIGHT)
	drive(Direction.RIGHT, 2)
	drive(Direction.NONE, 10)
	check_eq(tank.position.x, 10 * HALF - TILE + 2 * SPEED, "only the tank's edge is on ice")


func test_ice_border_counts_as_ice_on_both_sides() -> void:
	# Ice covers columns 10 and 11, the tank's center drives up exactly along its left or right edge.
	for column: int in [9, 11]:
		stage = make_stage()
		put("I", 10, 0, 2, 26)
		var tank: Tank = start(Vector2i(column * HALF, 10 * HALF), Direction.UP)
		drive(Direction.UP)
		drive(Direction.NONE, 50)
		check_eq(tank.position.y, 10 * HALF - SPEED - TILE, "column %d" % column)


func test_standing_tank_does_not_slide() -> void:
	put("I", 0, 8, 26, 4)
	var tank: Tank = start(Vector2i(4 * HALF, 9 * HALF), Direction.RIGHT)
	drive(Direction.NONE, 10)
	check_eq(tank.position.x, 4 * HALF, "no slide unless the direction is released")


func test_new_command_interrupts_slide() -> void:
	put("I", 0, 6, 26, 8)
	var tank: Tank = start(Vector2i(4 * HALF, 9 * HALF), Direction.RIGHT)
	drive(Direction.RIGHT)
	drive(Direction.NONE, 2)
	var x: int = tank.position.x
	drive(Direction.LEFT)
	check_eq(tank.position.x, x - SPEED, "tank drives back at once")
	check_eq(tank.slide_left, 0, "previous slide is forgotten")


func test_obstacle_ends_slide() -> void:
	put("I", 0, 8, 26, 4)
	var tank: Tank = start(Vector2i(4 * HALF, 9 * HALF), Direction.RIGHT)
	var other: Tank = add_enemy(Vector2i(4 * HALF + TILE + 30, 9 * HALF), Direction.UP)
	drive(Direction.RIGHT)
	drive(Direction.NONE, 5)
	check_eq(tank.position.x, 4 * HALF + 30, "tank is blocked")
	other.position.x += TILE
	drive(Direction.NONE, 5)
	check_eq(tank.position.x, 4 * HALF + 30, "the slide does not resume after an obstacle")


func test_leaving_ice_ends_slide() -> void:
	for direction: int in [Direction.RIGHT, Direction.LEFT]:
		stage = make_stage()
		put("I", 10, 8, 4, 4)
		var forward: int = Direction.VECTORS[direction].x
		var tank: Tank = start(Vector2i(11 * HALF, 9 * HALF), direction)
		drive(direction, 5)
		drive(Direction.NONE, 30)
		# The center is 256 units from the edge of the ice, the first position past the edge is 22 * 12 = 264.
		check_eq(tank.position.x, 11 * HALF + forward * 264, "stops past the edge of the ice")


func test_can_shoot_while_sliding() -> void:
	put("I", 0, 8, 26, 4)
	start(Vector2i(4 * HALF, 9 * HALF), Direction.RIGHT)
	drive(Direction.RIGHT)
	drive(Direction.NONE, 1, true)
	check(simulation.tanks[0].slide_left > 0, "slide in progress")
	check_eq(simulation.bullets.size(), 1, "shot fired")
