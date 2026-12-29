extends "res://tests/support/base_test.gd"
## Two copies of the game in lockstep over an artificial connection.

const MemoryLink: GDScript = preload("res://tests/support/memory_link.gd")
const BattleCopy: GDScript = preload("res://tests/support/battle_copy.gd")
const CoreTest: GDScript = preload("res://tests/support/core_test.gd")
const FixedSource: GDScript = preload("res://tests/support/fixed_source.gd")
const TICK_MSEC: float = 1000.0 / 60.0
const NEW_GAME: FriendGame.Choice = FriendGame.Choice.NEW_GAME
const CONTINUE: FriendGame.Choice = FriendGame.Choice.CONTINUE

var line: MemoryLink.Line
var links: Array = []
var copies: Array[BattleCopy] = []
## Ticks of the engine so far.
var time: int = 0


## The whole campaign in two processes: tools/test_two_copies.sh.
func test_whole_battles_are_the_same_on_any_connection() -> void:
	for network: Array in [[0, 0], [30, 120]]:
		_open(_shipped_stages(2), _shipped_balance(), network[0], network[1])
		for battle: int in 2:
			_run_until(func() -> bool: return _are(BattleCopy.State.OUTCOME), 60000)
			_check_same("battle %d at %s" % [battle, network])
			check(_are(BattleCopy.State.OUTCOME), "battle %d ends at %s" % [battle, network])
			copies[battle % 2].game.choose(copies[0].after_outcome())
			_run(60)
		check_eq([copies[0].battles, copies[1].battles], [3, 3], "battles at %s" % [network])


## The delay fits the connection, both use the same one, and the measuring is over soon.
func test_delay_is_measured() -> void:
	# One way and jitter in ms, least and most ticks.
	for case: Array in [[0, 0, 6, 6], [30, 10, 6, 7], [50, 10, 6, 8], [100, 20, 9, 12], [150, 30, 12, 15], [200, 40, 15, 18], [600, 0, 18, 18]]:
		_connect_two(case[0], case[1])
		var ticks: int = 0
		while copies.any(func(copy: BattleCopy) -> bool: return copy.game.step != FriendGame.Step.PLAYING) and ticks < 600:
			_run(1)
			ticks += 1
		var delays: Array = copies.map(func(copy: BattleCopy) -> int: return copy.game.delay)
		check_eq(delays[0], delays[1], "the same on both sides at %s" % [case])
		check(delays[0] >= case[2] and delays[0] <= case[3], "%d ticks at %s" % [delays[0], case])
		check_eq(copies[0].game.is_slow(), delays[0] >= 12, "slow at %s" % [case])
		# The way of the greeting and of the last word come on top.
		check(ticks * TICK_MSEC <= 2000 + 2 * (case[0] + case[1]), "%d ms at %s" % [ticks * TICK_MSEC, case])
		var waits: int = 0
		_run(60)
		if case[0] < 300:
			for tick: int in 600:
				var before: int = copies[0].hashes.size()
				_run(1)
				waits += int(copies[0].hashes.size() == before)
			check(waits <= 12, "%d of 600 ticks were waits at %s" % [waits, case])
		_check_same("measured at %s" % [case])


func test_outliers_do_not_count() -> void:
	var times: Array[int] = []
	times.resize(FriendGame.PROBES)
	times.fill(40)
	check_eq(FriendGame.delay_for(times), 6, "a good connection")
	times[3] = 900
	times[9] = 1500
	check_eq(FriendGame.delay_for(times), 6, "with two hiccups")
	times.fill(10000)
	check_eq(FriendGame.delay_for(times), FriendGame.MAX_DELAY, "never more than the limit")
	check_eq(FriendGame.delay_for([200] as Array[int]), 9, "a single probe")
	# A break in the middle of the measuring, like a hiccup of the wireless network.
	_connect_two(20)
	_run(20)
	line.held_until_msec = line.now_msec + 150
	_run(200)
	check_eq([copies[0].game.delay, copies[0].state], [6, BattleCopy.State.BATTLE], "a break of 150 ms")


