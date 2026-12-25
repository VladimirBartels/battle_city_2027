extends "res://tests/support/core_test.gd"
## Numbers during the battle and messages about its outcome.


func test_hud_shows_lives_and_enemies() -> void:
	var hud: Hud = _open("res://game/ui/hud.tscn")
	balance.enemy_limit = 4
	start(Vector2i(0, 24) * HALF, Direction.UP)
	hud.refresh(simulation)
	check_eq(_text(hud, "Numbers/Lives"), "Lives: 3", "lives")
	check_eq(_text(hud, "Numbers/Score"), "Score: 0", "score")
	check_eq(_text(hud, "Enemies"), "Enemies: 20", "enemies")
	wait(1)
	aim_at(simulation.players[0].tank)
	aim_at(simulation.tanks[1])
	wait(1)
	hud.refresh(simulation)
	check_eq(_text(hud, "Numbers/Lives"), "Lives: 2", "a life lost")
	check_eq(_text(hud, "Enemies"), "Enemies: 19", "an enemy destroyed")
	start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
	simulation.players[1].lives = 1
	simulation.players[1].score = 700
	hud.refresh(simulation)
	check_eq(_text(hud, "Numbers/Lives"), "Lives P1: 3\nLives P2: 1", "two players")
	check_eq(_text(hud, "Numbers/Score"), "Score P1: 0\nScore P2: 700", "scores of two players")
	hud.free()


func test_outcome_says_why() -> void:
	var outcome: Outcome = _open("res://game/ui/outcome.tscn")
	start(Vector2i(0, 24) * HALF, Direction.UP)
	outcome.refresh(simulation)
	check(not outcome.visible, "hidden during the battle")
	simulation.state = Simulation.State.WON
	simulation.players[0].score = 1300
	_check_outcome(outcome, "Victory", "All enemies destroyed")
	simulation.state = Simulation.State.GAME_OVER
	_check_outcome(outcome, "Defeat", "No lives left")
	simulation.field.base_alive = false
	_check_outcome(outcome, "Defeat", "Base destroyed")
	simulation.state = Simulation.State.PLAYING
	outcome.refresh(simulation)
	check(not outcome.visible, "hidden again after a restart")
	outcome.free()


func test_notice_disappears() -> void:
	var notice: Notice = _open("res://game/ui/notice.tscn")
	check(not notice.visible, "hidden at first")
	(notice.get_node("Timer") as Timer).wait_time = 0.05
	notice.show_text("Sound off")
	notice.show_text("Sound on")
	check(notice.visible, "visible")
	check_eq(_text(notice, "Plate/Text"), "Sound on", "the last text")
	await tree.create_timer(0.2).timeout
	check(not notice.visible, "gone by itself")
	notice.free()


func _check_outcome(outcome: Outcome, title: String, reason: String) -> void:
	outcome.refresh(simulation)
	check(outcome.visible, "visible: " + reason)
	check_eq(_text(outcome, "Plate/Lines/Title"), title, "title")
	check_eq(_text(outcome, "Plate/Lines/Reason"), reason, "reason")
	check_eq(_text(outcome, "Plate/Lines/Score"), "Score: 1300", "score")


func _open(path: String) -> Node:
	var packed: PackedScene = load(path)
	var node: Node = packed.instantiate()
	tree.root.add_child(node)
	return node


func _text(parent: Node, path: String) -> String:
	return (parent.get_node(path) as Label).text
