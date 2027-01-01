extends "res://tests/support/core_test.gd"
## Models of the enemies beside the field. Without a window Godot does not store MultiMesh transforms, so what is
## visible is asked from the reserve itself.

const THEMES: Array[String] = [
	"res://game/assets/themes/placeholder/placeholder.tres", "res://game/assets/themes/diorama/diorama.tres",
]
const ALL: int = Stage.ENEMY_COUNT

var view: GameView


func test_every_enemy_has_its_model() -> void:
	for path: String in THEMES:
		for enemies: String in ["BBBFBBFBRBFBARFRAFRA", "ARFB".repeat(5), "R".repeat(ALL)]:
			stage.enemies = enemies
			_open(path)
			var title: String = "%s, %s" % [enemies, path]
			check_eq(_missing(), [], "all are there: " + title)
			var reserve: EnemyReserve = view.get("_reserve")
			var batches: Dictionary = reserve.get("_batches")
			var models: Array = []
			for index: int in ALL:
				var type: Tank.EnemyType = Stage.ENEMY_SYMBOLS.find(enemies[index]) as Tank.EnemyType
				check_eq((reserve.get("_types") as Array)[index], type, "type %d: %s" % [index, title])
				models.append([type, (reserve.get("_copies") as Array)[index]])
				check(not models.slice(0, index).has(models[index]), "a model of its own %d: %s" % [index, title])
				var slot: Marker3D = reserve.get_child(0).get_node("Slots/Slot%02d" % (index + 1))
				check_eq((reserve.get("_slots") as Array)[index], slot.global_transform, "place %d: %s" % [index, title])
			for type: Tank.EnemyType in batches:
				_check_batch(batches[type], type, enemies.count(Stage.ENEMY_SYMBOLS[type]), title)
			_close()


func test_model_shrinks_and_is_gone() -> void:
	for path: String in THEMES:
		_open(path)
		_bring(4)
		aim_at(simulation.tanks[3])
		_step()
		for tick: int in ceili(view.theme.reserve_shrink_seconds * 60) - 1:
			check_eq(_missing(), [], "still shrinking in tick %d" % tick)
			_step()
		check_eq(_missing(), [2], "only its own model is gone: " + path)
		_step()
		check_eq(_missing(), [2], "and nothing else happens")
		_close()


## The last one comes back: a model that is gone grows to its full size, one that still shrinks turns around.
func test_model_of_returned_enemy_grows_back() -> void:
	for path: String in THEMES:
		for wait_until_gone: bool in [true, false]:
			_open(path)
			_bring(4)
			aim_at(simulation.tanks[3])
			_step()
			var ticks: int = ceili(view.theme.reserve_shrink_seconds * 60)
			if wait_until_gone:
				_finish_shrinking()
				check_eq(_missing(), [2], "gone")
			else:
				for tick: int in 5:
					_step()
			var left: Dictionary = (view.get("_reserve") as EnemyReserve).get("_ticks_left")
			var before: int = left.get(2, 0)
			balance.enemy_limit = 0
			simulation.bonuses = [Bonus.new(0, Bonus.Type.TANK, simulation.tanks[1].position)]
			for tick: int in range(1, ticks + 1):
				_step()
				check_eq(left[2], mini(before + tick, ticks), "grows in tick %d: %s" % [tick, path])
			check_eq(_missing(), [], "all are there: " + path)
			_close()


func test_two_bullets_in_one_tick_and_grenade() -> void:
	_open()
	_bring(4)
	aim_at(simulation.tanks[1])
	aim_at(simulation.tanks[4])
	_finish_shrinking()
	check_eq(_missing(), [0, 3], "two in one tick")
	simulation.bonuses = [Bonus.new(0, Bonus.Type.GRENADE, simulation.players[0].tank.position)]
	_step()
	check(events_of(GameEvent.Type.TANK_DESTROYED).size() >= 2, "the grenade works")
	_finish_shrinking()
	var gone: Array = _missing()
	var remaining: Array[int] = simulation.remaining_order()
	check(gone.has(1) and gone.has(2), "destroyed by the grenade")
	check_eq(gone, range(ALL).filter(func(index: int) -> bool: return not remaining.has(index)), "nobody else")
	_close()


func test_enemy_outside_of_the_order_has_no_model() -> void:
	_open()
	aim_at(add_enemy(Vector2i(10, 10) * HALF, Direction.UP))
	_step()
	check_eq(events_of(GameEvent.Type.TANK_DESTROYED).size(), 1, "destroyed")
	_finish_shrinking()
	check_eq(_missing(), [], "all models stay")
	_close()


func test_new_battle_starts_with_all_models() -> void:
	_open()
	_bring(2)
	aim_at(simulation.tanks[1])
	_finish_shrinking()
	aim_at(simulation.tanks[1])
	_step()
	var old: Simulation = simulation
	# One model is gone and another one is shrinking.
	simulation = Simulation.new(stage, balance, make_generator())
	view.show_simulation(simulation)
	check_eq(_missing(), [], "all are back")
	check_eq(view.get_children().filter(func(child: Node) -> bool: return child is EnemyReserve).size(), 1, "one reserve")
	view.show_simulation(old)
	check_eq(_missing(), [0, 1], "a battle in progress is shown as it is, nothing shrinks")
	# The field behind the menu.
	view.show_simulation(Simulation.new(stage, balance, make_generator(), 0))
	check_eq(_missing(), [], "all without players as well")
	_close()


func test_other_theme_replaces_the_models() -> void:
	_open(THEMES[0])
	view.theme = load(THEMES[1])
	view.show_simulation(simulation)
	_check_batch((view.get("_reserve") as EnemyReserve).get("_batches")[Tank.EnemyType.BASIC], Tank.EnemyType.BASIC, ALL, "new theme")
	_close()


## The models of the scene for this type are drawn, `count` times. An armored enemy is undamaged.
func _check_batch(batch: ModelBatch, type: Tank.EnemyType, count: int, title: String) -> void:
	var source: Node = view.theme.enemy_tank(type, balance.enemies[type].hits).instantiate()
	var expected: Array = source.find_children("*", "MeshInstance3D", true, false).map(func(node: MeshInstance3D) -> Mesh: return node.mesh)
	var drawn: Array = batch.get_children().map(func(node: MultiMeshInstance3D) -> Mesh: return node.multimesh.mesh)
	check_eq(drawn, expected, "model of type %d: %s" % [type, title])
	for node: MultiMeshInstance3D in batch.get_children():
		check_eq(node.multimesh.instance_count, count, "number of type %d: %s" % [type, title])
		check_eq(node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadows: " + title)
	source.free()


func _open(path: String = THEMES[0]) -> void:
	balance.enemy_limit = 4
	start(Vector2i(0, 20) * HALF, Direction.UP)
	view = GameView.new()
	view.theme = load(path)
	tree.root.add_child(view)
	view.show_simulation(simulation)


func _close() -> void:
	view.free()


func _step() -> void:
	wait(1)
	view.refresh()


func _finish_shrinking() -> void:
	for tick: int in ceili(view.theme.reserve_shrink_seconds * 60):
		_step()


## The first enemies arrive and are moved away from the points.
func _bring(count: int) -> void:
	for index: int in count:
		while simulation.tanks.size() < index + 2:
			_step()
		simulation.tanks[-1].position = Vector2i(index * 4, 14) * HALF


func _missing() -> Array:
	var reserve: EnemyReserve = view.get("_reserve")
	return range(ALL).filter(func(index: int) -> bool: return not reserve.has(index))