## Only the creator decides, and only within the limits.
func test_wrong_delay_and_probes() -> void:
	for message: PackedByteArray in [
		FriendMessage.start(0), FriendMessage.start(FriendGame.MIN_DELAY - 1), FriendMessage.start(FriendGame.MAX_DELAY + 1), FriendMessage.start(255),
		FriendMessage.probe(5), FriendMessage.probe(200),
	]:
		_connect_two()
		_step_only(0)
		_step_only(1)
		_step_only(0)
		var friend: BattleCopy = copies[1]
		_step_only(1)
		check_eq(friend.game.step, FriendGame.Step.MEASURING, "measuring")
		(links[1] as MemoryLink).put(message)
		_step_only(1)
		check_eq([friend.game.ending, friend.battles], [FriendGame.Ending.BROKEN, 0], "from the creator: %s" % message)
	for message: PackedByteArray in [FriendMessage.start(6), FriendMessage.probe(19), FriendMessage.probe(0)]:
		_connect_two()
		_run(12)
		check_eq(copies[0].game.step, FriendGame.Step.MEASURING, "still measuring")
		(links[0] as MemoryLink).put(message)
		_step_only(0)
		check_eq(copies[0].game.ending, FriendGame.Ending.BROKEN, "from the friend: %s" % message)


## Everything stops for a while and then arrives at once, again and again.
func test_bursts() -> void:
	_open(_shipped_stages(1), _shipped_balance())
	line.delay_msec = 20
	for burst: int in 20:
		line.held_until_msec = line.now_msec + 50 * burst
		_run(100)
	check(copies[0].hashes.size() > 900, "the battle goes on")
	_check_same("bursts")


## The commands of a player arrive exactly as given, 6 ticks later and for both alike.
func test_commands_arrive_exactly() -> void:
	for network: Array in [[0, 0], [90, 60]]:
		var scripts: Array[Fidget] = [Fidget.new(1), Fidget.new(2)]
		_connect_two()
		for index: int in 2:
			copies[index].balance.enemy_limit = 0
			copies[index].balance.enemy_limit_per_ally = 0
			copies[index].human = scripts[index]
		# The delay is chosen for a good connection, then it gets worse.
		_run_until(func() -> bool: return _are(BattleCopy.State.BATTLE), 300)
		line.delay_msec = network[0]
		line.jitter_msec = network[1]
		_run_until(func() -> bool: return copies[0].played.size() >= 600 and copies[1].played.size() >= 600, 6000)
		check_eq(copies[0].played.slice(0, 600), copies[1].played.slice(0, 600), "the same on both sides")
		var expected: Array[String] = []
		for tick: int in 600:
			var late: int = tick - FriendGame.MIN_DELAY
			expected.append("-1 -1" if late < 0 else "%s %s" % [scripts[0].given[late], scripts[1].given[late]])
		check_eq(copies[0].played.slice(0, 600), expected, "late by the delay, none lost and none twice")


func test_waiting_is_told_after_half_a_second() -> void:
	_open_peaceful()
	_run(60)
	line.held_until_msec = line.now_msec + 3000
	_run(20)
	var ticks: int = copies[0].hashes.size()
	check(not copies[0].game.is_waiting_long(), "not at once")
	_run(40)
	check(copies[0].game.is_waiting_long() and copies[1].game.is_waiting_long(), "after half a second")
	_run(60)
	check_eq(copies[0].hashes.size(), ticks, "the battle stands still")
	_run(80)
	check(not copies[0].game.is_waiting_long(), "no more")
	# It is not made up for: one tick of the battle per tick of the engine at most.
	ticks = copies[0].hashes.size()
	_run(60)
	check(copies[0].hashes.size() - ticks in range(50, 61), "%d ticks in a second after the wait" % (copies[0].hashes.size() - ticks))
	_check_same("after waiting")


## Without this one of the two would always be at the edge and wait for every late message.
func test_nobody_stays_ahead() -> void:
	_open_peaceful()
	line.delay_msec = 20
	# The second copy stands still for a moment, so it is behind.
	for tick: int in 4:
		_step_only(0)
	_run(600)
	var reserves: Array = copies.map(func(copy: BattleCopy) -> int: return copy.game.get("_reserve"))
	check(absi(reserves[0] - reserves[1]) <= 1, "reserves %s" % [reserves])


func test_pause_by_either_and_by_both() -> void:
	for who: Array in [[0], [1], [0, 1]]:
		_open_peaceful()
		line.delay_msec = 40
		_run(100)
		for index: int in who:
			copies[index].game.ask_pause()
		_run(60)
		check(_are(BattleCopy.State.PAUSE), "both pause, asked by %s" % [who])
		var ticks: int = copies[0].hashes.size()
		_check_same("the same tick, asked by %s" % [who])
		check_eq(copies[1].hashes.size(), ticks, "the same number of ticks")
		_run(600)
		check_eq([copies[0].hashes.size(), copies[0].game.step], [ticks, FriendGame.Step.PLAYING], "a pause can be long")
		# The other one goes on.
		copies[1 - who[0]].game.choose(CONTINUE)
		_run(60)
		check(_are(BattleCopy.State.BATTLE) and copies[0].hashes.size() > ticks, "both go on")
		_check_same("after the pause")
		check_eq(copies[0].battles, 1, "the same battle")


