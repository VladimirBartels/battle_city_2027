extends SceneTree
## One of two copies of the whole game that play the campaign with each other, driven by a bot and as fast as the
## connection allows. Started by tools/test_two_copies.sh, which compares what both of them print.
##
## Options after `--`: --relay=<address>, --code-file=<path>, --join (otherwise it creates the game), --seconds=<most>,
## --real-time (60 ticks per second), --wins=<stages to win before it leaves, default all of the game>,
## --level=<easy, medium, hard or expert: what the creator has set>, --friend-level=<what the other one has set>.
## Without them it is medium. --length=<10, 20 or 30 stages: what the creator has set>, --friend-length=<what the other
## one has set>, default the longest and the shortest. A copy fails if it does not play with the level and the length of
## the creator.
## Only in real time: --rest=<seconds>, for so long the first pause and the first outcome stay open and the created room
## waits, --stall=<ms>, for so long the program of the creator stands still once in a battle.

const Main: GDScript = preload("res://game/main.gd")
const BotSource: GDScript = preload("res://tests/support/bot_source.gd")
const LIVES: int = 60
## Ticks per frame of the engine at most.
const STEPS: int = 20


## Plays for the player of this copy in whatever battle is on.
class BotKeyboard:
	extends KeyboardSource
	var main: Main
	var index: int = 0
	var _bot: CommandSource
	var _battle: Simulation


	func next_command() -> TankCommand:
		if _battle != main.simulation:
			_battle = main.simulation
			_bot = BotSource.new(_battle, index)
		return _bot.next_command()


## Counts what goes through the real link, and keeps how it ended.
class WatchedLink:
	extends FriendLink
	var inner: FriendLink
	var sent_msec: PackedInt32Array = []


	func _init(link: FriendLink) -> void:
		inner = link


	func poll() -> void:
		inner.poll()
		_follow()


	func receive() -> Array[PackedByteArray]:
		return inner.receive()


	func send(message: PackedByteArray) -> void:
		if inner.state == State.READY:
			sent_msec.append(Time.get_ticks_msec())
		inner.send(message)


	func close() -> void:
		inner.close()
		_follow()


	func report() -> String:
		return inner.report()


	## The most messages within any `window_msec`.
	func most_within(window_msec: int) -> int:
		var most: int = 0
		var first: int = 0
		for last: int in sent_msec.size():
			while sent_msec[last] - sent_msec[first] >= window_msec:
				first += 1
			most = maxi(most, last - first + 1)
		return most


	func _follow() -> void:
		state = inner.state
		problem = inner.problem
		code = inner.code


var _main: Main
var _code_file: String
var _joins: bool = false
var _wins_wanted: int = 0
## In the settings of the creator and of the one who joins.
var _levels: Array[Difficulty.Level] = [Difficulty.Level.MEDIUM, Difficulty.Level.MEDIUM]
var _lengths: Array[int] = [Campaign.LENGTHS.max(), Campaign.LENGTHS.min()]
var _wins: int = 0
var _losses: int = 0
var _pauses: int = 0
var _is_real_time: bool = false
var _seconds: int = 600
## Of the hashes of all ticks.
var _digest: int = 0
var _ticks: int = 0
var _calls: int = 0
var _last_state: Main.State = Main.State.MENU
var _leave_msec: int = 0
var _was_playing: bool = false
var _link: WatchedLink = null
var _friend: FriendGame = null
var _rest_msec: int = 0
var _stall_msec: int = 0
## Chosen when the time has come, NONE without anything to choose.
var _choice: FriendGame.Choice = FriendGame.Choice.NONE
var _choice_msec: int = 0
var _code_msec: int = 0
## Ticks of the engine in battles, those without a tick of the battle, the times this happened, the most in a row.
var _battle_calls: int = 0
var _waits_total: int = 0
var _waits: int = 0
var _waits_in_row: int = 0
var _longest_wait: int = 0


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--code-file="):
			_code_file = argument.trim_prefix("--code-file=")
		elif argument == "--join":
			_joins = true
		elif argument == "--real-time":
			_is_real_time = true
		elif argument.begins_with("--rest="):
			_rest_msec = argument.trim_prefix("--rest=").to_int() * 1000
		elif argument.begins_with("--stall="):
			_stall_msec = argument.trim_prefix("--stall=").to_int()
		elif argument.begins_with("--seconds="):
			_seconds = argument.trim_prefix("--seconds=").to_int()
		elif argument.begins_with("--wins="):
			_wins_wanted = argument.trim_prefix("--wins=").to_int()
		elif argument.begins_with("--level=") or argument.begins_with("--friend-level="):
			var title: String = argument.get_slice("=", 1).capitalize()
			if not Difficulty.TITLES.values().has(title):
				printerr("Unknown level: ", argument)
				quit(1)
				return
			_levels[int(argument.begins_with("--friend-level="))] = Difficulty.TITLES.find_key(title)
		elif argument.begins_with("--length=") or argument.begins_with("--friend-length="):
			var length: int = argument.get_slice("=", 1).to_int()
			if not Campaign.LENGTHS.has(length):
				printerr("Unknown length: ", argument)
				quit(1)
				return
			_lengths[int(argument.begins_with("--friend-length="))] = length
	_start.call_deferred()


