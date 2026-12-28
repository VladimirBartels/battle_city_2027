class_name FriendMessage
extends RefCounted
## What two copies of the game tell each other, as bytes. Everything that arrives is untrusted: `read` gives null for a
## message that is not exactly as described here. Numbers are little-endian.
##
## HELLO:    type, "BC", protocol (2), fingerprint of the rules (8), seed of the game (8), level of difficulty (1), stages
##           of the game (1), name of the tank as code points (4 each)
## PROBE:    type, number (1). The creator of the game sends it, the friend sends the same back
## START:    type, delay in ticks (1). From the creator, after the last probe
## COMMANDS: type, round (4), first tick (4), reserve (1), then one byte per tick.
##           With CHECKED_COMMANDS the tick (4) and the hash (4) of a check stand before the commands
## ROUND_END: type, round (4), ticks played in it (4), hash (4)
## CHOICE:   type, round (4), choice (1)
## ALIVE:    type
## END:      type, reason (1)

enum Type { HELLO = 1, COMMANDS, CHECKED_COMMANDS, ROUND_END, CHOICE, ALIVE, END, PROBE, START }

## To be raised with every change of the messages or of the rules in code. The start of HELLO up to this number must stay
## as it is in all versions: otherwise an old copy cannot tell a new one from garbage.
const PROTOCOL: int = 6
const FINGERPRINT_SIZE: int = 8
## Most ticks in one message.
const MAX_COMMANDS: int = 16

const HELLO_START: int = 5
const HELLO_LEVEL: int = HELLO_START + FINGERPRINT_SIZE + 8
const HELLO_LENGTH: int = HELLO_LEVEL + 1
## Without the name.
const HELLO_SIZE: int = HELLO_LENGTH + 1
const COMMANDS_START: int = 10
const CHECK_SIZE: int = 8
const NAME: Array[int] = [66, 67]
## In the byte of a tick: the direction from 0 (none) to 4, then the shot and the wish for a pause.
const DIRECTION_BITS: int = 7
const FIRE_BIT: int = 8
const PAUSE_BIT: int = 16

var type: Type
var protocol: int = 0
var fingerprint: PackedByteArray = []
var game_seed: int = 0
var level: Difficulty.Level = Difficulty.Level.MEDIUM
## One of `Campaign.LENGTHS`.
var game_length: int = Campaign.DEFAULT_LENGTH
## Clean, see `TankName`. Empty without one.
var tank_name: String = ""
## Rounds are described in `FriendGame`.
var game_round: int = 0
## Of the first command, of the check, or the number of ticks played.
var tick: int = 0
var check_tick: int = -1
var check: int = 0
## How many ticks the sender knows ahead of the one it plays.
var reserve: int = 0
## One byte per tick, see `pack_command`.
var commands: PackedByteArray = []
## `FriendGame.Choice`, for END `FriendGame.Ending`, the number of a probe or the delay. The receiver checks which values make sense.
var value: int = 0


static func pack_command(command: TankCommand, wants_pause: bool) -> int:
	return (command.direction + 1) | (FIRE_BIT if command.fire else 0) | (PAUSE_BIT if wants_pause else 0)


static func unpack_command(byte: int) -> TankCommand:
	return TankCommand.new((byte & DIRECTION_BITS) - 1, byte & FIRE_BIT != 0)


static func hello(
	rules: PackedByteArray, seed_of_game: int, own_level: Difficulty.Level, own_length: int, name: String
) -> PackedByteArray:
	var bytes: PackedByteArray = [Type.HELLO, NAME[0], NAME[1], 0, 0]
	bytes.encode_u16(3, PROTOCOL)
	bytes.append_array(rules)
	bytes.resize(HELLO_SIZE)
	bytes.encode_s64(HELLO_START + FINGERPRINT_SIZE, seed_of_game)
	bytes[HELLO_LEVEL] = own_level
	bytes[HELLO_LENGTH] = own_length
	for code: int in TankName.to_code_points(name):
		bytes.resize(bytes.size() + 4)
		bytes.encode_u32(bytes.size() - 4, code)
	return bytes


