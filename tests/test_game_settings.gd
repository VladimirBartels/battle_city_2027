extends "res://tests/support/base_test.gd"

var path: String = OS.get_temp_dir().path_join("battle_city_2027_settings_%d.cfg" % OS.get_process_id())


func test_values_are_remembered() -> void:
	_remove()
	var settings: GameSettings = GameSettings.new(path)
	check_eq([settings.sounds, settings.music], [10, 10], "without a file")
	check(not FileAccess.file_exists(path), "loading writes nothing")
	var changes: Array[int] = []
	settings.changed.connect(func() -> void: changes.append(1))
	settings.sounds = 3
	settings.sounds = 3
	settings.music = 0
	check_eq(changes, [1, 1] as Array[int], "a signal for every real change")
	settings = GameSettings.new(path)
	check_eq([settings.sounds, settings.music], [3, 0], "loaded")
	settings.sounds = 99
	settings.music = -4
	check_eq([settings.sounds, settings.music], [10, 0], "limits")
	settings = GameSettings.new(path)
	check_eq([settings.sounds, settings.music], [10, 0], "limits after loading")
	_remove()


## The runner counts any engine error as a failure.
func test_damaged_file_gives_defaults() -> void:
	for case: Array in [
		["", 10, 10], ["[volume", 10, 10], ["[volume]\nsounds==\nmusic=4\n", 10, 4], ["[volume]\nsounds=11\nmusic=-1\n", 10, 10],
		["[volume]\nsounds=\"5\"\nmusic=5.5\n", 10, 10], ["[volume]\r\nsounds=2\r\nmusic=7", 2, 7],
		["sounds=99999999999999999999\nmusic=null", 10, 10],
	]:
		_write((case[0] as String).to_utf8_buffer())
		var settings: GameSettings = GameSettings.new(path)
		check_eq([settings.sounds, settings.music], [case[1], case[2]], var_to_str(case[0]))
	_write([0xff, 0xfe, 0x00, 0x80, 0xc3, 0x28, 0x0a])
	check_eq(GameSettings.new(path).sounds, 10, "not a text")
	_remove()


## Names have letters of any alphabet, and the file is read as plain bytes.
func test_tank_name_is_remembered() -> void:
	_remove()
	check_eq(GameSettings.new(path).tank_name, "", "none at first")
	for name: String in ["Anna", "Ёжик-2", "日本 語", "عمر", "A\"]\n[volume", ""]:
		var settings: GameSettings = GameSettings.new(path)
		settings.sounds = 4
		settings.tank_name = name
		check_eq(settings.tank_name, TankName.clean(name), "cleaned: " + name)
		settings = GameSettings.new(path)
		check_eq([settings.tank_name, settings.sounds, settings.music], [TankName.clean(name), 4, 10], "loaded: " + name)
	for line: String in ["name=", "name=\"\"", "name=\"99999999999999999999\"", "name=\"55296\"", "name=\"65 -3\"", "name=\"" + "65 ".repeat(13) + "\""]:
		_write(("[volume]\nsounds=3\n[tank]\n" + line).to_utf8_buffer())
		var settings: GameSettings = GameSettings.new(path)
		check_eq([settings.tank_name, settings.sounds], ["", 3], "damaged: " + line)
	_remove()


func test_level_is_remembered() -> void:
	_remove()
	check_eq(GameSettings.new(path).level, Difficulty.Level.MEDIUM, "without a file")
	for level: Difficulty.Level in [Difficulty.Level.EASY, Difficulty.Level.HARD, Difficulty.Level.EXPERT, Difficulty.Level.MEDIUM]:
		var settings: GameSettings = GameSettings.new(path)
		settings.level = level
		check_eq(GameSettings.new(path).level, level, Difficulty.TITLES[level])
	# A file of a version without levels.
	const OLD: String = "[volume]\n\nsounds=3\nmusic=4\n\n[tank]\n\nname=\"65 110 110 97\"\n"
	for line: String in ["", "level=", "level=4", "level=-1", "level=99", "level=1.5", "level=\"2\"", "level=null", "level=99999999999999999999", "[game"]:
		_write((OLD + "\n[game]\n\n" + line if not line.is_empty() else OLD).to_utf8_buffer())
		var settings: GameSettings = GameSettings.new(path)
		check_eq([settings.level, settings.sounds, settings.music, settings.tank_name], [Difficulty.Level.MEDIUM, 3, 4, "Anna"], "file with '%s'" % line)
		settings.level = Difficulty.Level.EASY
		settings = GameSettings.new(path)
		check_eq([settings.level, settings.sounds, settings.music, settings.tank_name], [Difficulty.Level.EASY, 3, 4, "Anna"], "saved over '%s'" % line)
	_remove()


func test_game_length_is_remembered() -> void:
	_remove()
	check_eq(GameSettings.new(path).game_length, 20, "without a file")
	check(not FileAccess.file_exists(path), "loading writes nothing")
	for length: int in [10, 30, 20]:
		var settings: GameSettings = GameSettings.new(path)
		settings.game_length = length
		check_eq(GameSettings.new(path).game_length, length, "%d stages" % length)
	for length: int in [0, -10, 1, 15, 40, 266]:
		var settings: GameSettings = GameSettings.new(path)
		settings.game_length = 10
		settings.game_length = length
		check_eq([settings.game_length, GameSettings.new(path).game_length], [20, 20], "%d stages are impossible" % length)
	# A file of a version that knew only the level.
	const OLD: String = "[volume]\n\nsounds=3\nmusic=4\n\n[game]\n\nlevel=2\n"
	for line: String in [
		"", "length=", "length=0", "length=1", "length=11", "length=29", "length=40", "length=99", "length=100", "length=-10", "length=10.5",
		"length=\"10\"", "length=null", "length=99999999999999999999", "[tank", "xlength=10",
	]:
		_write((OLD + line).to_utf8_buffer())
		var settings: GameSettings = GameSettings.new(path)
		check_eq([settings.game_length, settings.level, settings.sounds, settings.music], [20, Difficulty.Level.HARD, 3, 4], "file with '%s'" % line)
		settings.game_length = 30
		settings = GameSettings.new(path)
		check_eq([settings.game_length, settings.level, settings.sounds, settings.music], [30, Difficulty.Level.HARD, 3, 4], "saved over '%s'" % line)
	_remove()


func test_steering_is_remembered() -> void:
	_remove()
	check_eq(GameSettings.new(path).steering, TouchSource.Steering.STICK, "without a file")
	for steering: TouchSource.Steering in [TouchSource.Steering.CROSS, TouchSource.Steering.STICK]:
		var settings: GameSettings = GameSettings.new(path)
		var changes: Array[int] = [0]
		settings.changed.connect(func() -> void: changes[0] += 1)
		settings.steering = steering
		check_eq([GameSettings.new(path).steering, changes[0]], [steering, 1], TouchSource.TITLES[steering])
	for line: String in ["", "steering=", "steering=2", "steering=-1", "steering=0.5", "steering=\"1\"", "steering=null", "steering=99999999999999999999"]:
		_write(("[volume]\n\nsounds=3\n\n[touch]\n\n" + line).to_utf8_buffer())
		var settings: GameSettings = GameSettings.new(path)
		check_eq([settings.steering, settings.sounds], [TouchSource.Steering.STICK, 3], "file with '%s'" % line)
	_remove()


func _write(bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _remove() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