func _start() -> void:
	_main = (load("res://game/main.tscn") as PackedScene).instantiate()
	_main.settings_path = "user://friend_%s.cfg" % ("join" if _joins else "create")
	var settings: GameSettings = GameSettings.new(_main.settings_path)
	settings.level = _levels[int(_joins)]
	settings.game_length = _lengths[int(_joins)]
	# The same on both sides, otherwise there is no game. The lives of the levels are too few for the bots.
	_main.balance = _main.balance.duplicate()
	_main.balance.start_lives = LIVES
	for index: int in _main.levels.size():
		_main.levels[index] = _main.levels[index].duplicate(true)
		_main.levels[index].changes.erase("start_lives")
	if _wins_wanted == 0:
		_wins_wanted = mini(_lengths[0], _main.campaign.stage_paths.size())
	root.add_child(_main)
	_main.set_physics_process(false)
	var bot: BotKeyboard = BotKeyboard.new()
	bot.main = _main
	bot.index = 1 if _joins else 0
	_main.set("_keyboard", bot)
	_main.call("_open_lobby")
	(_lobby("FriendMenu/Center/Plate/Items/" + ("Join" if _joins else "Create")) as Button).pressed.emit()


func _process(_delta: float) -> bool:
	if _main == null:
		return false
	if Time.get_ticks_msec() > _seconds * 1000:
		print("Out of time in state %d" % _main.state)
		_print_numbers()
		quit(1)
		return false
	if not _is_real_time:
		for step: int in STEPS:
			if not _step_on():
				return false
	if _main.state == Main.State.MENU and _main.get("_friend") == null:
		_find_each_other()
	return false


# In real time the engine gives the ticks, 60 a second as in the game.
func _physics_process(_delta: float) -> bool:
	if _is_real_time and _main != null:
		_step_on()
	return false


# Returns whether the game goes on.
func _step_on() -> bool:
	_step()
	if _main.state == Main.State.MENU and _was_playing:
		_finish()
		return false
	return true


func _step() -> void:
	var battle: Simulation = _main.simulation
	var friend: FriendGame = _main.get("_friend")
	var tick: int = friend.get("_tick") if friend != null else -1
	_main.call("_physics_process", 1.0 / 60.0)
	if battle != _main.simulation:
		# A new stage, before its first tick. The bots would lose the base too often to get through all stages in one game.
		_main.simulation.base_lives = _main.balance.base_lives
	if friend == null:
		return
	_was_playing = true
	_friend = friend
	_calls += 1
	if battle == _main.simulation and _main.state == Main.State.BATTLE:
		_battle_calls += 1
		_waits_in_row = _waits_in_row + 1 if (friend.get("_tick") as int) == tick else 0
		_waits_total += mini(_waits_in_row, 1)
		_waits += int(_waits_in_row == 1)
		_longest_wait = maxi(_longest_wait, _waits_in_row)
	if battle == _main.simulation and _main.state != Main.State.MENU and (friend.get("_tick") as int) > tick:
		_ticks += 1
		_digest = hash([_digest, (_main.get("_commands") as BattleCommands).state_hash()])
	if _main.state == Main.State.OPENING:
		_main.set("_opening_left", 1)
	if _leave_msec > 0 and Time.get_ticks_msec() > _leave_msec:
		_main.call("_leave_game")
	if _main.state != _last_state:
		_last_state = _main.state
		_react()
	# One of the two pauses now and then, the other one goes on.
	if _joins and _main.state == Main.State.BATTLE and _ticks % 3000 == 2999:
		_main.call("_ask_pause")
	if _choice != FriendGame.Choice.NONE and Time.get_ticks_msec() >= _choice_msec:
		_main.call("_choose", _choice)
		_choice = FriendGame.Choice.NONE
	if _stall_msec > 0 and not _joins and _main.state == Main.State.BATTLE and _ticks > 600:
		OS.delay_msec(_stall_msec)
		_stall_msec = 0


