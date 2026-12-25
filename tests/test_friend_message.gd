extends "res://tests/support/base_test.gd"
## Messages between two copies of the game: what is written is read again, and nothing else is read at all.

const RULES: PackedByteArray = [1, 2, 3, 4, 5, 6, 7, 8]


func test_what_is_written_is_read() -> void:
	var hello: FriendMessage = FriendMessage.read(FriendMessage.hello(RULES, -(1 << 62), "Анна-1"))
	check_eq(
		[hello.type, hello.protocol, hello.fingerprint, hello.game_seed, hello.tank_name],
		[FriendMessage.Type.HELLO, FriendMessage.PROTOCOL, RULES, -(1 << 62), "Анна-1"], "greeting"
	)
	var plain: FriendMessage = FriendMessage.read(FriendMessage.commands_from(1, 2, 3, [4]))
	check_eq([plain.game_round, plain.tick, plain.reserve, plain.commands, plain.check_tick], [1, 2, 3, PackedByteArray([4]), -1], "commands")
	var bytes: PackedByteArray = [0, 12, 20]
	var checked: FriendMessage = FriendMessage.read(FriendMessage.commands_from(70000, 4000000000, 999, bytes, 60, 0xfedcba98))
	check_eq(
		[checked.game_round, checked.tick, checked.reserve, checked.commands, checked.check_tick, checked.check],
		[70000, 4000000000, 255, bytes, 60, 0xfedcba98], "commands with a check"
	)
	var end: FriendMessage = FriendMessage.read(FriendMessage.round_end(3, 1234, 0xffffffff))
	check_eq([end.type, end.game_round, end.tick, end.check], [FriendMessage.Type.ROUND_END, 3, 1234, 0xffffffff], "end of a round")
	var choice: FriendMessage = FriendMessage.read(FriendMessage.choice(4, 2))
	check_eq([choice.type, choice.game_round, choice.value], [FriendMessage.Type.CHOICE, 4, 2], "choice")
	check_eq(FriendMessage.read(FriendMessage.alive()).type, FriendMessage.Type.ALIVE, "sign of life")
	check_eq(FriendMessage.read(FriendMessage.end(3)).value, 3, "end")
	check_eq([FriendMessage.read(FriendMessage.probe(19)).value, FriendMessage.read(FriendMessage.start(18)).value], [19, 18], "measuring")


func test_every_command() -> void:
	var seen: Dictionary[int, bool] = {}
	for direction: int in range(-1, 4):
		for fire: bool in [false, true]:
			for pause: bool in [false, true]:
				var byte: int = FriendMessage.pack_command(TankCommand.new(direction, fire), pause)
				var command: TankCommand = FriendMessage.unpack_command(byte)
				check_eq([command.direction, command.fire, byte & FriendMessage.PAUSE_BIT != 0], [direction, fire, pause], "byte %d" % byte)
				check(FriendMessage.read(FriendMessage.commands_from(1, 0, 0, [byte])) != null, "byte %d is read" % byte)
				seen[byte] = true
	check_eq(seen.size(), 20, "all different")
	for byte: int in 256:
		check_eq(FriendMessage.read(FriendMessage.commands_from(1, 0, 0, [byte])) != null, seen.has(byte), "byte %d" % byte)


func test_wrong_sizes_and_values() -> void:
	var many: PackedByteArray = []
	many.resize(FriendMessage.MAX_COMMANDS + 1)
	var good: Array[PackedByteArray] = [
		FriendMessage.hello(RULES, 1, "Anna"), FriendMessage.commands_from(1, 2, 3, [1, 2, 3]),
		FriendMessage.commands_from(1, 2, 3, [1, 2, 3], 60, 5), FriendMessage.round_end(1, 2, 3), FriendMessage.choice(1, 1),
		FriendMessage.alive(), FriendMessage.end(1), FriendMessage.probe(1), FriendMessage.start(6),
	]
	for bytes: PackedByteArray in good:
		check(FriendMessage.read(bytes) != null, "type %d" % bytes[0])
	# A list of commands may be shorter or longer.
	for bytes: PackedByteArray in [good[0], good[3], good[4], good[5], good[6], good[7], good[8]]:
		check(FriendMessage.read(bytes.slice(0, -1)) == null, "one byte less, type %d" % bytes[0])
		check(FriendMessage.read(bytes + PackedByteArray([0])) == null, "one byte more, type %d" % bytes[0])
	for bytes: PackedByteArray in [
		PackedByteArray(), FriendMessage.commands_from(1, 2, 3, []), FriendMessage.commands_from(1, 2, 3, many),
		FriendMessage.commands_from(1, 2, 3, [], 60, 5), PackedByteArray([1, 66, 66, 1, 0]), PackedByteArray([0]), PackedByteArray([8]), PackedByteArray([10, 1]),
	]:
		check(FriendMessage.read(bytes) == null, "rejected: %s" % bytes)
	many.resize(100000)
	for type: int in 10:
		many[0] = type
		check(FriendMessage.read(many) == null, "very long, type %d" % type)


