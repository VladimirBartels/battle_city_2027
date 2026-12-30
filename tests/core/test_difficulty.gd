extends "res://tests/support/base_test.gd"
## The levels of difficulty as they are shipped.

var base: Balance = load("res://game/data/balance.tres")


func test_values_of_the_levels() -> void:
	check_eq(_differences(Difficulty.Level.MEDIUM), {}, "medium is the base in every value")
	check_eq(_differences(Difficulty.Level.HARD), {
		"start_lives": 2, "enemy_interval": 120, "enemy_behavior:min_shot_interval": 30, "enemy_behavior:max_shot_interval": 110,
		"enemy_behavior:toward_base_weight": 6, "enemy_behavior:breakable_weight": 3, "extra_life_score": 30000,
	}, "hard")
	check_eq(_differences(Difficulty.Level.EXPERT), {
		"start_lives": 2, "enemy_interval": 60, "enemy_behavior:min_shot_interval": 20, "enemy_behavior:max_shot_interval": 70,
		"enemy_behavior:toward_base_weight": 8, "enemy_behavior:breakable_weight": 4, "extra_life_score": 40000,
	}, "expert")
	var easy: Dictionary[String, int] = _differences(Difficulty.Level.EASY)
	var partner: Dictionary[String, int] = {}
	for path: String in easy.keys():
		if path.begins_with("partner_behavior:"):
			partner[path] = easy[path]
			easy.erase(path)
	check_eq(easy, {
		"start_lives": 5, "enemy_interval": 270, "enemy_behavior:min_shot_interval": 70, "enemy_behavior:max_shot_interval": 250,
	}, "easy without the partner")
	check(not partner.is_empty(), "the partner of easy is another one")
	var normal: PartnerBehavior = base.partner_behavior
	var active: PartnerBehavior = _make(Difficulty.Level.EASY).partner_behavior
	check(active.reaction_time < normal.reaction_time and active.aim_time < normal.aim_time, "it notices and aims faster")
	check(active.min_shot_interval < normal.min_shot_interval and active.max_shot_interval < normal.max_shot_interval, "shoots more often")
	check(active.dodge_chance > normal.dodge_chance, "dodges more often")
	check(active.home_row < normal.home_row and active.home_row >= normal.home_row / 2, "has more of the field, but not the top")


## Every name in a level is a value of the balance, and none of them is there without need.
func test_every_change_counts() -> void:
	for level: Difficulty.Level in Difficulty.TITLES:
		check_eq(_differences(level).size(), _load(level).changes.size(), Difficulty.TITLES[level])


func test_base_stays_as_it_is() -> void:
	var before: Dictionary[String, Variant] = _values(base)
	check(before.size() > 60, "%d values" % before.size())
	for level: Difficulty.Level in Difficulty.TITLES:
		var made: Balance = _make(level)
		check_eq(_values(base), before, "after making " + Difficulty.TITLES[level])
		# Nothing is shared either.
		made.enemies[0].speed += 1
		made.enemy_behavior.turn_chance += 1
		made.partner_behavior.sight += 1
		made.flashing_enemies[0] += 1
		made.pierces_steel[0] = true
		check_eq(_values(base), before, "after changing " + Difficulty.TITLES[level])


## A change of one level reaches neither the others nor what is made of any of them later.
func test_levels_share_nothing() -> void:
	var levels: Array = Difficulty.TITLES.keys()
	var made: Array[Balance] = []
	for level: Difficulty.Level in levels:
		made.append(_make(level))
	var before: Array = made.map(func(balance: Balance) -> Dictionary: return _values(balance))
	for index: int in made.size():
		made[index].extra_life_score += 1
		made[index].enemy_behavior.toward_base_weight += 1
		made[index].partner_behavior.sight += 1
		made[index].enemies[0].speed += 1
		for other: int in made.size():
			var title: String = "%s after changing %s" % [Difficulty.TITLES[levels[other]], Difficulty.TITLES[levels[index]]]
			check_eq(_values(made[other]) == before[other], other > index, title)
			check_eq(_values(_make(levels[other])) == before[other], true, "made again: " + title)


## They are in the settings file and in the greeting to a friend.
func test_numbers_of_the_levels_stay() -> void:
	for number: int in 4:
		check_eq(Difficulty.TITLES[number], ["Easy", "Medium", "Hard", "Expert"][number], "number %d" % number)
	check_eq(Difficulty.Level.values(), Difficulty.TITLES.keys(), "every level has a title")


func test_main_scene_has_all_levels_in_order() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	var paths: Array = (main.get("levels") as Array).map(func(level: Difficulty) -> String: return level.resource_path)
	check_eq(paths, Difficulty.Level.values().map(_path), "by number")
	main.free()


func _path(level: Difficulty.Level) -> String:
	return "res://game/data/difficulty_%s.tres" % Difficulty.TITLES[level].to_lower()


func _load(level: Difficulty.Level) -> Difficulty:
	return load(_path(level))


func _make(level: Difficulty.Level) -> Balance:
	return _load(level).make_balance(base)


## What a level has other than the base, by name.
func _differences(level: Difficulty.Level) -> Dictionary[String, int]:
	var values: Dictionary[String, Variant] = _values(_make(level))
	var normal: Dictionary[String, Variant] = _values(base)
	check_eq(values.keys(), normal.keys(), "the same names")
	var result: Dictionary[String, int] = {}
	for path: String in values:
		if values[path] != normal[path]:
			result[path] = values[path]
	return result


## All of a resource and of those in it.
func _values(resource: Resource, prefix: String = "") -> Dictionary[String, Variant]:
	var result: Dictionary[String, Variant] = {}
	for property: Dictionary in resource.get_property_list():
		var usage: int = property["usage"]
		if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE):
			continue
		var name: String = property["name"]
		var value: Variant = resource.get(name)
		if value is Resource:
			result.merge(_values(value as Resource, prefix + name + ":"))
		elif value is Array and (value as Array).any(func(item: Variant) -> bool: return item is Resource):
			for index: int in (value as Array).size():
				result.merge(_values((value as Array)[index] as Resource, "%s%s:%d:" % [prefix, name, index]))
		else:
			# A copy, so that later changes are seen.
			result[prefix + name] = str(value) if typeof(value) >= TYPE_ARRAY else value
	return result