# With a rest the first choice of each kind waits.
func _choose_later(choice: FriendGame.Choice, is_first: bool) -> void:
	_choice = choice
	_choice_msec = Time.get_ticks_msec() + (_rest_msec if is_first else 0)


func _react() -> void:
	if _main.state == Main.State.PAUSE:
		_pauses += 1
		if not _joins:
			_choose_later(FriendGame.Choice.CONTINUE, _pauses == 1)
	elif _main.state == Main.State.OUTCOME:
		var is_won: bool = _main.simulation.state == Simulation.State.WON
		_wins += 1 if is_won else 0
		_losses += 0 if is_won else 1
		print("battle over: stage %d, won %s, tick %d, digest %d" % [_main.get("_stage_index"), is_won, _ticks, _digest])
		if is_won and _wins_wanted <= (_main.get("_stage_index") as int) + 1:
			# Like a human, who cannot leave in the first second: the other copy may still be on its way to the end.
			if not _joins:
				_leave_msec = Time.get_ticks_msec() + 1000
		elif _joins == (_ticks % 2 == 0):
			_choose_later(_main.call("_choice_after_outcome") as FriendGame.Choice, _wins + _losses == 1)


func _finish() -> void:
	var level: Difficulty.Level = _main.get("_level")
	var length: int = _main.get("_game_length")
	print("played on %s, %d stages: %d wins, %d losses, %d pauses, %d ticks, digest %d" % [
		Difficulty.TITLES[level], length, _wins, _losses, _pauses, _ticks, _digest,
	])
	var settings: GameSettings = GameSettings.new(_main.settings_path)
	print("# in the settings: %s, %d stages" % [Difficulty.TITLES[settings.level], settings.game_length])
	var is_as_set: bool = level == _levels[0] and length == _lengths[0]
	var is_kept: bool = settings.level == _levels[int(_joins)] and settings.game_length == _lengths[int(_joins)]
	_print_numbers()
	if _joins:
		print("# message: ", (_lobby("MessageWindow/Center/Plate/Items/Text") as Label).text)
	_main.queue_free()
	_main = null
	# The last words are still on their way.
	await create_timer(0.5).timeout
	quit(0 if _wins > 0 and is_as_set and is_kept else 1)


func _print_numbers() -> void:
	if _link == null or _friend == null or _link.sent_msec.is_empty():
		return
	print("# %d ms, %d calls" % [Time.get_ticks_msec(), _calls])
	print("# delay %d ticks" % _friend.delay)
	# Faster than real time the speed says nothing.
	if _is_real_time:
		print("# %.1f %% speed, %d waits, the longest %d ms" % [100.0 * (_battle_calls - _waits_total) / maxi(1, _battle_calls), _waits, _longest_wait * 1000 / 60])
	var sent: int = _link.sent_msec.size()
	var msec: int = maxi(1, _link.sent_msec[-1] - _link.sent_msec[0])
	print("# %d messages sent, %.1f per second, at most %d in 1 s, %d in 5 s, %d in 100 ms" % [
		sent, sent * 1000.0 / msec, _link.most_within(1000), _link.most_within(5000), _link.most_within(100),
	])
	print("# end: ", _friend.report())


## The code goes from one to the other through a file.
func _find_each_other() -> void:
	_watch_link()
	if _joins:
		if _rest_msec > 0 and FileAccess.file_exists(_code_file) and _code_msec == 0:
			_code_msec = Time.get_ticks_msec()
		if Time.get_ticks_msec() < _code_msec + _rest_msec:
			return
		if FileAccess.file_exists(_code_file) and (_main.get_node("FriendLobby") as FriendLobby).get("_game") == null:
			var code: String = FileAccess.get_file_as_string(_code_file)
			if RoomCode.is_complete(code):
				(_lobby("FriendJoin") as FriendJoin).join_chosen.emit(code)
				_watch_link()
	elif not FileAccess.file_exists(_code_file):
		var code: String = (_lobby("FriendCode/Center/Plate/Items/Code") as Label).text
		if RoomCode.is_complete(code):
			var file: FileAccess = FileAccess.open(_code_file, FileAccess.WRITE)
			file.store_string(code)
			file.close()


func _watch_link() -> void:
	var game: FriendGame = (_main.get_node("FriendLobby") as FriendLobby).get("_game")
	if game != null and not game.get("_link") is WatchedLink:
		_link = WatchedLink.new(game.get("_link") as FriendLink)
		game.set("_link", _link)


func _lobby(path: String) -> Node:
	return _main.get_node("FriendLobby/" + path)
