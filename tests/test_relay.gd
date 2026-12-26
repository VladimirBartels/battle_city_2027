extends "res://tests/support/base_test.gd"
## The local relay with real connections, and the way of the game to it.

const RelayServer: GDScript = preload("res://tools/relay/relay_server.gd")

var relay: RelayServer
var links: Array[RelayLink] = []


func test_two_meet_and_talk() -> void:
	_start()
	var creator: RelayLink = await _create()
	check_eq(relay.room_count(), 1, "one room")
	var friend: RelayLink = _link(creator.code)
	await _until(func() -> bool: return friend.state == FriendLink.State.READY and creator.state == FriendLink.State.READY)
	check_eq([creator.state, friend.state], [FriendLink.State.READY, FriendLink.State.READY], "both are told")
	for number: int in 50:
		creator.send([number, 0, 255])
		friend.send([number])
	await _wait(20)
	var received: Array = creator.receive()
	check_eq(received, range(50).map(func(number: int) -> PackedByteArray: return [number]), "all in their order")
	check_eq(friend.receive().size(), 50, "the other way")
	check_eq([relay.message_count, relay.byte_count], [100, 200], "counted")
	# The last words arrive, then the end.
	creator.send([7])
	creator.close()
	await _until(func() -> bool: return friend.state == FriendLink.State.CLOSED)
	check_eq([friend.state, friend.problem], [FriendLink.State.CLOSED, FriendLink.Problem.FRIEND_GONE], "told that the other one is gone")
	check_eq(friend.receive(), [PackedByteArray([7])] as Array[PackedByteArray], "after the last words")
	check_eq(relay.room_count(), 0, "the room is gone")
	await _check_refused(creator.code, FriendLink.Problem.UNKNOWN_CODE, "an old code")
	await _stop()


func test_wrong_codes_and_full_room() -> void:
	_start()
	var creator: RelayLink = await _create()
	for code: String in ["AAAA" if creator.code != "AAAA" else "BBBB", "A", "../create", creator.code + "A"]:
		await _check_refused(code, FriendLink.Problem.UNKNOWN_CODE, "code " + code)
	check_eq(creator.state, FriendLink.State.WAITING, "the creator still waits")
	var friend: RelayLink = _link(creator.code)
	await _until(func() -> bool: return friend.state == FriendLink.State.READY)
	await _check_refused(creator.code, FriendLink.Problem.FULL, "a third one")
	creator.send([1])
	await _wait(10)
	check_eq(friend.receive().size(), 1, "the two are not disturbed")
	await _stop()


func test_busy_relay() -> void:
	_start()
	var creators: Array[RelayLink] = []
	for count: int in RelayServer.MAX_PEERS:
		creators.append(await _create())
	await _check_refused("", FriendLink.Problem.BUSY, "one too many")
	creators[0].close()
	await _until(func() -> bool: return relay.room_count() == RelayServer.MAX_PEERS - 1)
	await _wait(20)
	await _create()
	await _stop()


func test_code_of_a_room_whose_creator_is_gone() -> void:
	_start()
	var creator: RelayLink = await _create()
	creator.close()
	await _until(func() -> bool: return relay.room_count() == 0)
	await _check_refused(creator.code, FriendLink.Problem.UNKNOWN_CODE, "cancelled")
	await _stop()


func test_codes() -> void:
	_start()
	var codes: Dictionary[String, bool] = {}
	for count: int in 10:
		var creator: RelayLink = await _create()
		check(RoomCode.is_complete(creator.code), "a proper code: " + creator.code)
		codes[creator.code] = true
	check_eq(codes.size(), 10, "all different")
	for symbol: String in "O0I1":
		check(not RoomCode.SYMBOLS.contains(symbol), "no " + symbol)
	check_eq([RoomCode.clean(" ab-c d9x"), RoomCode.clean("o0i1"), RoomCode.is_complete("ABC")], ["ABCD", "", false], "as it is typed")
	await _stop()


