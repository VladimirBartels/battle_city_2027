class_name FriendGame
extends RefCounted
## Two copies of the game play the same battles: each of them calculates everything, and only commands and choices are
## sent. A tick is played when the commands of both for it are known. The rules are in GAME_DESIGN.md, "Playing with a
## friend", the messages in `FriendMessage`.
##
## A game is a row of rounds that both copies count in the same way. A battle is a round of ticks and ends with a pause
## or an outcome. Then comes a round without ticks that ends with one choice, and the next battle follows.
##
## Before the first round the creator measures the connection and chooses the delay for the whole game.
##
## It knows neither scenes nor the clock: `poll` gets the time.

enum Step { CONNECTING, WAITING, GREETING, MEASURING, PLAYING, ENDED }
## What the windows of a pause and of an outcome offer besides leaving. The later one in this list counts when both
## choose at the same time.
enum Choice { NONE, CONTINUE, NEXT_STAGE, STAGE_AGAIN, NEW_GAME }
## The first ones are told to the friend, so their numbers are part of the protocol.
enum Ending { NONE, LEFT, LOST, DIFFERENT, BROKEN, NO_RELAY, UNKNOWN_CODE, FULL, BUSY, OTHER_VERSION }
enum Turn { WAIT, TICK, PAUSE }

## Limits of the ticks from a key press to its effect, see `delay`: 0.1 and 0.3 seconds.
const MIN_DELAY: int = 6
const MAX_DELAY: int = 18
## From here on the players are told that the connection is slow.
const SLOW_DELAY: int = 12
## Probes to measure the connection, and the time between two of them: like that of the messages in a battle.
const PROBES: int = 20
const PROBE_MSEC: int = 50
## The slowest ones that do not count: they would make the whole game slow for one hiccup. A break of 150 ms delays four.
const OUTLIERS: int = 4
## A probe that is not back by then counts with its age.
const MEASURING_MSEC: int = 1800
const TICK_MSEC: float = 1000.0 / 60.0
## Commands of so many ticks travel in one message. It must not be more than the delay.
const BATCH: int = 3
## Ticks between two comparisons of the battles.
const CHECK_INTERVAL: int = 60
## Without a word for so long the friend is lost.
const SILENCE_MSEC: int = 8000
## Whoever has nothing to say still says so often that it is there.
const ALIVE_MSEC: int = 2000
## After so long the player is told about the waiting.
const PATIENCE_MSEC: int = 500
## A longer break between two polls is our own: the friend was not silent then.
const OWN_BREAK_MSEC: int = 1000
## Messages kept for later.
const MAX_INBOX: int = 64
## Ticks over which the reserves of commands are measured.
const RESERVE_TICKS: int = 30
const UNKNOWN_RESERVE: int = 255
## Whoever is ahead lets one of so many ticks go by.
const SKIP_INTERVAL: int = 5

var step: Step = Step.CONNECTING
var ending: Ending = Ending.NONE
## Which of the players sits here: the one who created the game is the first.
var player_index: int
## Of both tanks, in the order of the players. The friend's is known as soon as the game is PLAYING.
var names: Array[String] = [TankName.or_default("", 0), TankName.or_default("", 1)]
## Of difficulty. That of the player who created the game counts for both. Known when the game is PLAYING.
var level: Difficulty.Level
## In stages, like the level.
var game_length: int
## Whether the friend was there and has the same version: only then its name is known.
var has_met: bool = false
## For `BattleCommands`, in the order of the players.
var sources: Array[GivenSource] = [GivenSource.new(), GivenSource.new()]
## Ticks from a key press to its effect, for both players alike and for the whole game. Known when the game is PLAYING.
var delay: int = MIN_DELAY
## Whether the player who sits here has asked for the last pause.
var has_paused: bool = false
## The player who sits here is not ready for a choice of the friend. Until then the friend waits for the answer.
var holds_choice: bool = false
## Of the room, once it is known.
var code: String:
	get:
		return _link.code

var _link: FriendLink
var _fingerprint: PackedByteArray
var _game_seed: int = 0
var _tank_name: String
## Gives the seed of every battle, in the same order on both sides.
var _seeds: RandomNumberGenerator = RandomNumberGenerator.new()
var _inbox: Array[FriendMessage] = []

var _now_msec: int = -1
var _heard_msec: int = 0
var _sent_msec: int = 0
var _waiting_since_msec: int = -1