## The runner counts any engine error as a failure.
func test_random_bytes() -> void:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.seed = 4
	for count: int in 20000:
		var bytes: PackedByteArray = []
		for index: int in generator.randi_range(0, 75):
			bytes.append(generator.randi_range(0, 255))
		if bytes.size() > 5 and count % 2 == 0:
			bytes[0] = generator.randi_range(1, 9)
			if bytes[0] == FriendMessage.Type.HELLO:
				bytes[1] = 66
				bytes[2] = 67
				bytes.encode_u16(3, FriendMessage.PROTOCOL)
		var message: FriendMessage = FriendMessage.read(bytes)
		if message != null:
			for byte: int in message.commands:
				check(FriendMessage.unpack_command(byte).direction in range(-1, 4), "a direction out of range")
	check(true, "no error")


func test_names_from_outside() -> void:
	for codes: Array in [
		[60, 98, 62], [0], [10], [0xd800], [0x110000], [0xffffffff], [0x202e, 65], [0x200b], [0x1f600], [32, 65], [65, 32], [65, 32, 32, 66],
		[65, 0x301, 0x301, 0x301], [0x301],
	]:
		var bytes: PackedByteArray = FriendMessage.hello(RULES, 1, "")
		for code: int in codes:
			bytes.resize(bytes.size() + 4)
			bytes.encode_u32(bytes.size() - 4, code)
		check(FriendMessage.read(bytes) == null, "rejected: %s" % [codes])
	check(FriendMessage.read(FriendMessage.hello(RULES, 1, "A".repeat(12))) != null, "12 letters")
	check(FriendMessage.read(FriendMessage.hello(RULES, 1, "A".repeat(13))) == null, "13 letters")


func test_clean_names() -> void:
	for pair: Array in [
		["Anna", "Anna"], ["  Anna   B  ", "Anna B"], ["Борис-2", "Борис-2"], ["日本語", "日本語"], ["عمر", "عمر"], ["हिन्दी", "हिन्दी"],
		["[b]x[/b]", "bxb"], ["a\nb\tc", "abc"], ["😀 Tom", "Tom"], ["é", "é"], ["", ""], ["   ", ""], ["%s\"\\", "s"],
		["abcdefghijklmnop", "abcdefghijkl"], ["abcdefghijk lm", "abcdefghijk"],
	]:
		var cleaned: String = TankName.clean(pair[0])
		check_eq(cleaned, pair[1], "'%s'" % pair[0])
		check_eq(TankName.clean(cleaned), cleaned, "clean stays clean")
		check_eq(TankName.from_code_points(TankName.to_code_points(cleaned)), cleaned, "there and back")
	check_eq([TankName.or_default("", 0), TankName.or_default("", 1), TankName.or_default("X", 1)], ["Player 1", "Player 2", "X"], "defaults")


func test_fingerprint_covers_all_rules() -> void:
	var balance: Balance = (load("res://game/data/balance.tres") as Balance).duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	var stages: Array[Stage] = [(load("res://game/data/stages/stage_01.tres") as Stage).duplicate(true)]
	var before: PackedByteArray = RulesFingerprint.of(balance, stages)
	check_eq(before.size(), 8, "size")
	check_eq(RulesFingerprint.of(load("res://game/data/balance.tres") as Balance, stages), before, "the same values")
	var checked: int = 0
	for resource: Resource in [balance, balance.enemy_behavior, balance.partner_behavior, balance.enemies[3], stages[0]]:
		for property: Dictionary in resource.get_property_list():
			var usage: int = property["usage"]
			if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE):
				continue
			var name: String = property["name"]
			var value: Variant = resource.get(name)
			if value is Resource:
				continue
			var other: Variant = value
			if value is int:
				other = (value as int) + 1
			elif value is String:
				other = (value as String).reverse()
			else:
				other = value.duplicate()
				other.reverse()
			if other == value:
				continue
			resource.set(name, other)
			check(RulesFingerprint.of(balance, stages) != before, "%s does not count" % name)
			resource.set(name, value)
			checked += 1
	check(checked > 40, "%d values" % checked)
	check_eq(RulesFingerprint.of(balance, stages), before, "all back")
	stages.append(stages[0])
	check(RulesFingerprint.of(balance, stages) != before, "one more stage")