## `tick_of_check` below 0: without a check.
static func commands_from(
	round_number: int, first_tick: int, own_reserve: int, packed: PackedByteArray, tick_of_check: int = -1, hash_of_check: int = 0
) -> PackedByteArray:
	var has_check: bool = tick_of_check >= 0
	var bytes: PackedByteArray = _start(Type.CHECKED_COMMANDS if has_check else Type.COMMANDS, round_number, COMMANDS_START)
	bytes.encode_u32(5, first_tick)
	bytes[9] = clampi(own_reserve, 0, 255)
	if has_check:
		bytes.resize(COMMANDS_START + CHECK_SIZE)
		bytes.encode_u32(COMMANDS_START, tick_of_check)
		bytes.encode_u32(COMMANDS_START + 4, hash_of_check)
	bytes.append_array(packed)
	return bytes


static func round_end(round_number: int, ticks: int, hash_of_state: int) -> PackedByteArray:
	var bytes: PackedByteArray = _start(Type.ROUND_END, round_number, 13)
	bytes.encode_u32(5, ticks)
	bytes.encode_u32(9, hash_of_state)
	return bytes


static func choice(round_number: int, chosen: int) -> PackedByteArray:
	var bytes: PackedByteArray = _start(Type.CHOICE, round_number, 6)
	bytes[5] = chosen
	return bytes


static func alive() -> PackedByteArray:
	return [Type.ALIVE]


static func probe(number: int) -> PackedByteArray:
	return [Type.PROBE, number]


static func start(delay: int) -> PackedByteArray:
	return [Type.START, delay]


static func end(reason: int) -> PackedByteArray:
	return [Type.END, reason]


static func read(bytes: PackedByteArray) -> FriendMessage:
	if bytes.is_empty():
		return null
	var message: FriendMessage = FriendMessage.new()
	var size: int = bytes.size()
	match bytes[0]:
		Type.HELLO:
			if size < HELLO_START or bytes[1] != NAME[0] or bytes[2] != NAME[1]:
				return null
			message.protocol = bytes.decode_u16(3)
			# What follows may be anything in another version.
			if message.protocol == PROTOCOL:
				if size < HELLO_SIZE or size > HELLO_SIZE + TankName.MAX_LENGTH * 4 or (size - HELLO_SIZE) % 4 != 0:
					return null
				if bytes[HELLO_LEVEL] >= Difficulty.Level.size() or not Campaign.LENGTHS.has(bytes[HELLO_LENGTH]):
					return null
				message.level = bytes[HELLO_LEVEL] as Difficulty.Level
				message.game_length = bytes[HELLO_LENGTH]
				var codes: PackedInt64Array = []
				for place: int in range(HELLO_SIZE, size, 4):
					codes.append(bytes.decode_u32(place))
				message.tank_name = TankName.from_code_points(codes)
				message.fingerprint = bytes.slice(HELLO_START, HELLO_START + FINGERPRINT_SIZE)
				message.game_seed = bytes.decode_s64(HELLO_START + FINGERPRINT_SIZE)
		Type.COMMANDS, Type.CHECKED_COMMANDS:
			var start: int = COMMANDS_START + (CHECK_SIZE if bytes[0] == Type.CHECKED_COMMANDS else 0)
			if size <= start or size > start + MAX_COMMANDS:
				return null
			message.game_round = bytes.decode_u32(1)
			message.tick = bytes.decode_u32(5)
			message.reserve = bytes[9]
			if start > COMMANDS_START:
				message.check_tick = bytes.decode_u32(COMMANDS_START)
				message.check = bytes.decode_u32(COMMANDS_START + 4)
			message.commands = bytes.slice(start)
			for byte: int in message.commands:
				if byte >= PAUSE_BIT * 2 or byte & DIRECTION_BITS > Direction.VECTORS.size():
					return null
		Type.ROUND_END:
			if size != 13:
				return null
			message.game_round = bytes.decode_u32(1)
			message.tick = bytes.decode_u32(5)
			message.check = bytes.decode_u32(9)
		Type.CHOICE:
			if size != 6:
				return null
			message.game_round = bytes.decode_u32(1)
			message.value = bytes[5]
		Type.ALIVE:
			if size != 1:
				return null
		Type.END, Type.PROBE, Type.START:
			if size != 2:
				return null
			message.value = bytes[1]
		_:
			return null
	message.type = bytes[0] as Type
	return message


static func _start(message_type: Type, round_number: int, size: int) -> PackedByteArray:
	var bytes: PackedByteArray = [message_type]
	bytes.resize(size)
	bytes.encode_u32(1, round_number)
	return bytes
