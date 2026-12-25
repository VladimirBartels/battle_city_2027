extends SceneTree
## Plays through server/relay/test/scenarios.txt with a real relay and measures the way to the friend and back. Run by
## tools/check_relay.sh <address>. It takes about a minute. Options:
##   --limits         also tries wrong codes until the relay refuses them. After that nobody at this internet connection
##                    can join a game for up to a minute. The local relay has no such limit
##   --no-user-agent  connects without the header, to see whether the relay can be reached like that as well

const SCENARIOS_PATH: String = "res://server/relay/test/scenarios.txt"
## The same as in game/net/relay_link.gd. Cloudflare may refuse whoever does not say what it is.
const USER_AGENT: String = "User-Agent: Battle2027"
const CODE_PATTERN: String = "^room ([A-HJ-NP-Z2-9]{4})$"
## For anything that has to happen.
const PATIENCE_MSEC: int = 10000
## For anything that must not.
const QUIET_MSEC: int = 500
## See `RelayLink`.
const LAST_WORDS_MSEC: int = 1000
const PROBES: int = 100
## Like the messages of the game.
const PROBE_MSEC: int = 50
const PROBE_SIZE: int = 13
const MAX_WRONG_CODES: int = 15


class Copy:
	var socket: WebSocketPeer = WebSocketPeer.new()
	## Texts, and binary messages as hex.
	var inbox: PackedStringArray = []

	func poll() -> void:
		socket.poll()
		while socket.get_available_packet_count() > 0:
			var packet: PackedByteArray = socket.get_packet()
			inbox.append(packet.get_string_from_utf8() if socket.was_string_packet() else packet.hex_encode())

	func is_open() -> bool:
		return socket.get_ready_state() == WebSocketPeer.STATE_OPEN

	func is_closed() -> bool:
		return socket.get_ready_state() == WebSocketPeer.STATE_CLOSED


