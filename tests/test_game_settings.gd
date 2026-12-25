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


func _write(bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _remove() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
