class_name PlayerBoards
extends Node3D
## A board beside the field for every player of the battle: the tank as it looks now, lives and stars.
## The board of a player without lives left has no tank.

var _players: Array[Player]
var _theme: VisualTheme
## By index of the player.
var _boards: Array[Node3D] = []
## What each board shows: lives and stars.
var _shown: Array[Vector2i] = []


func _init(theme: VisualTheme, players: Array[Player]) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_theme = theme
	_players = players
	var places: Node3D = theme.player_boards.instantiate()
	add_child(places)
	for index: int in players.size():
		var board: Node3D = theme.player_board.instantiate()
		places.get_node("Board%d" % (index + 1)).add_child(board)
		_boards.append(board)
		_shown.append(_state(players[index]))
		_show(index)


## Once per tick.
func refresh() -> void:
	for index: int in _players.size():
		var state: Vector2i = _state(_players[index])
		if state != _shown[index]:
			_shown[index] = state
			_show(index)


# Without a tank there are no stars: they are lost with it.
static func _state(player: Player) -> Vector2i:
	return Vector2i(player.lives, player.tank.stars if player.tank != null else 0)


func _show(index: int) -> void:
	var board: Node3D = _boards[index]
	var lives: int = _shown[index].x
	var stars: int = _shown[index].y
	(board.get_node("Lives") as Label3D).text = str(lives)
	(board.get_node("Out") as Node3D).visible = lives == 0
	for star: int in Tank.MAX_STARS:
		(board.get_node("Stars/Star%d" % (star + 1)) as Node3D).visible = star < stars
	_show_tank(board.get_node("Tank"), _theme.player_tank(index, stars) if lives > 0 else null)


# null removes the model.
func _show_tank(place: Node3D, scene: PackedScene) -> void:
	if place.get_child_count() > 0:
		if scene != null and place.get_child(0).scene_file_path == scene.resource_path:
			return
		place.get_child(0).free()
	if scene == null:
		return
	var tank: Node3D = scene.instantiate()
	# Its shadow would be hardly visible, like those of the enemy reserve.
	for mesh: MeshInstance3D in tank.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	place.add_child(tank)