func test_no_relay() -> void:
	_start()
	var address: String = "ws://127.0.0.1:%d" % relay.port()
	relay.stop()
	for target: String in [address, "", "nonsense"]:
		var link: RelayLink = RelayLink.new(target)
		links = [link]
		await _until(func() -> bool: return link.state == FriendLink.State.CLOSED)
		check_eq([link.state, link.problem], [FriendLink.State.CLOSED, FriendLink.Problem.NO_RELAY], "nobody at '%s'" % target)
	relay = null
	links.clear()


## Something else that answers, but not like a relay.
func test_nonsense_from_the_relay() -> void:
	for text: String in ["room ABCDE", "room abcd", "hello", "gone", "<html>"]:
		var server: TCPServer = TCPServer.new()
		server.listen(0, "127.0.0.1")
		var link: RelayLink = RelayLink.new("ws://127.0.0.1:%d" % server.get_local_port())
		var socket: WebSocketPeer = WebSocketPeer.new()
		var has_spoken: bool = false
		for frame: int in 200:
			if server.is_connection_available():
				socket.accept_stream(server.take_connection())
			socket.poll()
			if socket.get_ready_state() == WebSocketPeer.STATE_OPEN and not has_spoken:
				has_spoken = true
				socket.send_text(text)
			link.poll()
			if link.state == FriendLink.State.CLOSED:
				break
			OS.delay_msec(1)
			await tree.process_frame
		check_eq(link.state, FriendLink.State.CLOSED, "given up after '%s'" % text)
		check_eq(link.code, "", "no code")


## Whoever does not keep to the protocol is out, and the other one is told.
func test_relay_refuses_what_is_not_allowed() -> void:
	_start()
	for case: int in 2:
		var creator: RelayLink = await _create()
		var friend: RelayLink = _link(creator.code)
		await _until(func() -> bool: return friend.state == FriendLink.State.READY and creator.state == FriendLink.State.READY)
		if case == 0:
			(friend.get("_socket") as WebSocketPeer).send_text("room ABCD")
		else:
			var large: PackedByteArray = []
			large.resize(RelayServer.MAX_MESSAGE + 1)
			friend.send(large)
		await _until(func() -> bool: return creator.state == FriendLink.State.CLOSED)
		check_eq(creator.problem, FriendLink.Problem.FRIEND_GONE, "case %d" % case)
		check_eq(creator.receive().size(), 0, "nothing is passed on")
	await _stop()


## The same limits as on the internet, when they are switched on. Whoever sends too much sees why.
func test_limit_of_messages() -> void:
	_start()
	var now: Array[int] = [0]
	relay.clock = func() -> int: return now[0]
	relay.messages_per_second = 30
	relay.message_burst = 120
	var creator: RelayLink = await _create()
	var friend: RelayLink = _link(creator.code)
	await _until(func() -> bool: return friend.state == FriendLink.State.READY and creator.state == FriendLink.State.READY)
	# 25 a second for a minute: more than the game sends.
	var received: int = 0
	for second: int in 60:
		for count: int in 25:
			creator.send([1])
		now[0] += 1000
		await _wait(2)
		received += friend.receive().size()
	await _wait(20)
	received += friend.receive().size()
	check_eq([received, creator.state], [1500, FriendLink.State.READY], "allowed")
	for count: int in 121:
		creator.send([1])
	await _until(func() -> bool: return creator.state == FriendLink.State.CLOSED and friend.state == FriendLink.State.CLOSED)
	check_eq([creator.problem, friend.problem], [FriendLink.Problem.LOST, FriendLink.Problem.FRIEND_GONE], "too many at once")
	check(creator.report().contains("close code 1008"), "the reason: " + creator.report())
	await _stop()