## A pause can come just before the end. Then the battle ends in the first ticks after it, on the faster side perhaps
## before the other one has noticed that it goes on.
func test_battle_ends_right_after_a_pause() -> void:
	# How long the one who has chosen to go on stands still: not at all, or for some ticks.
	for still: int in [0, 1, 10]:
		for left: int in range(1, FriendGame.MIN_DELAY + 3):
			for slow: int in 2:
				var title: String = "%d ticks after the pause, copy %d stands still for %d" % [left, slow, still]
				_open_peaceful()
				line.delay_msec = 0 if still > 0 else 40
				_run(50)
				_bring_to(BattleCopy.State.PAUSE)
				var end: int = copies[0].hashes.size() + left
				copies[slow].game.choose(CONTINUE)
				for tick: int in still + 60:
					for copy: BattleCopy in copies:
						if copy.hashes.size() == end - 1:
							copy.simulation.field.base_alive = false
					if tick < still:
						_step_only(1 - slow)
						# The next choice may be there as well.
						copies[1 - slow].game.choose(FriendGame.Choice.STAGE_AGAIN)
					else:
						_run(1)
				_check_same(title)
				check(copies[0].hashes.size() >= end and copies[1].hashes.size() >= end, "played to the end: " + title)
				copies[slow].game.choose(FriendGame.Choice.STAGE_AGAIN)
				_run(60)
				check(_are(BattleCopy.State.BATTLE), "the next battle: " + title)
				check_eq([copies[0].battles, copies[1].battles], [2, 2], "battles: " + title)
				_check_same("in the next battle, " + title)


## Three times in a row, and then a new game. Both copies agree on the tanks and go on together.
func test_all_out_in_both_copies() -> void:
	_open_peaceful()
	line.delay_msec = 40
	for left: int in [2, 1, 0]:
		_run(50)
		var end: int = maxi(copies[0].hashes.size(), copies[1].hashes.size()) + 3
		var is_done: Array[bool] = [false, false]
		while is_done.has(false):
			for index: int in 2:
				if not is_done[index] and copies[index].hashes.size() == end:
					for player: Player in copies[index].simulation.players:
						player.score = 25000
						player.lives = 1
						copies[index].simulation.call("_destroy", player.tank)
					is_done[index] = true
			_run(1)
		_run(30)
		check(_are(BattleCopy.State.OUTCOME), "the end with %d left" % left)
		for copy: BattleCopy in copies:
			check_eq(copy.after_outcome(), FriendGame.Choice.STAGE_AGAIN if left > 0 else NEW_GAME, "what follows with %d left" % left)
		copies[left % 2].game.choose(copies[0].after_outcome())
		_run(60)
		check(_are(BattleCopy.State.BATTLE), "the next battle with %d left" % left)
		for copy: BattleCopy in copies:
			check_eq(copy.simulation.base_lives, left if left > 0 else 3, "lives of the base")
			for player: Player in copy.simulation.players:
				check_eq([player.lives, player.score, player.tank.stars], [3, 0, 0], "a fresh tank")
		_check_same("with %d left" % left)


func test_pause_in_two_neighboring_ticks() -> void:
	for distance: int in 12:
		_open_peaceful()
		line.delay_msec = 40
		_run(100)
		copies[0].game.ask_pause()
		_run(distance)
		copies[1].game.ask_pause()
		_run(60)
		check(_are(BattleCopy.State.PAUSE), "one pause at distance %d" % distance)
		copies[0].game.choose(CONTINUE)
		_run(100)
		check(_are(BattleCopy.State.BATTLE), "it does not pause again, distance %d" % distance)
		_check_same("distance %d" % distance)


func test_two_choices_at_once() -> void:
	for pair: Array in [[CONTINUE, NEW_GAME], [NEW_GAME, CONTINUE], [NEW_GAME, NEW_GAME], [CONTINUE, CONTINUE]]:
		for distance: int in 8:
			_open_peaceful()
			line.delay_msec = 40
			_run(50)
			copies[0].game.ask_pause()
			_run(60)
			copies[0].game.choose(pair[0])
			_run(distance)
			copies[1].game.choose(pair[1])
			_run(80)
			var title: String = "%s, %d ticks apart" % [pair, distance]
			check(_are(BattleCopy.State.BATTLE), "both play: " + title)
			check_eq(copies[0].battles, copies[1].battles, "the same choice: " + title)
			if distance == 0:
				check_eq(copies[0].battles, 2 if pair.has(NEW_GAME) else 1, "a new game counts more: " + title)
			_check_same(title)


