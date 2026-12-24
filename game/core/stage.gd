class_name Stage
extends Resource
## Карта. Формат описан в docs/ARCHITECTURE.md, точки появления в полуклетках (столбец, строка).

const SIZE: int = 26
const SYMBOLS: String = ".BSWFIE"
const BLOCKING_SYMBOLS: String = "BSWE"

@export var rows: PackedStringArray
@export var enemy_spawns: Array[Vector2i]
@export var player_spawns: Array[Vector2i]


## Ошибки карты. Пустой список означает, что карта годится для игры.
func find_problems() -> PackedStringArray:
	var problems: PackedStringArray = []
	if rows.size() != SIZE:
		problems.append("строк %d вместо %d" % [rows.size(), SIZE])
	for row: int in rows.size():
		if rows[row].length() != SIZE:
			problems.append("в строке %d символов %d вместо %d" % [row, rows[row].length(), SIZE])
		for symbol: String in rows[row]:
			if not SYMBOLS.contains(symbol):
				problems.append("неизвестный символ «%s» в строке %d" % [symbol, row])
	# Остальные проверки обращаются к клеткам по координатам.
	if problems.is_empty():
		_check_base(problems)
		_check_spawns(problems)
	return problems


## Левый верхний угол базы в полуклетках.
func find_base() -> Vector2i:
	for row: int in SIZE:
		var column: int = rows[row].find("E")
		if column >= 0:
			return Vector2i(column, row)
	return Vector2i(-1, -1)


func _check_base(problems: PackedStringArray) -> void:
	var count: int = "".join(rows).count("E")
	if count == 0:
		problems.append("нет базы")
	elif count != 4 or _symbols_under(find_base()) != "EEEE":
		problems.append("база должна быть одним блоком 2 × 2")


func _check_spawns(problems: PackedStringArray) -> void:
	if enemy_spawns.is_empty():
		problems.append("нет точек появления врагов")
	if player_spawns.is_empty():
		problems.append("нет точек появления игроков")
	var checked: Array[Vector2i] = []
	for spawn: Vector2i in enemy_spawns + player_spawns:
		if not Rect2i(0, 0, SIZE - 1, SIZE - 1).has_point(spawn):
			problems.append("точка появления %s вне поля" % spawn)
			continue
		for symbol: String in _symbols_under(spawn):
			if BLOCKING_SYMBOLS.contains(symbol):
				problems.append("точка появления %s занята" % spawn)
				break
		for other: Vector2i in checked:
			if absi(other.x - spawn.x) < 2 and absi(other.y - spawn.y) < 2:
				problems.append("точки появления %s и %s пересекаются" % [other, spawn])
		checked.append(spawn)


# Четыре символа блока 2 × 2. За краем поля символов нет.
func _symbols_under(corner: Vector2i) -> String:
	var result: String = ""
	for row: int in range(corner.y, mini(corner.y + 2, SIZE)):
		result += rows[row].substr(corner.x, 2)
	return result
