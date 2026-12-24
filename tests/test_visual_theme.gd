extends "res://tests/support/base_test.gd"
## Contents of the visual themes: a missing or misplaced scene would show up only in the middle of a battle.

const DIORAMA: String = "res://game/assets/themes/diorama/diorama.tres"
const PLACEHOLDER: String = "res://game/assets/themes/placeholder/placeholder.tres"
const MODELS: String = "res://game/assets/models/"


func test_themes_are_complete() -> void:
	for path: String in [DIORAMA, PLACEHOLDER]:
		var theme: VisualTheme = load(path)
		check_eq(theme.player_tanks.size(), Tank.MAX_STARS + 1, "%s: a tank for every star level" % path)
		var balance: Balance = load("res://game/data/balance.tres")
		var hits: int = balance.enemies[Tank.EnemyType.ARMORED].hits
		check_eq(theme.enemy_armored.size(), hits, "%s: an armored tank for every number of hits" % path)
		for property: Dictionary in theme.get_property_list():
			if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_check_field(path, property["name"], theme.get(property["name"]))


func test_environment_has_one_sky_and_one_sun() -> void:
	for path: String in [DIORAMA, PLACEHOLDER]:
		var theme: VisualTheme = load(path)
		var environment: Node = theme.environment.instantiate()
		check_eq(environment.find_children("*", "WorldEnvironment", true, false).size(), 1, path + ": sky")
		check_eq(environment.find_children("*", "DirectionalLight3D", true, false).size(), 1, path + ": sun")
		check_eq(environment.find_children("*", "Camera3D", true, false).size(), 0, path + ": the camera is not its own")
		environment.free()


func test_diorama_player_tank_by_stars() -> void:
	var theme: VisualTheme = load(DIORAMA)
	for stars: int in Tank.MAX_STARS + 1:
		check_eq(theme.player_tank(stars).resource_path, MODELS + "tank_player_%d.tscn" % stars, "%d stars" % stars)


func test_diorama_enemy_by_type_and_hits() -> void:
	var theme: VisualTheme = load(DIORAMA)
	_check_enemy(theme, Tank.EnemyType.BASIC, 1, "basic")
	_check_enemy(theme, Tank.EnemyType.FAST, 1, "fast")
	_check_enemy(theme, Tank.EnemyType.RAPID_FIRE, 1, "rapid")
	# The models are named by hits taken, the game counts hits left.
	_check_enemy(theme, Tank.EnemyType.ARMORED, 4, "armored_0")
	_check_enemy(theme, Tank.EnemyType.ARMORED, 3, "armored_1")
	_check_enemy(theme, Tank.EnemyType.ARMORED, 2, "armored_2")
	_check_enemy(theme, Tank.EnemyType.ARMORED, 1, "armored_3")


func _check_enemy(theme: VisualTheme, type: Tank.EnemyType, hits_left: int, model: String) -> void:
	check_eq(theme.enemy_tank(type, hits_left).resource_path, MODELS + "tank_enemy_%s.tscn" % model, model)


func _check_field(path: String, field: String, value: Variant) -> void:
	var title: String = "%s: %s" % [path, field]
	if value is PackedColorArray:
		# Tints are optional.
		return
	if value is float:
		check(value > 0.0, title + " is not set")
		return
	if value is Material:
		return
	if field.ends_with("_overlay"):
		check(false, title + " is not set")
		return
	var scenes: Array = value if value is Array else [value]
	for scene: PackedScene in scenes:
		if scene == null:
			check(false, title + " is not set")
			continue
		var node: Node = scene.instantiate()
		check(node is Node3D, title + " is not a 3D scene")
		if field == "points_popup":
			check(node is Label3D, title + " has no text")
		else:
			check(not node.find_children("*", "MeshInstance3D", true, false).is_empty(), title + " has nothing to show")
		node.free()
