class_name Stage
extends Resource
## Stage. The format is described in docs/ARCHITECTURE.md, spawn points are in half tiles (column, row).

const SIZE: int = 26
const SYMBOLS: String = ".BSWFIE"
const BLOCKING_SYMBOLS: String = "BSWE"
## Basic, fast, rapid-fire, armored: the order matches Tank.EnemyType.
const ENEMY_SYMBOLS: String = "BFRA"
const ENEMY_COUNT: int = 20

@export var rows: PackedStringArray
@export var enemy_spawns: Array[Vector2i]
@export var player_spawns: Array[Vector2i]
## Enemies in order of appearance, one of ENEMY_SYMBOLS each.
@export var enemies: String


## Problems found in the stage. An empty list means the stage is playable.
func find_problems() -> PackedStringArray:
	var problems: PackedStringArray = []
	if rows.size() != SIZE:
		problems.append("%d rows instead of %d" % [rows.size(), SIZE])
	for row: int in rows.size():
		if rows[row].length() != SIZE:
			problems.append("row %d has %d symbols instead of %d" % [row, rows[row].length(), SIZE])
		for symbol: String in rows[row]:
			if not SYMBOLS.contains(symbol):
				problems.append("unknown symbol '%s' in row %d" % [symbol, row])
	if enemies.length() != ENEMY_COUNT:
		problems.append("%d enemies instead of %d" % [enemies.length(), ENEMY_COUNT])
	for symbol: String in enemies:
		if not ENEMY_SYMBOLS.contains(symbol):
			problems.append("unknown enemy '%s'" % symbol)
	# The remaining checks access tiles by coordinates.
	if problems.is_empty():
		_check_base(problems)
		_check_spawns(problems)
	return problems


## Types of the enemies in order of appearance.
func enemy_types() -> Array[Tank.EnemyType]:
	var types: Array[Tank.EnemyType] = []
	for symbol: String in enemies:
		types.append(ENEMY_SYMBOLS.find(symbol) as Tank.EnemyType)
	return types


## Top left corner of the base in half tiles.
func find_base() -> Vector2i:
	for row: int in SIZE:
		var column: int = rows[row].find("E")
		if column >= 0:
			return Vector2i(column, row)
	return Vector2i(-1, -1)


## Half tiles of the wall around the base: the brick that touches it, corners included.
func find_wall() -> Array[Vector2i]:
	var wall: Array[Vector2i] = []
	var base: Vector2i = find_base()
	for row: int in range(maxi(0, base.y - 1), mini(SIZE, base.y + 3)):
		for column: int in range(maxi(0, base.x - 1), mini(SIZE, base.x + 3)):
			if rows[row][column] == "B":
				wall.append(Vector2i(column, row))
	return wall


func _check_base(problems: PackedStringArray) -> void:
	var count: int = "".join(rows).count("E")
	if count == 0:
		problems.append("no base")
	elif count != 4 or _symbols_under(find_base()) != "EEEE":
		problems.append("base must be a single 2 × 2 block")


func _check_spawns(problems: PackedStringArray) -> void:
	if enemy_spawns.is_empty():
		problems.append("no enemy spawn points")
	if player_spawns.is_empty():
		problems.append("no player spawn points")
	var checked: Array[Vector2i] = []
	for spawn: Vector2i in enemy_spawns + player_spawns:
		if not Rect2i(0, 0, SIZE - 1, SIZE - 1).has_point(spawn):
			problems.append("spawn point %s is outside the field" % spawn)
			continue
		for symbol: String in _symbols_under(spawn):
			if BLOCKING_SYMBOLS.contains(symbol):
				problems.append("spawn point %s is occupied" % spawn)
				break
		for other: Vector2i in checked:
			if absi(other.x - spawn.x) < 2 and absi(other.y - spawn.y) < 2:
				problems.append("spawn points %s and %s overlap" % [other, spawn])
		checked.append(spawn)


# The four symbols of a 2 × 2 block. There are no symbols beyond the field border.
func _symbols_under(corner: Vector2i) -> String:
	var result: String = ""
	for row: int in range(corner.y, mini(corner.y + 2, SIZE)):
		result += rows[row].substr(corner.x, 2)
	return result
