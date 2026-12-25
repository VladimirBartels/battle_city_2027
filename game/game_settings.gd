class_name GameSettings
extends RefCounted
## What the player has set and the game remembers. Every change is saved at once.

signal changed

const DEFAULT_PATH: String = "user://settings.cfg"
const MAX_VOLUME: int = 10
const SECTION: String = "volume"
const TANK_SECTION: String = "tank"

## From 0 (silence) to `MAX_VOLUME` (as loud as the files). The battle and the interface.
var sounds: int = MAX_VOLUME:
	set(value):
		if sounds != value:
			sounds = clampi(value, 0, MAX_VOLUME)
			_save()
			changed.emit()
var music: int = MAX_VOLUME:
	set(value):
		if music != value:
			music = clampi(value, 0, MAX_VOLUME)
			_save()
			changed.emit()
## For games with a friend, see `TankName`. Empty without one.
var tank_name: String = "":
	set(value):
		var cleaned: String = TankName.clean(value)
		if tank_name != cleaned:
			tank_name = cleaned
			_save()
			changed.emit()

var _path: String = ""


## A missing or damaged file, or a value out of range, gives the default.
func _init(path: String = DEFAULT_PATH) -> void:
	# The path is set after the values: loading must not save.
	var text: String = _read(path)
	sounds = _find_volume(text, "sounds")
	music = _find_volume(text, "music")
	tank_name = _find_name(text)
	_path = path


func _save() -> void:
	if _path.is_empty():
		return
	var file: ConfigFile = ConfigFile.new()
	file.set_value(SECTION, "sounds", sounds)
	file.set_value(SECTION, "music", music)
	# As numbers: the file then has no symbol that could be damaged or would need quoting.
	file.set_value(TANK_SECTION, "name", " ".join(Array(TankName.to_code_points(tank_name)).map(str)))
	var error: Error = file.save(_path)
	if error != OK:
		push_warning("Settings are not saved: %s" % error_string(error))


# ConfigFile reports a damaged file as an engine error, and so does decoding text that is not valid.
static func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var text: String = ""
	for byte: int in FileAccess.get_file_as_bytes(path):
		text += char(byte) if byte < 128 and byte > 0 else "?"
	return text


static func _find_volume(text: String, key: String) -> int:
	var line: RegExMatch = RegEx.create_from_string("(?m)^%s=(\\d{1,2})\\s*$" % key).search(text)
	var value: int = line.get_string(1).to_int() if line != null else MAX_VOLUME
	return value if value <= MAX_VOLUME else MAX_VOLUME


static func _find_name(text: String) -> String:
	var line: RegExMatch = RegEx.create_from_string("(?m)^name=\"([0-9]{1,7}(?: [0-9]{1,7})*)\"\\s*$").search(text)
	var codes: PackedInt64Array = []
	if line != null:
		for code: String in line.get_string(1).split(" ", false):
			codes.append(code.to_int())
	return TankName.from_code_points(codes)
