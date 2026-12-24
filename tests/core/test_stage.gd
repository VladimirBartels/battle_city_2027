extends "res://tests/support/core_test.gd"


func test_shipped_stage_is_valid() -> void:
	var loader: StageLoader = StageLoader.new()
	var loaded: Stage = loader.load_stage("res://game/data/stages/stage_01.tres")
	check(loaded != null, "карта отклонена: %s" % ", ".join(loader.problems))
	if loaded != null:
		check_eq(loaded.find_base(), Vector2i(12, 24), "место базы")
		check_eq(loaded.rows[23].substr(11, 4), "BBBB", "стена над базой")
		check_eq(loaded.rows[25].substr(11, 4), "BEEB", "стена по бокам")


func test_loader_rejects_missing_and_foreign_files() -> void:
	var loader: StageLoader = StageLoader.new()
	for path: String in ["res://game/data/stages/missing.tres", "res://game/data/balance.tres"]:
		check(loader.load_stage(path) == null, path)
		check_eq(loader.problems.size(), 1, "причина отказа")


func test_empty_stage_is_valid() -> void:
	check_eq(stage.find_problems(), PackedStringArray(), "пустая карта с базой")


func test_wrong_size() -> void:
	stage.rows.remove_at(0)
	_check_rejected("строк 25")
	stage = make_stage()
	stage.rows[3] += "."
	_check_rejected("в строке 3 символов 27")
	stage = Stage.new()
	_check_rejected("строк 0")


func test_unknown_symbol() -> void:
	put("x", 3, 3)
	_check_rejected("неизвестный символ «x»")


func test_base_problems() -> void:
	put(".", 12, 24, 2, 2)
	_check_rejected("нет базы")
	put("E", 12, 24, 1, 2)
	_check_rejected("одним блоком")
	put("E", 25, 0, 1, 2)
	_check_rejected("одним блоком")
	stage = make_stage()
	put("E", 0, 10, 2, 2)
	_check_rejected("одним блоком")


func test_spawn_problems() -> void:
	for symbol: String in ["B", "S", "W"]:
		stage = make_stage()
		# Занята только одна из четырёх полуклеток.
		put(symbol, 9, 25)
		_check_rejected("(8, 24) занята")
	stage = make_stage()
	put("F", 0, 0, 2, 2)
	put("I", 8, 24, 2, 2)
	check_eq(stage.find_problems(), PackedStringArray(), "лес и лёд появлению не мешают")
	for spawn: Vector2i in [Vector2i(25, 0), Vector2i(0, 25), Vector2i(-1, 0)]:
		stage = make_stage()
		stage.enemy_spawns[0] = spawn
		_check_rejected("вне поля")
	stage = make_stage()
	stage.player_spawns[1] = Vector2i(9, 23)
	_check_rejected("пересекаются")
	stage = make_stage()
	stage.player_spawns.clear()
	_check_rejected("игроков")
	stage = make_stage()
	stage.enemy_spawns.clear()
	_check_rejected("врагов")


func _check_rejected(expected: String) -> void:
	var text: String = "; ".join(stage.find_problems())
	check(text.contains(expected), "нет ошибки «%s»: %s" % [expected, text])
