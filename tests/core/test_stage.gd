extends "res://tests/support/core_test.gd"


func test_shipped_stage_is_valid() -> void:
	var loader: StageLoader = StageLoader.new()
	var loaded: Stage = loader.load_stage("res://game/data/stages/stage_01.tres")
	check(loaded != null, "stage rejected: %s" % ", ".join(loader.problems))
	if loaded != null:
		check_eq(loaded.find_base(), Vector2i(12, 24), "base position")
		check_eq(loaded.rows[23].substr(11, 4), "BBBB", "wall above the base")
		check_eq(loaded.rows[25].substr(11, 4), "BEEB", "wall on the sides")
		for symbol: String in Stage.ENEMY_SYMBOLS:
			check(loaded.enemies.contains(symbol), "enemy type %s takes part" % symbol)


func test_loader_rejects_missing_and_foreign_files() -> void:
	var loader: StageLoader = StageLoader.new()
	for path: String in ["res://game/data/stages/missing.tres", "res://game/data/balance.tres"]:
		check(loader.load_stage(path) == null, path)
		check_eq(loader.problems.size(), 1, "rejection reason")


func test_empty_stage_is_valid() -> void:
	check_eq(stage.find_problems(), PackedStringArray(), "empty stage with a base")


func test_wrong_size() -> void:
	stage.rows.remove_at(0)
	_check_rejected("25 rows")
	stage = make_stage()
	stage.rows[3] += "."
	_check_rejected("row 3 has 27 symbols")
	stage = Stage.new()
	_check_rejected("0 rows")


func test_unknown_symbol() -> void:
	put("x", 3, 3)
	_check_rejected("unknown symbol 'x'")


func test_base_problems() -> void:
	put(".", 12, 24, 2, 2)
	_check_rejected("no base")
	put("E", 12, 24, 1, 2)
	_check_rejected("a single 2 × 2 block")
	put("E", 25, 0, 1, 2)
	_check_rejected("a single 2 × 2 block")
	stage = make_stage()
	put("E", 0, 10, 2, 2)
	_check_rejected("a single 2 × 2 block")


func test_spawn_problems() -> void:
	for symbol: String in ["B", "S", "W"]:
		stage = make_stage()
		# Only one of the four half tiles is occupied.
		put(symbol, 9, 25)
		_check_rejected("(8, 24) is occupied")
	stage = make_stage()
	put("F", 0, 0, 2, 2)
	put("I", 8, 24, 2, 2)
	check_eq(stage.find_problems(), PackedStringArray(), "forest and ice do not block spawning")
	for spawn: Vector2i in [Vector2i(25, 0), Vector2i(0, 25), Vector2i(-1, 0)]:
		stage = make_stage()
		stage.enemy_spawns[0] = spawn
		_check_rejected("outside the field")
	stage = make_stage()
	stage.player_spawns[1] = Vector2i(9, 23)
	_check_rejected("overlap")
	stage = make_stage()
	stage.player_spawns.clear()
	_check_rejected("no player spawn points")
	stage = make_stage()
	stage.enemy_spawns.clear()
	_check_rejected("no enemy spawn points")


func test_enemy_list_problems() -> void:
	for count: int in [0, 19, 21]:
		stage = make_stage()
		stage.enemies = "B".repeat(count)
		_check_rejected("%d enemies instead of 20" % count)
	stage = make_stage()
	stage.enemies = "BFRA".repeat(4) + "BFRx"
	_check_rejected("unknown enemy 'x'")


func _check_rejected(expected: String) -> void:
	var text: String = "; ".join(stage.find_problems())
	check(text.contains(expected), "no problem '%s': %s" % [expected, text])
