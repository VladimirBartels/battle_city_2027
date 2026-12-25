extends "res://tests/support/core_test.gd"
## Numbers during the battle and messages about its outcome.


func test_hud_shows_lives_and_enemies() -> void:
	var hud: Hud = _open("res://game/ui/hud.tscn")
	balance.enemy_limit = 4
	start(Vector2i(0, 24) * HALF, Direction.UP)
	hud.refresh(simulation)
	check_eq(_text(hud, "Numbers/Lives"), "Lives: 3", "lives")
	check_eq(_text(hud, "Numbers/Score"), "Score: 0", "score")
	check_eq(_text(hud, "Right/Enemies"), "Enemies: 20", "enemies")
	wait(1)
	aim_at(simulation.players[0].tank)
	aim_at(simulation.tanks[1])
	wait(1)
	hud.refresh(simulation)
	check_eq(_text(hud, "Numbers/Lives"), "Lives: 2", "a life lost")
	check_eq(_text(hud, "Right/Enemies"), "Enemies: 19", "an enemy destroyed")
	start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
	simulation.players[1].lives = 1
	simulation.players[1].score = 700
	hud.refresh(simulation)
	check_eq(_text(hud, "Numbers/Lives"), "Lives P1: 3\nLives P2: 1", "two players")
	check_eq(_text(hud, "Numbers/Score"), "Score P1: 0\nScore P2: 700", "scores of two players")
	hud.free()


func test_outcome_says_why() -> void:
	var outcome: Outcome = _open("res://game/ui/outcome.tscn")
	check(not outcome.visible, "hidden at first")
	start(Vector2i(0, 24) * HALF, Direction.UP)
	simulation.state = Simulation.State.WON
	simulation.players[0].score = 1300
	_check_outcome(outcome, "Victory", "All enemies destroyed")
	simulation.state = Simulation.State.GAME_OVER
	_check_outcome(outcome, "Defeat", "No lives left")
	simulation.field.base_alive = false
	_check_outcome(outcome, "Defeat", "Base destroyed")
	outcome.free()


func test_no_quit_on_ios() -> void:
	var menu: MainMenu = _open("res://game/ui/main_menu.tscn")
	var quit: Button = menu.get_node("Center/Lines/Plate/Items/Quit")
	menu.set_platform("macOS")
	check(quit.visible, "macOS")
	menu.set_platform("iOS")
	check(not quit.visible, "iOS")
	menu.free()


## The designer's theme finds its styles by these names, and is set in one place per scene.
func test_scenes_use_the_theme() -> void:
	var expected: Dictionary[String, Dictionary] = {
		"main_menu": {"Backdrop": "Backdrop", "Center/Lines/Plate/Items/Play": "PlayButton"},
		"pause_menu": {"Backdrop": "Backdrop", "Center/Plate/Items/Title": "HeadingLabel", "Center/Plate/Items/Continue": "PlayButton"},
		"outcome": {"Backdrop": "Backdrop", "Center/Plate/Items/Title": "HeadingLabel", "Center/Plate/Items/PlayAgain": "PlayButton"},
		"hud": {
			"Numbers/Lives": "HudLabel", "Numbers/Score": "HudLabel", "Right/Enemies": "HudLabel", "Right/Pause": "IconButton",
		},
		"notice": {"Plate": "NoticePanel"},
	}
	for scene: String in expected:
		var root: Control = _open("res://game/ui/%s.tscn" % scene)
		check_eq(root.theme.resource_path, "res://game/assets/ui/diorama_ui.tres", "theme of " + scene)
		for path: String in expected[scene]:
			check_eq(String((root.get_node(path) as Control).theme_type_variation), expected[scene][path], "%s: %s" % [scene, path])
		for node: Node in root.find_children("*", "Control", true, false):
			check((node as Control).theme == null, "%s: %s has a theme of its own" % [scene, node.name])
		root.free()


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
	outcome.open(simulation)
	check(outcome.visible, "visible: " + reason)
	check_eq(_text(outcome, "Center/Plate/Items/Title"), title, "title")
	check_eq(_text(outcome, "Center/Plate/Items/Reason"), reason, "reason")
	check_eq(_text(outcome, "Center/Plate/Items/Score"), "Score: 1300", "score")


func _open(path: String) -> Node:
	var packed: PackedScene = load(path)
	var node: Node = packed.instantiate()
	tree.root.add_child(node)
	return node


func _text(parent: Node, path: String) -> String:
	return (parent.get_node(path) as Label).text
