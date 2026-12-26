extends "res://tests/support/base_test.gd"
## Contents of the visual themes: a missing or misplaced scene would show up only in the middle of a battle.

const DIORAMA: String = "res://game/assets/themes/diorama/diorama.tres"
const PLACEHOLDER: String = "res://game/assets/themes/placeholder/placeholder.tres"
const MODELS: String = "res://game/assets/models/"


func test_themes_are_complete() -> void:
	for path: String in [DIORAMA, PLACEHOLDER]:
		var theme: VisualTheme = load(path)
		check_eq(theme.player_tanks.size(), Tank.MAX_STARS + 1, "%s: a tank for every star level" % path)
		check_eq(theme.player_2_tanks.size(), Tank.MAX_STARS + 1, "%s: the same for the second player" % path)
		var balance: Balance = load("res://game/data/balance.tres")
		var hits: int = balance.enemies[Tank.EnemyType.ARMORED].hits
		check_eq(theme.enemy_armored.size(), hits, "%s: an armored tank for every number of hits" % path)
		for property: Dictionary in theme.get_property_list():
			if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_check_field(path, property["name"], theme.get(property["name"]))


func test_diorama_uses_only_its_own_assets() -> void:
	var theme: VisualTheme = load(DIORAMA)
	for property: Dictionary in theme.get_property_list():
		var value: Variant = theme.get(property["name"]) if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE else null
		# The text with points has no other version.
		if value is Resource and property["name"] != "points_popup":
			check(not (value as Resource).resource_path.contains("placeholder"), "placeholder in the diorama: " + property["name"])
	for stars: int in range(1, Tank.MAX_STARS + 1):
		var material: Material = theme.enemy_star_materials[stars - 1]
		check_eq(material.resource_path, "res://game/assets/materials/enemy_rank_%d.tres" % stars, "red of %d stars" % stars)
	for type: Bonus.Type in Bonus.Type.values():
		var name: String = (Bonus.Type.find_key(type) as String).to_lower()
		check_eq(theme.bonus(type).resource_path, MODELS + "bonus_%s.tscn" % name, name)


func test_effect_animation_fits_its_time() -> void:
	for path: String in [DIORAMA, PLACEHOLDER]:
		var theme: VisualTheme = load(path)
		for field: String in ["spawn_effect", "explosion", "base_explosion", "bullet_impact", "bonus_pickup", "points_popup", "life_popup"]:
			var node: Node = (theme.get(field) as PackedScene).instantiate()
			var players: Array[Node] = node.find_children("*", "AnimationPlayer", true, false)
			check_eq(players.size(), 1, "%s: %s has an animation" % [path, field])
			for player: AnimationPlayer in players:
				check(not player.autoplay.is_empty(), "%s: %s starts by itself" % [path, field])
				var length: float = player.get_animation(player.autoplay).length
				check(is_equal_approx(length, theme.get(field + "_seconds")), "%s: %s takes %s s" % [path, field, length])
			node.free()


func test_environment_has_one_sky_and_one_sun() -> void:
	for path: String in [DIORAMA, PLACEHOLDER]:
		var theme: VisualTheme = load(path)
		var environment: Node = theme.environment.instantiate()
		check_eq(environment.find_children("*", "WorldEnvironment", true, false).size(), 1, path + ": sky")
		check_eq(environment.find_children("*", "DirectionalLight3D", true, false).size(), 1, path + ": sun")
		check_eq(environment.find_children("*", "Camera3D", true, false).size(), 0, path + ": the camera is not its own")
		environment.free()


## 2 columns, row by row from the top, on the table to the right of the field.
func test_reserve_has_a_slot_for_every_enemy() -> void:
	for path: String in [DIORAMA, PLACEHOLDER]:
		var reserve: Node = (load(path) as VisualTheme).reserve.instantiate()
		check_eq(reserve.get_node("Slots").get_child_count(), Stage.ENEMY_COUNT, path + ": slots")
		var last: Vector3 = Vector3.ZERO
		for index: int in Stage.ENEMY_COUNT:
			var slot: Marker3D = reserve.get_node_or_null("Slots/Slot%02d" % (index + 1))
			check(slot != null, "%s: slot %d" % [path, index + 1])
			if slot == null:
				continue
			var place: Vector3 = (slot.get_parent() as Node3D).transform * slot.position
			check(place.x > 13.5 and place.z < 6.5, "%s: slot %d is beside the upper half of the field" % [path, index + 1])
			if index % 2 == 0:
				check(place.z > last.z, "%s: slot %d starts a new row" % [path, index + 1])
			else:
				check(place.x > last.x and is_equal_approx(place.z, last.z), "%s: slot %d is to the right" % [path, index + 1])
			last = place
		reserve.free()


## `PlayerBoards` finds the parts by these names.
func test_player_board_has_its_parts() -> void:
	for path: String in [DIORAMA, PLACEHOLDER]:
		var board: Node = (load(path) as VisualTheme).player_board.instantiate()
		check(board.get_node_or_null("Tank") is Marker3D, path + ": place of the tank")
		check(board.get_node_or_null("Lives") is Label3D, path + ": number of lives")
		check(board.get_node_or_null("Out") is Node3D, path + ": out")
		for star: int in Tank.MAX_STARS:
			check(board.get_node_or_null("Stars/Star%d" % (star + 1)) is Node3D, "%s: star %d" % [path, star + 1])
		board.free()


func test_diorama_player_tank_by_stars() -> void:
	var theme: VisualTheme = load(DIORAMA)
	for stars: int in Tank.MAX_STARS + 1:
		check_eq(theme.player_tank(0, stars).resource_path, MODELS + "tank_player_%d.tscn" % stars, "%d stars" % stars)
		check_eq(theme.player_tank(1, stars).resource_path, MODELS + "tank_player2_%d.tscn" % stars, "second player, %d stars" % stars)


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
		var shader: Shader = (value as ShaderMaterial).shader if value is ShaderMaterial else null
		check(not value is ShaderMaterial or shader != null, title + " has no shader")
		return
	if field.ends_with("_overlay"):
		check(false, title + " is not set")
		return
	if field == "enemy_star_materials":
		check_eq((value as Array).size(), Tank.MAX_STARS, title + ": one for every star")
		for material: Material in value:
			_check_field(path, field + " item", material)
		return
	var scenes: Array = value if value is Array else [value]
	for scene: PackedScene in scenes:
		if scene == null:
			check(false, title + " is not set")
			continue
		var node: Node = scene.instantiate()
		check(node is Node3D, title + " is not a 3D scene")
		if field == "player_boards":
			check(node.has_node("Board1") and node.has_node("Board2"), title + " has no places for two players")
		elif field == "base_board":
			for flag: int in BaseBoard.FLAG_COUNT:
				check(node.has_node("Flag%d" % (flag + 1)), "%s has no flag %d" % [title, flag + 1])
		elif field == "points_popup":
			check(node is Label3D, title + " has no text")
		elif field == "life_popup":
			check(node.has_node("Heart") and node.has_node("Text"), title + " has no heart or no text")
		else:
			check(not node.find_children("*", "MeshInstance3D", true, false).is_empty(), title + " has nothing to show")
		node.free()
