extends "res://tests/support/core_test.gd"
## The hash that two copies of a battle compare has to notice every difference that matters. New variables of the
## classes have to get into it as well: this test finds one that was forgotten.

const FixedSource: GDScript = preload("res://tests/support/fixed_source.gd")

## What is left out, with the reason.
const NOT_IN_THE_HASH: Dictionary[String, String] = {
	"Simulation.events": "only for view and sound",
	"Simulation.enemy_order": "comes from the stage and never changes",
	"Simulation.wall": "comes from the stage and never changes",
	"Simulation._stage": "in the fingerprint of the rules",
	"Simulation._balance": "in the fingerprint of the rules",
	"Field.base_position": "comes from the stage and never changes",
	"EnemySource._tank": "its numbers come with the simulation",
	"EnemySource._simulation": "the same",
	"EnemySource._behavior": "in the fingerprint of the rules",
	"EnemySource._generator": "that of the commands, which are in the hash",
}

var commands: BattleCommands


func test_every_variable_counts() -> void:
	_open()
	for object: Object in [
		simulation, simulation.field, simulation.players[1], simulation.tanks[0], simulation.tanks[2], simulation.bullets[0],
		simulation.bonuses[1], (commands.get("_enemy_sources") as Dictionary).values()[0],
	]:
		_check_variables(object)


func test_generators_and_order_count() -> void:
	_open()
	for generator: RandomNumberGenerator in [simulation.get("_generator"), commands.get("_generator")]:
		var before: int = commands.state_hash()
		generator.randi()
		check(commands.state_hash() != before, "the state of a generator")
	var hash_before: int = commands.state_hash()
	simulation.tanks.reverse()
	check(commands.state_hash() != hash_before, "the order of the tanks: they move in it")
	hash_before = commands.state_hash()
	simulation.bonuses.reverse()
	check(commands.state_hash() != hash_before, "the order of the bonuses: a tank takes them in it")


func test_every_bonus_counts() -> void:
	_open()
	var hashes: Dictionary[int, bool] = {}
	while true:
		hashes[commands.state_hash()] = true
		if simulation.bonuses.is_empty():
			break
		simulation.bonuses.pop_back()
	check_eq(hashes.size(), 3, "with two, one and none")


func test_the_same_battle_has_the_same_hash() -> void:
	_open()
	var before: int = commands.state_hash()
	check_eq(commands.state_hash(), before, "asking changes nothing")
	check(before >= 0 and before <= 0xffffffff, "32 bits")
	var first: BattleCommands = commands
	_open()
	check_eq(commands.state_hash(), before, "another copy")
	check(first != commands, "really another one")


func _open() -> void:
	balance.enemy_limit = 4
	balance.enemy_interval = 1
	simulation = Simulation.new(stage, balance, make_generator(5), 2)
	commands = BattleCommands.new(
		simulation, [FixedSource.new(), FixedSource.new()] as Array[CommandSource],
		(load("res://game/data/balance.tres") as Balance).enemy_behavior, make_generator(6)
	)
	for tick: int in 20:
		simulation.tick(commands.next_commands())
	simulation.bonuses = [
		Bonus.new(3, Bonus.Type.STAR, Vector2i(5, 5) * HALF), Bonus.new(4, Bonus.Type.TANK, Vector2i(9, 5) * HALF),
	]
	add_bullet(Tank.Team.PLAYER, Vector2i(9, 9) * HALF, Direction.UP)
	(simulation.get("_destroyed") as Array).append(7)


func _check_variables(object: Object) -> void:
	var type: String = (object.get_script() as GDScript).get_global_name()
	var checked: int = 0
	for property: Dictionary in object.get_property_list():
		var name: String = property["name"]
		if not (property["usage"] as int) & PROPERTY_USAGE_SCRIPT_VARIABLE or NOT_IN_THE_HASH.has("%s.%s" % [type, name]):
			continue
		var value: Variant = object.get(name)
		var other: Variant = _other_value(value)
		if other == null:
			# The generator of the simulation has a test of its own, and so have the objects in the lists.
			check(value is RandomNumberGenerator or value is Field, "%s.%s is of a kind this test does not know" % [type, name])
			continue
		var before: int = commands.state_hash()
		object.set(name, other)
		check(commands.state_hash() != before, "%s.%s is not in the hash" % [type, name])
		object.set(name, value)
		check_eq(commands.state_hash(), before, "%s.%s is back" % [type, name])
		checked += 1
	check(checked > 0, "variables of " + type)


# null: nothing to put in its place.
func _other_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_INT:
			return (value as int) + 1
		TYPE_BOOL:
			return not value
		TYPE_VECTOR2I:
			return (value as Vector2i) + Vector2i.DOWN
		TYPE_PACKED_BYTE_ARRAY:
			var bytes: PackedByteArray = (value as PackedByteArray).duplicate()
			bytes[-1] = bytes[-1] + 1
			return bytes
		TYPE_ARRAY:
			var list: Array = (value as Array).duplicate()
			if not list.is_empty():
				list.pop_back()
				return list
		TYPE_OBJECT:
			if value is Player:
				return simulation.players[0]
			if value is Tank:
				return simulation.tanks[0]
		TYPE_NIL:
			return simulation.players[0]
	return null