## The clock goes on while the relay is at work.
func test_slow_connection_keeps_the_order() -> void:
	_start()
	var creator: RelayLink = await _create()
	var friend: RelayLink = _link(creator.code)
	await _until(func() -> bool: return friend.state == FriendLink.State.READY and creator.state == FriendLink.State.READY)
	var now: Array[int] = [0]
	relay.clock = func() -> int:
		now[0] += 1
		return now[0]
	relay.delay_msec = 40
	relay.jitter_msec = 30
	var received: Array[int] = []
	for round: int in 60:
		for count: int in 5:
			creator.send([round * 5 + count, (round * 5 + count) >> 8])
		await _wait(1)
		for bytes: PackedByteArray in friend.receive():
			received.append(bytes.decode_u16(0))
	for wait: int in 400:
		await _wait(1)
		for bytes: PackedByteArray in friend.receive():
			received.append(bytes.decode_u16(0))
		if received.size() == 300:
			break
	var expected: Array[int] = []
	expected.assign(range(300))
	check(received == expected, "all of them in their order, %d have arrived" % received.size())
	await _stop()


func test_only_this_computer() -> void:
	check_eq(RelayServer.ADDRESS, "127.0.0.1", "address")
	# On the internet only with encryption.
	var address: String = ProjectSettings.get_setting("battle_city/friend/relay_address")
	check(address.begins_with("ws://127.0.0.1:") or address.begins_with("wss://"), "the address in the project settings: " + address)
	for script: String in ["two_players", "test_two_copies"]:
		check(FileAccess.get_file_as_string("res://tools/%s.sh" % script).contains('"--relay='), script + " names its relay")


## What the relay learns when a copy connects.
func test_request_says_nothing_about_the_player() -> void:
	var server: TCPServer = TCPServer.new()
	server.listen(0, "127.0.0.1")
	var link: RelayLink = RelayLink.new("ws://127.0.0.1:%d" % server.get_local_port(), "ABCD")
	var stream: StreamPeerTCP = null
	var request: String = ""
	for frame: int in 500:
		link.poll()
		if stream == null and server.is_connection_available():
			stream = server.take_connection()
		if stream != null:
			stream.poll()
			request += stream.get_utf8_string(stream.get_available_bytes()) if stream.get_available_bytes() > 0 else ""
		if request.ends_with("\r\n\r\n"):
			break
		OS.delay_msec(1)
		await tree.process_frame
	var lines: PackedStringArray = request.strip_edges().split("\r\n")
	check_eq(lines[0], "GET /join/ABCD HTTP/1.1", "path")
	var names: Array = Array(lines.slice(1)).map(func(line: String) -> String: return line.get_slice(":", 0).to_lower())
	names.sort()
	check_eq(names, ["connection", "host", "sec-websocket-key", "sec-websocket-version", "upgrade", "user-agent"], "headers")
	check(lines.has("User-Agent: Battle2027"), "a generic name: " + request)
	link.close()


func _start() -> void:
	relay = RelayServer.new()
	check_eq(relay.start(0), OK, "the relay listens")


func _stop() -> void:
	for link: RelayLink in links:
		link.close()
	await _wait(10)
	links.clear()
	relay.stop()


func _link(code: String = "") -> RelayLink:
	var link: RelayLink = RelayLink.new("ws://127.0.0.1:%d" % relay.port(), code)
	links.append(link)
	return link


func _create() -> RelayLink:
	var link: RelayLink = _link()
	await _until(func() -> bool: return link.state == FriendLink.State.WAITING)
	check_eq(link.state, FriendLink.State.WAITING, "a room is made")
	return link


func _check_refused(code: String, problem: FriendLink.Problem, title: String) -> void:
	var link: RelayLink = _link(code)
	await _until(func() -> bool: return link.state == FriendLink.State.CLOSED)
	check_eq([link.state, link.problem], [FriendLink.State.CLOSED, problem], title)


func _wait(frames: int) -> void:
	for frame: int in frames:
		# The connections are real, the frames of a test may be faster than any of them.
		OS.delay_msec(1)
		if relay != null:
			relay.poll()
		for link: RelayLink in links:
			link.poll()
		await tree.process_frame


func _until(is_done: Callable) -> void:
	var deadline: int = Time.get_ticks_msec() + 5000
	while not is_done.call() and Time.get_ticks_msec() < deadline:
		await _wait(1)