var _address: String = ""
var _has_user_agent: bool = true
var _tries_limits: bool = false
var _copies: Array[Copy] = []
var _failures: int = 0
## Of the scenario that is running. Empty as long as everything is right.
var _problem: String = ""


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--limits":
			_tries_limits = true
		elif argument == "--no-user-agent":
			_has_user_agent = false
		elif argument.begins_with("ws://") or argument.begins_with("wss://"):
			_address = argument.trim_suffix("/")
		else:
			print("Unknown option: ", argument)
			quit(1)
			return
	if _address.is_empty():
		print("Which relay? Like ws://127.0.0.1:8765 or wss://<name>.workers.dev")
		quit(1)
		return
	if _check_connection():
		var scenarios: Dictionary[String, PackedStringArray] = _load_scenarios()
		if scenarios.is_empty():
			_problem = "nothing found in " + SCENARIOS_PATH
			_report("Scenarios")
		for title: String in scenarios:
			_run(scenarios[title])
			_report(title)
		_measure()
		_report("The way there and back")
		if _tries_limits:
			_check_limits()
			_report("Too many wrong codes")
	print("The relay works" if _failures == 0 else "Failed: %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _report(title: String) -> void:
	for copy: Copy in _copies:
		copy.socket.close()
	_wait_until(func() -> bool: return _copies.all(func(copy: Copy) -> bool: return copy.is_closed()), 3000)
	_copies.clear()
	print("%s  %s%s" % ["ok    " if _problem.is_empty() else "FAILED", title, "" if _problem.is_empty() else ": " + _problem])
	if not _problem.is_empty():
		_failures += 1
	_problem = ""


# A code that no room can have shows whether anybody is there, and does not count as an attempt.
func _check_connection() -> bool:
	var started: int = Time.get_ticks_msec()
	var copy: Copy = _connect_to("/join/")
	if not copy.is_open():
		_problem = "no connection to " + _address
	var msec: int = Time.get_ticks_msec() - started
	_report("Connected in %d ms, %s" % [msec, "with a User-Agent" if _has_user_agent else "without a User-Agent"])
	return _failures == 0


func _run(lines: PackedStringArray) -> void:
	var names: Dictionary[String, Copy] = {}
	var codes: Dictionary[String, String] = {}
	var code_pattern: RegEx = RegEx.create_from_string(CODE_PATTERN)
	var step: RegEx = RegEx.create_from_string("^(\\w+) (opens|joins|gets|sends|says|leaves|is closed) ?(.*)$")
	for line: String in lines:
		if not _problem.is_empty():
			return
		if line.begins_with("wait "):
			_wait_until(func() -> bool: return false, line.trim_prefix("wait ").to_int() * 1000)
			continue
		var parts: RegExMatch = step.search(line)
		if parts == null:
			_problem = "not understood: " + line
			return
		var name: String = parts.get_string(1)
		var rest: String = parts.get_string(3)
		var copy: Copy = names.get(name)
		match parts.get_string(2):
			"opens", "joins":
				copy = _connect_to(rest if parts.get_string(2) == "opens" else "/join/" + codes[rest])
				names[name] = copy
				if not copy.is_open():
					_problem = line + ": no connection"
			"gets":
				_wait_until(func() -> bool: return not copy.inbox.is_empty() or copy.is_closed(), PATIENCE_MSEC)
				var text: String = "nothing" if copy.inbox.is_empty() else copy.inbox[0]
				if not copy.inbox.is_empty():
					copy.inbox.remove_at(0)
				var code: RegExMatch = code_pattern.search(text)
				if rest == "room *" and code != null:
					codes[name] = code.get_string(1)
				elif text != (_to_bytes(rest).hex_encode() if _is_binary(rest) else rest):
					_problem = "%s: %s" % [line, text.left(80)]
					if text == "refused busy":
						_problem += ". Wait a minute and try again"
			"sends":
				copy.socket.send(_to_bytes(rest))
			"says":
				copy.socket.send_text(rest)
			"leaves":
				# Like the game: Godot drops a message that arrives together with the end of the connection.
				_wait_until(func() -> bool: return false, LAST_WORDS_MSEC)
				copy.socket.close()
				_wait_until(copy.is_closed, PATIENCE_MSEC)
			"is closed":
				_wait_until(copy.is_closed, PATIENCE_MSEC)
				if copy.socket.get_close_code() != rest.to_int():
					_problem = "%s: %d" % [line, copy.socket.get_close_code()]
	_wait_until(func() -> bool: return false, QUIET_MSEC)
	for name: String in names:
		if not names[name].inbox.is_empty():
			_problem = "%s gets something else: %s" % [name, names[name].inbox[0].left(80)]


# Like the game does it before the first stage: the friend sends back what the creator has sent. Both are on this
# computer, so a message goes to the relay and back twice.
func _measure() -> void:
	var creator: Copy = _connect_to("/create")
	_wait_until(func() -> bool: return not creator.inbox.is_empty(), PATIENCE_MSEC)
	if creator.inbox.is_empty() or not creator.inbox[0].begins_with("room "):
		_problem = "no room"
		return
	var friend: Copy = _connect_to("/join/" + creator.inbox[0].trim_prefix("room "))
	_wait_until(func() -> bool: return creator.inbox.size() == 2 and friend.inbox.size() == 1, PATIENCE_MSEC)
	if creator.inbox.size() != 2 or friend.inbox.size() != 1:
		_problem = "not together"
		return
	creator.inbox.clear()
	friend.inbox.clear()
	var sent: PackedInt64Array = []
	var times: PackedFloat32Array = []
	var next_msec: int = Time.get_ticks_msec()
	var end_msec: int = next_msec + PROBES * PROBE_MSEC + PATIENCE_MSEC
	while times.size() < PROBES and Time.get_ticks_msec() < end_msec:
		if sent.size() < PROBES and Time.get_ticks_msec() >= next_msec:
			next_msec += PROBE_MSEC
			var probe: PackedByteArray = []
			probe.resize(PROBE_SIZE)
			probe[0] = sent.size()
			sent.append(Time.get_ticks_usec())
			creator.socket.send(probe)
		friend.poll()
		for text: String in friend.inbox:
			friend.socket.send(text.hex_decode())
		friend.inbox.clear()
		creator.poll()
		for text: String in creator.inbox:
			if text.hex_decode().size() != PROBE_SIZE or text.hex_decode()[0] != times.size():
				_problem = "a wrong message: " + text.left(80)
				return
			times.append((Time.get_ticks_usec() - sent[times.size()]) / 1000.0)
		creator.inbox.clear()
		OS.delay_usec(200)
	if times.size() < PROBES:
		_problem = "%d of %d messages came back" % [times.size(), PROBES]
		return
	times.sort()
	print("        in ms: fastest %.1f, middle %.1f, 95 of 100 within %.1f, slowest %.1f" % [times[0], times[PROBES / 2], times[PROBES * 95 / 100 - 1], times[-1]])


func _check_limits() -> void:
	for number: int in MAX_WRONG_CODES:
		var copy: Copy = _connect_to("/join/ZZZZ")
		_wait_until(func() -> bool: return not copy.inbox.is_empty(), PATIENCE_MSEC)
		var text: String = "nothing" if copy.inbox.is_empty() else copy.inbox[0]
		if text == "refused busy":
			print("        refused after %d more wrong codes" % number)
			return
		if text != "refused unknown":
			_problem = "an answer to a wrong code: " + text
			return
	_problem = "%d wrong codes were not enough" % MAX_WRONG_CODES


func _connect_to(path: String) -> Copy:
	var copy: Copy = Copy.new()
	if _has_user_agent:
		copy.socket.handshake_headers = [USER_AGENT]
	_copies.append(copy)
	if copy.socket.connect_to_url(_address + path) == OK:
		_wait_until(func() -> bool: return copy.is_open() or copy.is_closed(), PATIENCE_MSEC)
	if copy.is_open():
		copy.socket.set_no_delay(true)
	return copy


func _wait_until(is_done: Callable, msec: int) -> void:
	var end_msec: int = Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < end_msec:
		for copy: Copy in _copies:
			copy.poll()
		if is_done.call():
			return
		OS.delay_msec(1)


func _load_scenarios() -> Dictionary[String, PackedStringArray]:
	var result: Dictionary[String, PackedStringArray] = {}
	var title: String = ""
	for line: String in FileAccess.get_file_as_string(SCENARIOS_PATH).split("\n", false):
		if line.begins_with("== "):
			title = line.trim_prefix("== ")
			result[title] = PackedStringArray()
		elif not line.begins_with("#"):
			result[title].append(line)
	return result


func _is_binary(text: String) -> bool:
	return text.ends_with(" bytes") or text.is_valid_hex_number()


# "01ff", or "256 bytes" of zeros.
func _to_bytes(text: String) -> PackedByteArray:
	if not text.ends_with(" bytes"):
		return text.hex_decode()
	var bytes: PackedByteArray = []
	bytes.resize(text.to_int())
	return bytes