## When the probes were sent, and how long they took. -1 as long as they are under way.
var _probe_sent_msec: Array[int] = []
var _probe_msec: Array[int] = []

var _round: int = 0
var _is_battle: bool = false
## Ticks played in this round.
var _tick: int = 0
## Commands from `_tick` on, as bytes.
var _own_commands: PackedByteArray = []
var _their_commands: PackedByteArray = []
## The last of the own ones, not yet sent.
var _batch: PackedByteArray = []
var _wants_pause: bool = false
## Hashes by tick that the other side has not compared yet.
var _own_checks: Dictionary[int, int] = {}
var _their_checks: Dictionary[int, int] = {}
## The last own check if it is not sent yet, otherwise -1.
var _unsent_check: int = -1
## Ticks and hash of the last battle.
var _own_end: Array[int] = []

var _allowed: Array[Choice] = []
## -1 until there is one.
var _own_choice: int = -1
var _their_choice: int = -1
var _decision: Choice = Choice.NONE

## Least number of commands in reserve during the present measurement, and in the one before.
var _low: int = UNKNOWN_RESERVE
var _reserve: int = UNKNOWN_RESERVE
var _their_reserve: int = UNKNOWN_RESERVE
var _skips: int = 0
var _next_skip: int = 0


## `fingerprint`: of the rules, see `RulesFingerprint`. `game_seed`, `own_level` and `own_length`: from the player with
## index 0, those of the other one are not used. `tank_name`: of the player who sits here, may be empty.
func _init(
	link: FriendLink, index: int, fingerprint: PackedByteArray, game_seed: int, own_level: Difficulty.Level, own_length: int,
	tank_name: String = ""
) -> void:
	_link = link
	player_index = index
	_fingerprint = fingerprint
	_game_seed = game_seed
	level = own_level
	game_length = own_length
	_tank_name = TankName.clean(tank_name)
	names[index] = TankName.or_default(_tank_name, index)


## Called in every tick of the engine, whatever happens in the game. `now_msec`: any clock that only goes forward.
func poll(now_msec: int) -> void:
	if step == Step.ENDED:
		return
	if _now_msec < 0:
		_heard_msec = now_msec
	elif now_msec - _now_msec > OWN_BREAK_MSEC:
		_heard_msec += now_msec - _now_msec
	_now_msec = now_msec
	_link.poll()
	if step == Step.CONNECTING and _link.state == FriendLink.State.WAITING:
		step = Step.WAITING
	if step < Step.GREETING and _link.state == FriendLink.State.READY:
		step = Step.GREETING
		_heard_msec = now_msec
		_send(FriendMessage.hello(_fingerprint, _game_seed, level, game_length, _tank_name))
	_receive()
	_work_off_inbox()
	if step == Step.MEASURING and player_index == 0:
		_measure()
	if step == Step.ENDED:
		return
	if _link.state == FriendLink.State.CLOSED:
		_finish(_ending_of(_link.problem))
	elif step >= Step.GREETING:
		if now_msec - _heard_msec > SILENCE_MSEC:
			_break_off(Ending.LOST)
		elif now_msec - _sent_msec > ALIVE_MSEC:
			_send(FriendMessage.alive())


## The game is over for the friend as well.
func leave() -> void:
	if step != Step.ENDED:
		_break_off(Ending.LEFT)


## For developers: how the game ended. Nothing in it tells who played.
func report() -> String:
	return "%s in round %d after %d ticks of it, delay %d; link: %s" % [
		Ending.keys()[ending], _round, _tick, delay, _link.report(),
	]


func next_battle_seed() -> int:
	return _seeds.randi()


## Whether the players notice how late their tanks react.
func is_slow() -> bool:
	return delay >= SLOW_DELAY


#region Measuring the connection

# The creator sends the probes and decides, the friend only sends them back.
func _measure() -> void:
	var age: int = _now_msec - (_probe_sent_msec[0] if not _probe_sent_msec.is_empty() else _now_msec)
	if _probe_sent_msec.size() < PROBES and age >= PROBE_MSEC * _probe_sent_msec.size():
		_send(FriendMessage.probe(_probe_sent_msec.size()))
		_probe_sent_msec.append(_now_msec)
		_probe_msec.append(-1)
	if (_probe_msec.size() == PROBES and not _probe_msec.has(-1)) or age >= MEASURING_MSEC:
		var times: Array[int] = []
		for index: int in _probe_msec.size():
			times.append(_probe_msec[index] if _probe_msec[index] >= 0 else _now_msec - _probe_sent_msec[index])
		delay = delay_for(times)
		_send(FriendMessage.start(delay))
		_start()


