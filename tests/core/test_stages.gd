extends "res://tests/support/core_test.gd"
## Every stage in the game: a battle on it can be fought to the end and is fair from the first moment.
## A new stage file is checked without a change here.

const FOLDER: String = "res://game/data/stages"
## Half tiles in which two maps must differ, also when one of them is mirrored. A fifth of the field.
const MIN_DIFFERENCE: int = Stage.SIZE * Stage.SIZE / 5
## Armored tanks take four hits each. More of them would be a test of patience.
const MAX_ARMORED: int = 8
## The same after stage `LAST_EARLY_STAGE`, where nearly all enemies are rapid-fire or armored.
const MAX_ARMORED_LATE: int = 10
const LAST_EARLY_STAGE: int = 20


func test_stages_are_numbered_without_gaps() -> void:
	var names: PackedStringArray = _names()
	check(names.size() >= 30, "thirty stages, found %d" % names.size())
	for index: int in names.size():
		check_eq(names[index], "stage_%02d.tres" % (index + 1), "name of file %d" % (index + 1))


func test_loader_accepts_every_stage() -> void:
	for name: String in _names():
		var loader: StageLoader = StageLoader.new()
		check(loader.load_stage(FOLDER.path_join(name)) != null, "%s rejected: %s" % [name, ", ".join(loader.problems)])


func test_base_and_spawn_points_are_at_the_classic_places() -> void:
	var stages: Dictionary[String, Stage] = _load_all()
	for name: String in stages:
		var checked: Stage = stages[name]
		check_eq(checked.find_base(), Vector2i(12, 24), "%s: base" % name)
		check_eq(checked.enemy_spawns, stage.enemy_spawns, "%s: enemy spawn points" % name)
		check_eq(checked.player_spawns, stage.player_spawns, "%s: player spawn points" % name)
		check_eq(checked.find_wall().size(), 8, "%s: half tiles in the wall around the base" % name)


func test_enemies() -> void:
	var stages: Dictionary[String, Stage] = _load_all()
	var previous: int = 0
	for name: String in stages:
		var enemies: String = stages[name].enemies
		check_eq(enemies.length(), Stage.ENEMY_COUNT, "%s: number of enemies" % name)
		for symbol: String in Stage.ENEMY_SYMBOLS:
			check(enemies.contains(symbol), "%s: enemy type %s takes part" % [name, symbol])
		var number: int = name.trim_prefix("stage_").to_int()
		var limit: int = MAX_ARMORED if number <= LAST_EARLY_STAGE else MAX_ARMORED_LATE
		check(enemies.count("A") <= limit, "%s: too many armored tanks" % name)
		var strong: int = enemies.count("R") + enemies.count("A")
		check(strong >= previous, "%s: fewer rapid-fire and armored tanks than in the stage before" % name)
		previous = strong


func test_ways() -> void:
	var stages: Dictionary[String, Stage] = _load_all()
	for name: String in stages:
		check_eq(_way_problems(stages[name]), PackedStringArray(), name)


func test_lines_of_fire() -> void:
	var stages: Dictionary[String, Stage] = _load_all()
	for name: String in stages:
		check_eq(_open_lines(stages[name]), [] as Array[Vector2i], "%s: spawn points with a free shot at the base" % name)


func test_maps_differ() -> void:
	var stages: Dictionary[String, Stage] = _load_all()
	var names: Array[String] = stages.keys()
	for first: int in names.size():
		for second: int in range(first + 1, names.size()):
			var difference: int = _difference(stages[names[first]], stages[names[second]])
			check(difference >= MIN_DIFFERENCE, "%s and %s differ only in %d half tiles" % [names[first], names[second], difference])


## The checks above are worth something only if they find a bad map.
func test_checks_find_bad_maps() -> void:
	check_eq(_way_problems(stage), PackedStringArray(), "ways on an empty field")
	check_eq(_open_lines(stage), [Vector2i(12, 0)] as Array[Vector2i], "free shot on an empty field")
	put("B", 13, 10)
	check_eq(_open_lines(stage), [] as Array[Vector2i], "one brick stops the bullet")
	put("W", 0, 12, Stage.SIZE)
	check(_has_problem("no way from (0, 0) to (12, 22)"), "a river without a crossing")
	put("B", 4, 12, 2)
	check_eq(_way_problems(stage), PackedStringArray(), "a crossing blocked by brick")
	stage = make_stage()
	put("S", 4, 4, 4, 4)
	put(".", 5, 5, 2, 2)
	check(_has_problem("closed pocket at (5, 5)"), "a closed pocket")
	stage = make_stage()
	put("S", 4, 4, 2, 2)
	put("S", 7, 4, 2, 2)
	check(_has_problem("gap too narrow for a tank at (6, 4)"), "a half-tile gap")
	check_eq(_difference(stage, stage), 0, "the same map")
	var mirrored: Stage = make_stage()
	fill(mirrored, "S", Rect2i(20, 4, 2, 2))
	fill(mirrored, "S", Rect2i(17, 4, 2, 2))
	check_eq(_difference(stage, mirrored), 0, "the mirrored map")


