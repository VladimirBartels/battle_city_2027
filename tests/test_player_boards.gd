extends "res://tests/support/core_test.gd"
## Boards beside the field with the tank, the lives and the stars of every player.

const THEMES: Array[String] = [
	"res://game/assets/themes/placeholder/placeholder.tres", "res://game/assets/themes/diorama/diorama.tres",
]
const PLACE: Vector2i = Vector2i(0, 20) * HALF

var view: GameView


func test_stars_and_loss_of_a_tank() -> void:
	for path: String in THEMES:
		_open(path)
		_check(0, 3, 0, "start")
		for stars: int in [1, 2, 3]:
			_take(Bonus.Type.STAR)
			_check(0, 3, stars, "after a star")
		for stars: int in [2, 1, 0]:
			aim_at(simulation.players[0].tank)
			_step()
			_check(0, 3, stars, "after a hit")
		aim_at(simulation.players[0].tank)
		_step()
		check(simulation.players[0].tank == null, "the tank is destroyed")
		_check(0, 2, 0, "waiting for a new tank")
		while simulation.players[0].tank == null:
			_step()
		_check(0, 2, 0, "with a new tank")
		view.free()


func test_lives_gained() -> void:
	_open()
	_take(Bonus.Type.TANK)
	_check(0, 4, 0, "a bonus")
	simulation.players[0].score = balance.extra_life_score - balance.bonus_points
	_take(Bonus.Type.HELMET)
	_check(0, 5, 0, "enough points")
	view.free()


## The first player is out while the second one goes on.
func test_two_players_and_no_lives_left() -> void:
	for path: String in THEMES:
		_open(path, 2)
		simulation.players[1].tank.stars = 2
		_step()
		_check(0, 3, 0, "first")
		_check(1, 3, 2, "second")
		simulation.players[0].lives = 1
		aim_at(simulation.players[0].tank)
		_step()
		check_eq(simulation.state, Simulation.State.PLAYING, "the battle goes on")
		_check(0, 0, 0, "first is out")
		_check(1, 3, 2, "second as before")
		view.free()


func test_boards_in_new_battle_and_menu() -> void:
	_open(THEMES[1], 2)
	simulation.players[0].tank.stars = 3
	simulation.players[1].lives = 0
	_step()
	simulation = Simulation.new(stage, balance, make_generator())
	view.show_simulation(simulation)
	_check(0, 3, 0, "a new battle")
	check_eq(_boards().size(), 1, "one player, one board")
	view.show_simulation(Simulation.new(stage, balance, make_generator(), 0))
	check_eq(_boards().size(), 0, "no players, no boards")
	view.free()


func test_nothing_is_done_without_a_change() -> void:
	_open()
	var tank: Node = _boards()[0].get_node("Tank").get_child(0)
	(_boards()[0].get_node("Lives") as Label3D).text = "untouched"
	simulation.players[0].tank.position.x += TILE
	_step()
	check_eq((_boards()[0].get_node("Lives") as Label3D).text, "untouched", "the text is not set again")
	simulation.players[0].lives = 2
	_step()
	check(_boards()[0].get_node("Tank").get_child(0) == tank, "the same model with another number of lives")
	_check(0, 2, 0, "but the number is new")
	view.free()


func _check(index: int, lives: int, stars: int, title: String) -> void:
	title = "%s, player %d, %s" % [title, index + 1, view.theme.resource_path]
	var board: Node3D = _boards()[index]
	check_eq((board.get_node("Lives") as Label3D).text, str(lives), "lives: " + title)
	check_eq((board.get_node("Out") as Node3D).visible, lives == 0, "out: " + title)
	for star: int in Tank.MAX_STARS:
		check_eq((board.get_node("Stars/Star%d" % (star + 1)) as Node3D).visible, star < stars, "star %d: %s" % [star + 1, title])
	var models: Array[Node] = board.get_node("Tank").get_children()
	var looks: Array = models.map(func(node: Node) -> String: return node.scene_file_path)
	check_eq(looks, [view.theme.player_tank(index, stars).resource_path] if lives > 0 else [], "tank: " + title)
	for mesh: MeshInstance3D in board.get_node("Tank").find_children("*", "MeshInstance3D", true, false):
		check_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow: " + title)


func _boards() -> Array[Node3D]:
	return (view.get("_player_boards") as PlayerBoards).get("_boards")


func _open(path: String = THEMES[0], player_count: int = 1) -> void:
	start(PLACE, Direction.UP, 0, player_count)
	view = GameView.new()
	view.theme = load(path)
	tree.root.add_child(view)
	view.show_simulation(simulation)


func _step() -> void:
	wait(1)
	view.refresh()


func _take(type: Bonus.Type) -> void:
	simulation.bonuses = [Bonus.new(0, type, simulation.players[0].tank.position)]
	_step()