## The delay for probes that took so long there and back. Half of the usual time is the way of a command. How much the
## slow probes need beyond it may all come from one direction, so it counts in full.
static func delay_for(times_msec: Array[int]) -> int:
	var times: Array[int] = times_msec.duplicate()
	times.sort()
	var usual: int = times[times.size() / 2]
	var slow: int = times[maxi(times.size() / 2, times.size() - 1 - OUTLIERS)]
	var way: float = usual / 2.0 + slow - usual
	# A command waits for the others of its message. The half tick is a small margin.
	return clampi(ceili(way / TICK_MSEC + 0.5) + BATCH - 1, MIN_DELAY, MAX_DELAY)


func _start() -> void:
	step = Step.PLAYING
	_decision = Choice.NEW_GAME


func _accept_probe(message: FriendMessage) -> bool:
	if player_index != 0:
		# They come in their order, so nobody can keep us busy with them.
		if step != Step.MEASURING or message.value != _probe_sent_msec.size() or message.value >= PROBES:
			return false
		_probe_sent_msec.append(_now_msec)
		_send(FriendMessage.probe(message.value))
		return true
	# Late ones still come when the game has begun, but every one only once.
	if message.value >= _probe_msec.size() or _probe_msec[message.value] >= 0:
		return false
	_probe_msec[message.value] = _now_msec - _probe_sent_msec[message.value]
	return true


func _accept_start(message: FriendMessage) -> bool:
	if step != Step.MEASURING or player_index == 0 or message.value < MIN_DELAY or message.value > MAX_DELAY:
		return false
	delay = message.value
	_start()
	return true

#endregion


#region A round of ticks

## A new battle, or the old one after a pause.
func begin_battle() -> void:
	_round += 1
	_is_battle = true
	_tick = 0
	_decision = Choice.NONE
	# Nobody can have sent anything for the first ticks.
	_own_commands.resize(delay)
	_own_commands.fill(0)
	_their_commands = _own_commands.duplicate()
	_batch.clear()
	_wants_pause = false
	_own_checks.clear()
	_their_checks.clear()
	_unsent_check = -1
	_low = UNKNOWN_RESERVE
	_reserve = UNKNOWN_RESERVE
	_their_reserve = UNKNOWN_RESERVE
	_skips = 0
	_next_skip = 0
	_waiting_since_msec = -1


## The pause comes with the next command, so both have it in the same tick.
func ask_pause() -> void:
	_wants_pause = _is_battle


## Called once per tick of the engine during a battle. `source`: the player who sits here. It is asked exactly once for
## every tick of the battle. With TICK the commands for the tick are in `sources`, with PAUSE the battle does not go on.
func advance(source: CommandSource) -> Turn:
	if step != Step.PLAYING or not _is_battle:
		return Turn.WAIT
	if _skips > 0 and _tick >= _next_skip:
		_skips -= 1
		_next_skip = _tick + SKIP_INTERVAL
		return Turn.WAIT
	if _own_commands.size() <= delay:
		_add_own_command(FriendMessage.pack_command(source.next_command(), _wants_pause))
		_wants_pause = false
	if _their_commands.is_empty():
		_low = 0
		if _waiting_since_msec < 0:
			_waiting_since_msec = _now_msec
		return Turn.WAIT
	_waiting_since_msec = -1
	_low = mini(_low, _their_commands.size() - 1)
	var own: int = _own_commands[0]
	var theirs: int = _their_commands[0]
	if (own | theirs) & FriendMessage.PAUSE_BIT:
		has_paused = own & FriendMessage.PAUSE_BIT != 0
		return Turn.PAUSE
	_own_commands.remove_at(0)
	_their_commands.remove_at(0)
	sources[player_index].command = FriendMessage.unpack_command(own)
	sources[1 - player_index].command = FriendMessage.unpack_command(theirs)
	_tick += 1
	if _tick % RESERVE_TICKS == 0:
		_compare_reserves()
	return Turn.TICK


## Whether `add_check` is due after the tick just played.
func needs_check() -> bool:
	return _tick % CHECK_INTERVAL == 0