func _has_problem(text: String) -> bool:
	return _way_problems(stage).has(text)


## Tanks drive in both directions wherever they fit, so one search covers every way between two places.
func _way_problems(checked: Stage) -> PackedStringArray:
	var problems: PackedStringArray = []
	var field: Field = Field.new(checked)
	var start: Vector2i = checked.enemy_spawns[0]
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var place: Vector2i = queue.pop_back()
		for step: Vector2i in Direction.VECTORS:
			if not reached.has(place + step) and _fits(field, place + step):
				reached[place + step] = true
				queue.append(place + step)
	# Right above the wall of the base: from there only brick is between a tank and the base.
	var targets: Array[Vector2i] = [checked.find_base() + Vector2i.UP * 2]
	targets.append_array(checked.enemy_spawns)
	targets.append_array(checked.player_spawns)
	for target: Vector2i in targets:
		if not reached.has(target):
			problems.append("no way from %s to %s" % [start, target])
	for row: int in Stage.SIZE:
		for column: int in Stage.SIZE:
			var place: Vector2i = Vector2i(column, row)
			if _fits(field, place) and not reached.has(place):
				problems.append("closed pocket at %s" % place)
			var is_solid: bool = checked.rows[row][column] in ["S", "W", "E"]
			if not is_solid and not _is_covered(field, place):
				problems.append("gap too narrow for a tank at %s" % place)
	return problems


func _fits(field: Field, place: Vector2i) -> bool:
	return field.is_free(place * HALF, true)


## Whether a tank can stand somewhere so that it covers this half tile.
func _is_covered(field: Field, half_tile: Vector2i) -> bool:
	for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		if _fits(field, half_tile - corner):
			return true
	return false


## Enemy spawn points from which the first shot in some direction reaches the wall of the base or the base.
func _open_lines(checked: Stage) -> Array[Vector2i]:
	var target: Rect2i = Rect2i(checked.find_base(), Vector2i.ONE * 2).grow(1)
	var result: Array[Vector2i] = []
	for spawn: Vector2i in checked.enemy_spawns:
		for step: Vector2i in Direction.VECTORS:
			if _hits(checked, spawn, step, target) and not result.has(spawn):
				result.append(spawn)
	return result


## A bullet flies in the middle of the tank and touches both of its half tiles.
func _hits(checked: Stage, spawn: Vector2i, step: Vector2i, target: Rect2i) -> bool:
	var side: Vector2i = Vector2i(step.y, step.x).abs()
	var place: Vector2i = spawn + (step if step.x + step.y > 0 else Vector2i.ZERO)
	while Rect2i(0, 0, Stage.SIZE, Stage.SIZE).has_point(place):
		for half_tile: Vector2i in [place, place + side]:
			if target.has_point(half_tile):
				return true
			if checked.rows[half_tile.y][half_tile.x] in ["B", "S"]:
				return false
		place += step
	return false


## The smaller number of different half tiles: as it is or mirrored left to right.
func _difference(first: Stage, second: Stage) -> int:
	var plain: int = 0
	var mirrored: int = 0
	for row: int in Stage.SIZE:
		for column: int in Stage.SIZE:
			var symbol: String = first.rows[row][column]
			plain += int(symbol != second.rows[row][column])
			mirrored += int(symbol != second.rows[row][Stage.SIZE - 1 - column])
	return mini(plain, mirrored)


func _names() -> PackedStringArray:
	var result: PackedStringArray = []
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.get_extension() == "tres":
			result.append(file)
	result.sort()
	return result


## Only stages the loader accepts: another test reports the rest.
func _load_all() -> Dictionary[String, Stage]:
	var result: Dictionary[String, Stage] = {}
	for name: String in _names():
		var loaded: Stage = StageLoader.new().load_stage(FOLDER.path_join(name))
		if loaded != null:
			result[name] = loaded
	return result