## As long as the ceremony runs on one side. The other one waits, however long it takes, and leaving counts at once.
func test_choice_that_comes_too_early() -> void:
	for leaves: bool in [false, true]:
		for early: int in 2:
			_open_peaceful()
			line.delay_msec = 40
			_run(50)
			_bring_to(BattleCopy.State.OUTCOME)
			var late: BattleCopy = copies[1 - early]
			late.game.holds_choice = true
			copies[early].game.choose(copies[early].after_outcome())
			_run(FriendGame.SILENCE_MSEC * 60 / 1000 * 2)
			check(_are(BattleCopy.State.OUTCOME), "nothing begins")
			check_eq(_endings(), [FriendGame.Ending.NONE, FriendGame.Ending.NONE], "nobody is lost")
			check_eq([copies[early].game.is_waiting_long(), late.game.is_waiting_long()], [true, false], "only one waits")
			if leaves:
				copies[early].game.leave()
				_run(10)
				check_eq(_endings()[1 - early], FriendGame.Ending.LEFT, "told at once")
				continue
			late.game.holds_choice = false
			_run(60)
			check(_are(BattleCopy.State.BATTLE), "then both begin")
			_run(100)
			_check_same("copy %d was early" % early)


func test_leaving_in_every_state() -> void:
	for state: BattleCopy.State in [BattleCopy.State.BATTLE, BattleCopy.State.PAUSE, BattleCopy.State.OUTCOME]:
		for who: int in 2:
			_open_peaceful()
			line.delay_msec = 40
			_run(50)
			_bring_to(state)
			copies[who].game.leave()
			_run(20)
			check_eq(_endings()[1 - who], FriendGame.Ending.LEFT, "told in state %d" % state)
			check_eq(copies[1 - who].game.names[who], ["Anna", "Björn"][who], "who it was")
	# One leaves while the other one goes on.
	_open_peaceful()
	_run(50)
	_bring_to(BattleCopy.State.PAUSE)
	copies[0].game.leave()
	copies[1].game.choose(CONTINUE)
	_run(20)
	check_eq(_endings(), [FriendGame.Ending.LEFT, FriendGame.Ending.LEFT], "the game is over for both")


func test_lost_connection_in_every_state() -> void:
	for state: BattleCopy.State in [BattleCopy.State.BATTLE, BattleCopy.State.PAUSE, BattleCopy.State.OUTCOME]:
		_open_peaceful()
		_run(50)
		_bring_to(state)
		var ticks: int = copies[0].hashes.size()
		line.held_until_msec = 1 << 40
		_run(FriendGame.SILENCE_MSEC * 60 / 1000 - 30)
		check_eq(_endings(), [FriendGame.Ending.NONE, FriendGame.Ending.NONE], "patience in state %d" % state)
		check(copies[0].hashes.size() <= ticks + 2 * FriendGame.MIN_DELAY, "the battle stops")
		_run(60)
		check_eq(_endings(), [FriendGame.Ending.LOST, FriendGame.Ending.LOST], "lost in state %d" % state)
	# The relay knows it at once.
	_open_peaceful()
	_run(50)
	(links[0] as MemoryLink).close()
	_run(5)
	check_eq(_endings()[1], FriendGame.Ending.LOST, "the relay says so")
	# A computer that slept for a minute itself.
	_open_peaceful()
	_run(50)
	time += 3600
	_run(60)
	check_eq(_endings(), [FriendGame.Ending.NONE, FriendGame.Ending.NONE], "the own break does not count")
	_check_same("after the break")


## Only one of the two stood still, and what the friend has said meanwhile is not there yet.
func test_own_break_is_not_the_silence_of_the_friend() -> void:
	_open_peaceful()
	_run(50)
	line.held_until_msec = line.now_msec + 300
	for tick: int in 120:
		time += 1
		line.now_msec = roundi(time * TICK_MSEC)
		copies[0].step(line.now_msec + FriendGame.SILENCE_MSEC * 2)
		copies[1].step(line.now_msec)
	check_eq(_endings(), [FriendGame.Ending.NONE, FriendGame.Ending.NONE], "nobody is lost")
	_check_same("after the break of one")


func test_silence_before_the_greeting() -> void:
	_connect_two()
	line.held_until_msec = 1 << 40
	_run(600)
	check_eq(_endings(), [FriendGame.Ending.LOST, FriendGame.Ending.LOST], "no greeting")