## `state_hash`: of the battle after the last tick.
func add_check(state_hash: int) -> void:
	_own_checks[_tick] = state_hash
	_unsent_check = _tick
	_compare_checks()


## Whether the player should be told that the friend is late.
func is_waiting_long() -> bool:
	return _waiting_since_msec >= 0 and _now_msec - _waiting_since_msec >= PATIENCE_MSEC


func _add_own_command(byte: int) -> void:
	_own_commands.append(byte)
	_batch.append(byte)
	if _batch.size() < BATCH:
		return
	var first: int = _tick + _own_commands.size() - _batch.size()
	if _own_checks.has(_unsent_check):
		_send(FriendMessage.commands_from(_round, first, _reserve, _batch, _unsent_check, _own_checks[_unsent_check]))
	else:
		_send(FriendMessage.commands_from(_round, first, _reserve, _batch))
	_unsent_check = -1
	_batch.clear()


# Whoever is ahead of the other has fewer commands in reserve and would wait for every late one. It lets some ticks go
# by until both have the same.
func _compare_reserves() -> void:
	_reserve = _low
	_low = UNKNOWN_RESERVE
	# Every other time: the friend must first tell what has come of it.
	if _their_reserve != UNKNOWN_RESERVE and _tick % (RESERVE_TICKS * 2) == 0:
		_skips = maxi(0, (_their_reserve - _reserve) / 2)


func _compare_checks() -> void:
	for tick: int in _their_checks.keys():
		if _own_checks.has(tick):
			if _own_checks[tick] != _their_checks[tick]:
				_break_off(Ending.DIFFERENT)
				return
			_their_checks.erase(tick)

#endregion
#region A round with a choice

## The battle has ended with a pause or an outcome. `allowed`: what can be chosen now.
func begin_choice(allowed: Array[Choice], state_hash: int) -> void:
	_send(FriendMessage.round_end(_round, _tick, state_hash))
	_own_end = [_tick, state_hash]
	_round += 1
	_is_battle = false
	_allowed = allowed
	_own_choice = -1
	_their_choice = -1
	_decision = Choice.NONE
	_waiting_since_msec = -1
	for source: GivenSource in sources:
		source.command = TankCommand.new()


## Counts for both as soon as the friend has answered. Without effect if it is not allowed now or something was chosen.
func choose(choice: Choice) -> void:
	if step == Step.PLAYING and not _is_battle and _own_choice < 0 and _allowed.has(choice):
		_waiting_since_msec = _now_msec
		_send_choice(choice)


## The common choice, once. NONE as long as there is none. After it `begin_battle` is due.
func take_decision() -> Choice:
	var result: Choice = _decision
	_decision = Choice.NONE
	return result


func _send_choice(choice: Choice) -> void:
	_own_choice = choice
	_send(FriendMessage.choice(_round, choice))
	_decide()


func _decide() -> void:
	if _own_choice >= 0 and _their_choice >= 0:
		_decision = maxi(_own_choice, _their_choice) as Choice
		_waiting_since_msec = -1

#endregion
#region Messages

func _receive() -> void:
	for bytes: PackedByteArray in _link.receive():
		var message: FriendMessage = FriendMessage.read(bytes)
		if message == null or _inbox.size() >= MAX_INBOX:
			_break_off(Ending.BROKEN)
			return
		_heard_msec = _now_msec
		if message.type == FriendMessage.Type.END:
			# At once, whatever is still waiting.
			var is_known: bool = message.value >= Ending.LEFT and message.value <= Ending.BROKEN
			_finish(message.value as Ending if is_known else Ending.BROKEN)
			return
		if message.type != FriendMessage.Type.ALIVE:
			_inbox.append(message)


# In their order. A message for something that is still to come here stops the others.
func _work_off_inbox() -> void:
	while step != Step.ENDED and not _inbox.is_empty():
		var message: FriendMessage = _inbox[0]
		if _is_early(message):
			return
		_inbox.remove_at(0)
		if not _accept(message) and step != Step.ENDED:
			_break_off(Ending.BROKEN)


