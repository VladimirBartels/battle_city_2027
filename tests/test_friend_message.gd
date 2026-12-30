extends "res://tests/support/base_test.gd"
## Messages between two copies of the game: what is written is read again, and nothing else is read at all.

const RULES: PackedByteArray = [1, 2, 3, 4, 5, 6, 7, 8]


func test_what_is_written_is_read() -> void:
	var hello: FriendMessage = FriendMessage.read(FriendMessage.hello(RULES, -(1 << 62), Difficulty.Level.HARD, 30, "Анна-1"))
	check_eq(
		[hello.type, hello.protocol, hello.fingerprint, hello.game_seed, hello.level, hello.game_length, hello.tank_name],
		[FriendMessage.Type.HELLO, FriendMessage.PROTOCOL, RULES, -(1 << 62), Difficulty.Level.HARD, 30, "Анна-1"], "greeting"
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
		FriendMessage.hello(RULES, 1, Difficulty.Level.MEDIUM, 20, "Anna"), FriendMessage.commands_from(1, 2, 3, [1, 2, 3]),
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


func test_level_in_the_greeting() -> void:
	for level: Difficulty.Level in Difficulty.TITLES:
		check_eq(FriendMessage.read(FriendMessage.hello(RULES, 1, level, 20, "Anna")).level, level, Difficulty.TITLES[level])
	var bytes: PackedByteArray = FriendMessage.hello(RULES, 1, Difficulty.Level.MEDIUM, 20, "Anna")
	for value: int in range(Difficulty.Level.size(), 256):
		bytes[FriendMessage.HELLO_LEVEL] = value
		check(FriendMessage.read(bytes) == null, "level %d is garbage" % value)
	# All versions must be able to read this much.
	check_eq(bytes.slice(0, 5), PackedByteArray([1, 66, 67, FriendMessage.PROTOCOL, 0]), "start of the greeting")
	check(FriendMessage.hello(RULES, 1, Difficulty.Level.HARD, 20, "A".repeat(12)).size() <= 256, "the relay takes the longest one")


func test_game_length_in_the_greeting() -> void:
	var bytes: PackedByteArray = FriendMessage.hello(RULES, 1, Difficulty.Level.HARD, 20, "Anna")
	for value: int in 256:
		bytes[FriendMessage.HELLO_LENGTH] = value
		var message: FriendMessage = FriendMessage.read(bytes)
		if value in [10, 20, 30]:
			check(message != null and message.game_length == value, "%d stages" % value)
			check_eq(FriendMessage.hello(RULES, 1, Difficulty.Level.HARD, value, "Anna"), bytes, "written with %d stages" % value)
		else:
			check(message == null, "%d stages are garbage" % value)
	# The greeting of the version before this byte: its first letter may even look like a length.
	var old: PackedByteArray = FriendMessage.hello(RULES, 1, Difficulty.Level.HARD, 20, "Anna")
	old.remove_at(FriendMessage.HELLO_LENGTH)
	old.encode_u16(3, 5)
	var greeting: FriendMessage = FriendMessage.read(old)
	check(greeting != null and greeting.protocol == 5, "it is read as another version, not as garbage")


## What is not allowed is left out. An older copy of the game allows more, and it must still be able to play with us.
func test_names_from_outside() -> void:
	for case: Array in [
		[[60, 98, 62], "b"], [[0], ""], [[10], ""], [[65, 0xd800], ""], [[0x110000], ""], [[0xffffffff], ""], [[0x202e, 65], "A"],
		[[0x200b], ""], [[0x1f600], ""], [[32, 65], "A"], [[65, 32, 32, 66], "A B"], [[65, 0x301, 0x301, 0x301], "A\u0301\u0301"],
		[[0x301], ""], [[0x3164, 0x3164], ""], [[65, 0x115f], "A"],
	]:
		var bytes: PackedByteArray = FriendMessage.hello(RULES, 1, Difficulty.Level.MEDIUM, 20, "")
		for code: int in case[0]:
			bytes.resize(bytes.size() + 4)
			bytes.encode_u32(bytes.size() - 4, code)
		var message: FriendMessage = FriendMessage.read(bytes)
		check(message != null and message.tank_name == case[1], "%s is read as '%s'" % [case[0], message.tank_name if message != null else "nothing"])
	check(FriendMessage.read(FriendMessage.hello(RULES, 1, Difficulty.Level.MEDIUM, 20, "A".repeat(12))) != null, "12 letters")
	check(FriendMessage.read(FriendMessage.hello(RULES, 1, Difficulty.Level.MEDIUM, 20, "A".repeat(13))) == null, "13 letters")


## The first copies given to friends end the game when a name is not clean by their rule: no name of ours may break it.
func test_names_are_good_for_the_first_version() -> void:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.seed = 8
	var symbols: PackedInt32Array = [32, 32, 45, 65, 0x416, 0x301, 0x301, 0x3164, 0x115f, 0x1160, 0xffa0, 0x34f, 0xfe0f, 0x12219, 0x939, 0x93f, 60, 0x1f600]
	for count: int in 20000:
		var text: String = ""
		for index: int in generator.randi_range(0, 20):
			text += char(symbols[generator.randi_range(0, symbols.size() - 1)])
		var cleaned: String = TankName.clean(text)
		if TankName.clean(cleaned) != cleaned or _first_clean(cleaned) != cleaned or cleaned.length() > 12:
			check(false, "not clean: %s" % [TankName.to_code_points(cleaned)])
			return


# As it was in version 0.1.0.
static func _first_clean(text: String) -> String:
	return _first_filter(" ".join(_first_filter(text).split(" ", false)))


static func _first_filter(text: String) -> String:
	var allowed: RegEx = RegEx.create_from_string("[\\p{L}\\p{M}\\p{Nd} \\-]")
	var mark: RegEx = RegEx.create_from_string("\\p{M}")
	var result: String = ""
	var marks: int = 2
	for symbol: String in text:
		if result.length() == 12:
			break
		if allowed.search(symbol) == null:
			continue
		marks = marks + 1 if mark.search(symbol) != null else 0
		if marks <= 2:
			result += symbol
	return result


func test_clean_names() -> void:
	for pair: Array in [
		["Anna", "Anna"], ["  Anna   B  ", "Anna B"], ["Борис-2", "Борис-2"], ["日本語", "日本語"], ["عمر", "عمر"], ["हिन्दी", "हिन्दी"],
		["[b]x[/b]", "bxb"], ["a\nb\tc", "abc"], ["😀 Tom", "Tom"], ["é", "é"], ["", ""], ["   ", ""], ["%s\"\\", "s"],
		["\u3164\u115f\u1160\uffa0", ""], ["A\u034f\ufe0fB", "AB"], [" \u0301 \u0301 \u0301", ""], ["\u0301 A", "A"], ["abcdefghijklmnop", "abcdefghijkl"], ["abcdefghijk lm", "abcdefghijk"],
	]:
		var cleaned: String = TankName.clean(pair[0])
		check_eq(cleaned, pair[1], "'%s'" % pair[0])
		check_eq(TankName.clean(cleaned), cleaned, "clean stays clean")
		check_eq(TankName.from_code_points(TankName.to_code_points(cleaned)), cleaned, "there and back")
	check_eq([TankName.or_default("", 0), TankName.or_default("", 1), TankName.or_default("X", 1)], ["Player 1", "Player 2", "X"], "defaults")


func test_fingerprint_covers_all_rules() -> void:
	var balance: Balance = (load("res://game/data/balance.tres") as Balance).duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	var stages: Array[Stage] = [(load("res://game/data/stages/stage_01.tres") as Stage).duplicate(true)]
	var levels: Array[Difficulty] = []
	for title: String in Difficulty.TITLES.values():
		levels.append((load("res://game/data/difficulty_%s.tres" % title.to_lower()) as Difficulty).duplicate(true))
	var before: PackedByteArray = RulesFingerprint.of(balance, levels, stages)
	check_eq(before.size(), 8, "size")
	check_eq(RulesFingerprint.of(load("res://game/data/balance.tres") as Balance, levels, stages), before, "the same values")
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
			check(RulesFingerprint.of(balance, levels, stages) != before, "%s does not count" % name)
			resource.set(name, value)
			checked += 1
	check(checked > 40, "%d values" % checked)
	for level: Difficulty in levels:
		for path: String in level.changes.keys():
			level.changes[path] += 1
			check(RulesFingerprint.of(balance, levels, stages) != before, "%s of a level does not count" % path)
			level.changes[path] -= 1
		check(not level.changes.has("base_lives"), "a value that no level changes")
		level.changes["base_lives"] = 1
		check(RulesFingerprint.of(balance, levels, stages) != before, "one more value of a level")
		level.changes.erase("base_lives")
	check_eq(RulesFingerprint.of(balance, levels, stages), before, "all back")
	check(RulesFingerprint.of(balance, levels.slice(0, -1), stages) != before, "one level less")
	stages.append(stages[0])
	check(RulesFingerprint.of(balance, levels, stages) != before, "one more stage")