## Any difference stops both, wherever it is.
func test_different_battles_are_found() -> void:
	var changes: Dictionary[String, Callable] = {
		"score": func(battle: Simulation) -> void: battle.players[0].score += 1,
		"place": func(battle: Simulation) -> void: battle.players[1].tank.position.x += 1,
		"chance": func(battle: Simulation) -> void: (battle.get("_generator") as RandomNumberGenerator).randi(),
		"brick": func(battle: Simulation) -> void: battle.field.cells[0] = Field.Terrain.BRICK,
	}
	for title: String in changes:
		_open_peaceful()
		line.delay_msec = 40
		_run(70)
		changes[title].call(copies[1].simulation)
		_run(100)
		check_eq(_endings(), [FriendGame.Ending.DIFFERENT, FriendGame.Ending.DIFFERENT], title)
	# Shortly before a pause: found at once and not after it.
	_open_peaceful()
	_run(62)
	copies[1].simulation.players[0].score += 1
	copies[0].game.ask_pause()
	_run(30)
	check_eq(_endings(), [FriendGame.Ending.DIFFERENT, FriendGame.Ending.DIFFERENT], "at the pause")
	# One battle is over, the other one goes on.
	_open_peaceful()
	_run(62)
	copies[1].simulation.field.base_alive = false
	_run(30)
	check_eq(_endings(), [FriendGame.Ending.DIFFERENT, FriendGame.Ending.DIFFERENT], "at the outcome of one")


func test_other_version_and_other_rules() -> void:
	var other_balance: Balance = _shipped_balance()
	other_balance.enemies = other_balance.enemies.duplicate()
	other_balance.enemies[1] = other_balance.enemies[1].duplicate()
	other_balance.enemies[1].speed += 1
	var other_stage: Stage = _shipped_stages(1)[0].duplicate()
	other_stage.rows[3] = other_stage.rows[4]
	for other: Array in [[other_balance, _shipped_stages(1)[0]], [_shipped_balance(), other_stage]]:
		_connect_ends()
		copies = [
			BattleCopy.new(links[0], 0, _shipped_stages(1), _shipped_balance()),
			BattleCopy.new(links[1], 1, [other[1]] as Array[Stage], other[0]),
		]
		_run(20)
		check_eq(_endings(), [FriendGame.Ending.OTHER_VERSION, FriendGame.Ending.OTHER_VERSION], "both see it")
		check_eq(copies[0].battles, 0, "no game")
	# Another protocol, whatever its greeting looks like.
	for size: int in [5, 7, 200]:
		_connect_two()
		var greeting: PackedByteArray = FriendMessage.hello(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8]), 0, Difficulty.Level.MEDIUM, 20, "")
		greeting.encode_u16(3, FriendMessage.PROTOCOL + 1)
		greeting.resize(size)
		(links[0] as MemoryLink).put(greeting)
		copies[0].step(0)
		check_eq(_endings()[0], FriendGame.Ending.OTHER_VERSION, "protocol, %d bytes" % size)


func test_names() -> void:
	_open_peaceful()
	_run(5)
	for copy: BattleCopy in copies:
		check_eq(copy.game.names, ["Anna", "Björn"] as Array[String], "both names on both sides")
	_connect_ends()
	var games: Array[FriendGame] = []
	for index: int in 2:
		games.append(FriendGame.new(links[index], index, PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8]), 5, Difficulty.Level.MEDIUM, 20, " <b> " if index == 0 else ""))
	for tick: int in 5:
		for game: FriendGame in games:
			game.poll(tick)
	check_eq(games[0].names, ["b", "Player 2"] as Array[String], "cleaned, and a default")
	check_eq(games[1].names, games[0].names, "on both sides")


func test_seeds_come_from_the_creator() -> void:
	_connect_ends()
	var rules: PackedByteArray = PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8])
	var games: Array[FriendGame] = [
		FriendGame.new(links[0], 0, rules, -5, Difficulty.Level.HARD, 20), FriendGame.new(links[1], 1, rules, 999, Difficulty.Level.EASY, 20),
	]
	for tick: int in 5:
		for game: FriendGame in games:
			game.poll(tick)
	var generator: RandomNumberGenerator = CoreTest.make_generator(-5)
	for battle: int in 5:
		var expected: int = generator.randi()
		check_eq([games[0].next_battle_seed(), games[1].next_battle_seed()], [expected, expected], "battle %d" % battle)