# The friend may have begun the next battle already, or ended the present one. A pause can come just before the end: then
# the next battle may be over as well before we have begun it. For that the friend has made its choice.
func _is_early(message: FriendMessage) -> bool:
	var is_of_next_battle: bool = step == Step.PLAYING and not _is_battle and message.game_round == _round + 1
	match message.type:
		FriendMessage.Type.COMMANDS, FriendMessage.Type.CHECKED_COMMANDS:
			return is_of_next_battle
		FriendMessage.Type.ROUND_END:
			if is_of_next_battle:
				return _their_choice >= 0
			return _is_battle and message.game_round == _round and _tick <= message.tick
		FriendMessage.Type.CHOICE:
			return holds_choice
	return false


# Returns false for a message that a sound copy of the game does not send now.
func _accept(message: FriendMessage) -> bool:
	match message.type:
		FriendMessage.Type.HELLO:
			return _accept_hello(message)
		FriendMessage.Type.PROBE:
			return _accept_probe(message)
		FriendMessage.Type.START:
			return _accept_start(message)
		FriendMessage.Type.COMMANDS, FriendMessage.Type.CHECKED_COMMANDS:
			return _accept_commands(message)
		FriendMessage.Type.ROUND_END:
			return _accept_round_end(message)
		FriendMessage.Type.CHOICE:
			return _accept_choice(message)
	return false


func _accept_hello(message: FriendMessage) -> bool:
	if step != Step.GREETING:
		return false
	if message.protocol != FriendMessage.PROTOCOL or message.fingerprint != _fingerprint:
		# The friend has our greeting and finds out by itself.
		_finish(Ending.OTHER_VERSION)
		return true
	_seeds.seed = _game_seed if player_index == 0 else message.game_seed
	if player_index != 0:
		level = message.level
		game_length = message.game_length
	names[1 - player_index] = TankName.or_default(message.tank_name, 1 - player_index)
	has_met = true
	step = Step.MEASURING
	return true


func _accept_commands(message: FriendMessage) -> bool:
	if not _is_battle and _round > 0 and message.game_round == _round - 1:
		# Sent before the friend knew that the battle would end.
		return true
	if not _is_battle or message.game_round != _round:
		return false
	# The friend cannot have played farther than our commands reach.
	var known: int = _their_commands.size() + message.commands.size()
	if message.tick != _tick + _their_commands.size() or known > 2 * (delay + 1):
		return false
	_their_commands.append_array(message.commands)
	_their_reserve = message.reserve
	return message.check_tick < 0 or _accept_check(message)


# Every check has to come, in its order, and not much later than the commands after it.
func _accept_check(message: FriendMessage) -> bool:
	if message.check_tick % CHECK_INTERVAL != 0 or message.check_tick > message.tick:
		return false
	if message.check_tick <= _tick and not _own_checks.has(message.check_tick):
		return false
	_their_checks[message.check_tick] = message.check
	_compare_checks()
	return true


func _accept_round_end(message: FriendMessage) -> bool:
	if _is_battle and message.game_round == _round:
		# We have played on beyond its end.
		_break_off(Ending.DIFFERENT)
		return true
	if _is_battle or _own_end.is_empty() or message.game_round != _round - 1:
		return false
	if _own_end != ([message.tick, message.check] as Array[int]):
		_break_off(Ending.DIFFERENT)
	return true


func _accept_choice(message: FriendMessage) -> bool:
	if _is_battle or _round == 0 or message.game_round != _round or _their_choice >= 0:
		return false
	# "Nothing" is only an answer.
	if message.value == Choice.NONE:
		if _own_choice < 0:
			return false
	elif not _allowed.has(message.value):
		return false
	_their_choice = message.value
	if _own_choice < 0:
		_send_choice(Choice.NONE)
	else:
		_decide()
	return true


func _send(bytes: PackedByteArray) -> void:
	_sent_msec = _now_msec
	_link.send(bytes)


# `why` is told to the friend.
func _break_off(why: Ending) -> void:
	_send(FriendMessage.end(why))
	_finish(why)


func _finish(why: Ending) -> void:
	step = Step.ENDED
	ending = why
	_decision = Choice.NONE
	_waiting_since_msec = -1
	_inbox.clear()
	_link.close()


static func _ending_of(problem: FriendLink.Problem) -> Ending:
	match problem:
		FriendLink.Problem.NO_RELAY:
			return Ending.NO_RELAY
		FriendLink.Problem.UNKNOWN_CODE:
			return Ending.UNKNOWN_CODE
		FriendLink.Problem.FULL:
			return Ending.FULL
		FriendLink.Problem.BUSY:
			return Ending.BUSY
	return Ending.LOST

#endregion