func test_level_comes_from_the_creator() -> void:
	var rules: PackedByteArray = PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8])
	for creator: Difficulty.Level in Difficulty.TITLES:
		for friend: Difficulty.Level in Difficulty.TITLES:
			_connect_ends()
			var games: Array[FriendGame] = [FriendGame.new(links[0], 0, rules, 5, creator, 20), FriendGame.new(links[1], 1, rules, 0, friend, 20)]
			for tick: int in 200:
				for game: FriendGame in games:
					game.poll(tick * 16)
					if game.step == FriendGame.Step.PLAYING:
						check_eq(game.level, creator, "known at the start: %d of %d and %d" % [game.player_index, creator, friend])
			check(games.all(func(game: FriendGame) -> bool: return game.step == FriendGame.Step.PLAYING), "both begin")


func test_game_length_comes_from_the_creator() -> void:
	var rules: PackedByteArray = PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8])
	for creator: int in [10, 20, 30]:
		for friend: int in [10, 20, 30]:
			_connect_ends()
			var games: Array[FriendGame] = [
				FriendGame.new(links[0], 0, rules, 5, Difficulty.Level.MEDIUM, creator), FriendGame.new(links[1], 1, rules, 0, Difficulty.Level.MEDIUM, friend),
			]
			for tick: int in 200:
				for game: FriendGame in games:
					game.poll(tick * 16)
					if game.step == FriendGame.Step.PLAYING:
						check_eq(game.game_length, creator, "known at the start: %d of %d and %d" % [game.player_index, creator, friend])
			check(games.all(func(game: FriendGame) -> bool: return game.step == FriendGame.Step.PLAYING), "both begin")


## The level or the length of the game, from either side, and nobody begins a battle.
func test_greeting_out_of_range() -> void:
	for wrong: Array in [[FriendMessage.HELLO_LEVEL, Difficulty.Level.size()], [FriendMessage.HELLO_LENGTH, 0], [FriendMessage.HELLO_LENGTH, 15], [FriendMessage.HELLO_LENGTH, 40]]:
		for index: int in 2:
			_connect_two()
			var greeting: PackedByteArray = FriendMessage.hello(copies[0].game.get("_fingerprint"), 1, Difficulty.Level.MEDIUM, 20, "")
			greeting[wrong[0]] = wrong[1]
			(links[index] as MemoryLink).put(greeting)
			_run(5)
			# Otherwise the real greeting comes as a second one and ends the game as well.
			check(not copies[index].game.has_met, "refused by copy %d: %s" % [index, wrong])
			check_eq(_endings(), [FriendGame.Ending.BROKEN, FriendGame.Ending.BROKEN], "to copy %d: %s" % [index, wrong])
			check_eq([copies[0].battles, copies[1].battles], [0, 0], "no battle: %s" % [wrong])


## Whatever comes from the other side: no error, no crash, and the game is stopped.
func test_garbage() -> void:
	var generator: RandomNumberGenerator = CoreTest.make_generator(9)
	var wrong: Dictionary[String, Callable] = {
		"nothing": func(_game: FriendGame) -> PackedByteArray: return [],
		"unknown type": func(_game: FriendGame) -> PackedByteArray: return [99, 1, 2],
		"a second greeting": func(game: FriendGame) -> PackedByteArray: return FriendMessage.hello(game.get("_fingerprint"), 1, Difficulty.Level.MEDIUM, 20, ""),
		"a tick left out": func(game: FriendGame) -> PackedByteArray: return _commands(game, 1),
		"a tick twice": func(game: FriendGame) -> PackedByteArray: return _commands(game, -1),
		"too far ahead": func(game: FriendGame) -> PackedByteArray: return _commands(game, 0, 16),
		"another round": func(game: FriendGame) -> PackedByteArray: return _commands(game, 0, 1, 1),
		"an old round": func(game: FriendGame) -> PackedByteArray: return _commands(game, 0, 1, -1),
		"a choice in a battle": func(game: FriendGame) -> PackedByteArray: return FriendMessage.choice(game.get("_round"), NEW_GAME),
		"the end of another round": func(game: FriendGame) -> PackedByteArray: return FriendMessage.round_end((game.get("_round") as int) + 4, 5, 5),
	}
	for title: String in wrong:
		_open_peaceful()
		_run(70)
		(links[0] as MemoryLink).put(wrong[title].call(copies[0].game))
		_run(5)
		check_eq(_endings(), [FriendGame.Ending.BROKEN, FriendGame.Ending.BROKEN], title)
	for value: int in [0, FriendGame.Choice.NEXT_STAGE, 200]:
		_open_peaceful()
		_run(50)
		_bring_to(BattleCopy.State.PAUSE)
		(links[0] as MemoryLink).put(FriendMessage.choice(copies[0].game.get("_round"), value))
		_run(5)
		check_eq(_endings()[0], FriendGame.Ending.BROKEN, "choice %d" % value)
	# The end of a battle that the friend cannot have begun, because it has not chosen anything.
	for rounds: int in [-3, 0, 1, 2]:
		_open_peaceful()
		_run(50)
		_bring_to(BattleCopy.State.PAUSE)
		(links[0] as MemoryLink).put(FriendMessage.round_end((copies[0].game.get("_round") as int) + rounds, 1, 5))
		_run(5)
		check_eq(_endings()[0], FriendGame.Ending.BROKEN, "an end in a pause, %d rounds on" % rounds)
	# With a choice it may have. Whether the end is right shows when the battle is played.
	_open_peaceful()
	_run(50)
	_bring_to(BattleCopy.State.PAUSE)
	var pause_round: int = copies[0].game.get("_round")
	(links[0] as MemoryLink).put(FriendMessage.choice(pause_round, CONTINUE))
	(links[0] as MemoryLink).put(FriendMessage.round_end(pause_round + 1, 1, 5))
	_step_only(0)
	check_eq(_endings()[0], FriendGame.Ending.NONE, "it may be true")
	for tick: int in 5:
		_step_only(0)
	check_eq(_endings()[0], FriendGame.Ending.DIFFERENT, "a wrong end after a choice")
	for round: int in 300:
		_open_peaceful()
		_run(generator.randi_range(0, 8))
		var bytes: PackedByteArray = []
		for index: int in generator.randi_range(1, 40):
			bytes.append(generator.randi_range(0, 255))
		bytes[0] = generator.randi_range(1, 7)
		(links[0] as MemoryLink).put(bytes)
		_run(5)


## More than a friend can have to say while we are busy.
func test_flood() -> void:
	_open_peaceful()
	_run(50)
	_bring_to(BattleCopy.State.PAUSE)
	var next_round: int = (copies[0].game.get("_round") as int) + 1
	for index: int in FriendGame.MAX_INBOX + 1:
		(links[0] as MemoryLink).put(FriendMessage.commands_from(next_round, 6 + index, 0, [0]))
	_run(3)
	check_eq(_endings()[0], FriendGame.Ending.BROKEN, "the game is stopped")
	# In their proper order, but farther than our own commands reach.
	_open_peaceful()
	_run(50)
	for index: int in 2 * (FriendGame.MIN_DELAY + 1) + 1:
		(links[0] as MemoryLink).put(_commands(copies[0].game, index))
	_step_only(0)
	check_eq(_endings()[0], FriendGame.Ending.BROKEN, "commands from the future")


## The free plan of a relay counts messages.
func test_few_and_small_messages() -> void:
	_open_peaceful()
	_run(60)
	var before: int = (links[0] as MemoryLink).sent.size()
	_run(600)
	var sent: Array[PackedByteArray] = (links[0] as MemoryLink).sent.slice(before)
	check(sent.size() <= 200, "%d messages in 10 s of battle" % sent.size())
	check(sent.all(func(bytes: PackedByteArray) -> bool: return bytes.size() <= 21), "small ones")
	_bring_to(BattleCopy.State.PAUSE)
	before = (links[0] as MemoryLink).sent.size()
	_run(600)
	check((links[0] as MemoryLink).sent.size() - before <= 5, "hardly any in a pause")


## The relay on the internet allows 30 messages a second and 120 at once. The game stays far below, whatever happens.
func test_never_near_the_limit_of_the_relay() -> void:
	for network: Array in [[0, 0], [50, 30], [200, 40]]:
		_connect_two(network[0], network[1])
		for copy: BattleCopy in copies:
			copy.balance.enemy_limit = 0
			copy.balance.enemy_limit_per_ally = 0
			copy.human = FixedSource.new()
		var counts: Array[PackedInt32Array] = [[], []]
		for tick: int in 6000:
			# Long and short breaks of the connection, pauses, and both choose at once.
			if tick % 700 == 600:
				line.held_until_msec = line.now_msec + tick / 2
			if tick % 40 == 0:
				copies[tick / 40 % 2].game.ask_pause()
			for copy: BattleCopy in copies:
				if copy.state == BattleCopy.State.PAUSE:
					copy.game.choose(CONTINUE)
			_run(1)
			for index: int in 2:
				counts[index].append((links[index] as MemoryLink).sent.size())
		_check_same("at %s" % [network])
		for index: int in 2:
			var most: int = 0
			for tick: int in range(60, 6000):
				most = maxi(most, counts[index][tick] - counts[index][tick - 60])
			check(most <= 30, "%d messages in a second at %s" % [most, network])


## Another direction every few ticks, and single shots.
class Fidget:
	extends CommandSource
	var given: Array[String] = []
	var _generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var _direction: int = -1


	func _init(script_seed: int) -> void:
		_generator.seed = script_seed


	func next_command() -> TankCommand:
		if _generator.randi_range(0, 5) == 0:
			_direction = _generator.randi_range(-1, 3)
		var fire: bool = _generator.randi_range(0, 9) == 0
		given.append("%d%s" % [_direction, "!" if fire else ""])
		return TankCommand.new(_direction, fire)


func _connect_ends(delay_msec: int = 0, jitter_msec: int = 0) -> void:
	time = 0
	line = MemoryLink.Line.new()
	line.delay_msec = delay_msec
	line.jitter_msec = jitter_msec
	line.generator.seed = 3
	links = MemoryLink.make_pair(line)


## Both are in the first tick of the battle. The delay was chosen for this connection, whatever a test does to it later.
func _open(stages: Array[Stage], balance: Balance, delay_msec: int = 0, jitter_msec: int = 0) -> void:
	_connect_ends(delay_msec, jitter_msec)
	copies = [BattleCopy.new(links[0], 0, stages, balance), BattleCopy.new(links[1], 1, stages, balance)]
	_run_until(func() -> bool: return copies.any(func(copy: BattleCopy) -> bool: return copy.state == BattleCopy.State.BATTLE), 300)


func _connect_two(delay_msec: int = 0, jitter_msec: int = 0) -> void:
	_connect_ends(delay_msec, jitter_msec)
	copies = [
		BattleCopy.new(links[0], 0, _shipped_stages(1), _shipped_balance()), BattleCopy.new(links[1], 1, _shipped_stages(1), _shipped_balance()),
	]


## Without enemies, both stand still.
func _open_peaceful() -> void:
	var balance: Balance = _shipped_balance()
	balance.enemy_limit = 0
	balance.enemy_limit_per_ally = 0
	balance.victory_delay = 0
	_open([load("res://tests/data/stage_plain.tres") as Stage], balance)
	for copy: BattleCopy in copies:
		copy.human = FixedSource.new()


func _run(ticks: int) -> void:
	for tick: int in ticks:
		time += 1
		line.now_msec = roundi(time * TICK_MSEC)
		for copy: BattleCopy in copies:
			copy.step(line.now_msec)


func _step_only(index: int) -> void:
	time += 1
	line.now_msec = roundi(time * TICK_MSEC)
	copies[index].step(line.now_msec)


func _run_until(is_done: Callable, most: int) -> void:
	for tick: int in most:
		if is_done.call():
			return
		_run(1)


func _bring_to(state: BattleCopy.State) -> void:
	if state == BattleCopy.State.PAUSE:
		copies[0].game.ask_pause()
	elif state == BattleCopy.State.OUTCOME:
		# In the same tick of the battle on both sides.
		var end: int = maxi(copies[0].hashes.size(), copies[1].hashes.size()) + 3
		while copies.any(func(copy: BattleCopy) -> bool: return copy.simulation.field.base_alive):
			for copy: BattleCopy in copies:
				if copy.hashes.size() == end:
					copy.simulation.field.base_alive = false
			_run(1)
	_run(30)
	check(_are(state), "brought to state %d" % state)


func _are(state: BattleCopy.State) -> bool:
	return copies.all(func(copy: BattleCopy) -> bool: return copy.state == state)


func _endings() -> Array:
	return copies.map(func(copy: BattleCopy) -> int: return copy.game.ending)


## Tick by tick, as far as both have come.
func _check_same(title: String) -> void:
	var count: int = mini(copies[0].hashes.size(), copies[1].hashes.size())
	check(count > 0, "ticks were played: " + title)
	check(copies[0].hashes.slice(0, count) == copies[1].hashes.slice(0, count), "the same battle: " + title)
	check_eq(_endings(), [FriendGame.Ending.NONE, FriendGame.Ending.NONE], "nobody has stopped: " + title)


## `offset`: added to the first tick that is due.
func _commands(game: FriendGame, offset: int, count: int = 1, round_offset: int = 0) -> PackedByteArray:
	var commands: PackedByteArray = []
	commands.resize(count)
	var due: int = (game.get("_tick") as int) + (game.get("_their_commands") as PackedByteArray).size()
	return FriendMessage.commands_from((game.get("_round") as int) + round_offset, due + offset, 0, commands)


func _shipped_balance() -> Balance:
	return (load("res://game/data/balance.tres") as Balance).duplicate()


func _shipped_stages(count: int) -> Array[Stage]:
	var campaign: Campaign = load("res://game/data/campaign.tres")
	var stages: Array[Stage] = []
	for path: String in campaign.stage_paths.slice(0, count):
		stages.append(load(path) as Stage)
	return stages
