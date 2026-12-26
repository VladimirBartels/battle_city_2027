extends RefCounted
## A small relay for playing with a friend on one computer and for tests. It brings two copies of the game together by
## a code and passes messages on. It knows nothing about the game. The protocol is described in docs/ARCHITECTURE.md:
## a relay on the internet has to follow it as well.
##
## It listens only on this computer. Not part of the app.

const RoomCode: GDScript = preload("res://game/net/room_code.gd")

const ADDRESS: String = "127.0.0.1"
const CREATE_PATH: String = "/create"
const JOIN_PATH: String = "/join/"
## More of them are told to come later, and twice as many are not even answered.
const MAX_PEERS: int = 32
const MAX_MESSAGE: int = 256
const BUFFER_SIZE: int = 4096
const HANDSHAKE_MSEC: int = 5000
## Whoever has got "gone" or "refused" closes the connection itself: closing at once could swallow the text. After this
## time the relay does it.
const FAREWELL_MSEC: int = 2000
const HEARTBEAT_SECONDS: float = 5.0
const CLOSE_NORMAL: int = 1000
const CLOSE_NOT_ALLOWED: int = 1008


class Peer:
	var socket: WebSocketPeer = WebSocketPeer.new()
	## null until it is known what the peer wants, and after the game.
	var room: Room = null
	var is_known: bool = false
	## Messages it may still send at once, -1 before the first one, and when that was calculated.
	var allowance: float = -1.0
	var allowance_msec: int = 0
	## By then the peer has to be known, or gone after the end.
	var until_msec: int = Time.get_ticks_msec() + HANDSHAKE_MSEC


class Room:
	var code: String
	## The first one has created the room.
	var peers: Array[Peer] = []
	var waiting: Array[Letter] = []


## On its way through the relay.
class Letter:
	var to: Peer
	var bytes: PackedByteArray
	var due_msec: int


## To try out a slow connection: every message is held for so long, and for up to `jitter_msec` more.
var delay_msec: int = 0
var jitter_msec: int = 0
## The limits of the relay on the internet: messages per second and at once from one connection, see
## `server/relay/src/limits.js`. 0: without limits, for runs that are faster than real time.
var messages_per_second: int = 0
var message_burst: int = 0
## Gives the time for this delay. Tests have a clock of their own.
var clock: Callable = Time.get_ticks_msec
## What the peers have sent, for measurements. Connecting and texts of the relay are not in it.
var message_count: int = 0
var byte_count: int = 0

var _server: TCPServer = TCPServer.new()
var _peers: Array[Peer] = []
var _rooms: Dictionary[String, Room] = {}
var _crypto: Crypto = Crypto.new()


## Port 0 takes any free one.
func start(port: int) -> Error:
	return _server.listen(port, ADDRESS)


func port() -> int:
	return _server.get_local_port()


func stop() -> void:
	_server.stop()
	for peer: Peer in _peers:
		peer.room = null
	_peers.clear()
	_rooms.clear()


func room_count() -> int:
	return _rooms.size()


## As often as possible.
func poll() -> void:
	while _server.is_connection_available():
		var stream: StreamPeerTCP = _server.take_connection()
		if _peers.size() < 2 * MAX_PEERS:
			_add(stream)
	for peer: Peer in _peers.duplicate():
		_poll_peer(peer)
	for room: Room in _rooms.values():
		_deliver(room)


func _add(stream: StreamPeerTCP) -> void:
	var peer: Peer = Peer.new()
	peer.socket.inbound_buffer_size = BUFFER_SIZE
	peer.socket.outbound_buffer_size = BUFFER_SIZE * 4
	peer.socket.heartbeat_interval = HEARTBEAT_SECONDS
	if peer.socket.accept_stream(stream) == OK:
		_peers.append(peer)


func _poll_peer(peer: Peer) -> void:
	peer.socket.poll()
	var state: WebSocketPeer.State = peer.socket.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING:
		if Time.get_ticks_msec() > peer.until_msec:
			_peers.erase(peer)
		return
	if state == WebSocketPeer.STATE_OPEN and not peer.is_known:
		peer.is_known = true
		peer.socket.set_no_delay(true)
		_welcome(peer)
	while peer.socket.get_available_packet_count() > 0:
		var bytes: PackedByteArray = peer.socket.get_packet()
		if peer.room == null:
			continue
		if peer.socket.was_string_packet() or bytes.size() > MAX_MESSAGE or peer.room.peers.size() < 2 or not _may_send(peer):
			_leave(peer, CLOSE_NOT_ALLOWED)
		else:
			_pass_on(peer, bytes)
	if peer.room == null and Time.get_ticks_msec() > peer.until_msec:
		if peer.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			peer.socket.close(CLOSE_NORMAL)
			peer.until_msec += FAREWELL_MSEC
		else:
			_peers.erase(peer)
			return
	# Asked anew: what is read may be the last before the end.
	if peer.socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_leave(peer, CLOSE_NORMAL)
		_peers.erase(peer)


# The path of the address says what the peer wants.
func _welcome(peer: Peer) -> void:
	if _peers.size() > MAX_PEERS:
		_refuse(peer, "busy")
		return
	var path: String = peer.socket.get_requested_url()
	path = path.substr(path.find("/", path.find("://") + 3)) if path.contains("://") else path
	if path == CREATE_PATH:
		var room: Room = Room.new()
		room.code = _new_code()
		room.peers = [peer]
		peer.room = room
		_rooms[room.code] = room
		peer.socket.send_text("room " + room.code)
		return
	var code: String = path.trim_prefix(JOIN_PATH) if path.begins_with(JOIN_PATH) else ""
	if not _rooms.has(code):
		_refuse(peer, "unknown")
	elif _rooms[code].peers.size() == 2:
		_refuse(peer, "full")
	else:
		peer.room = _rooms[code]
		peer.room.peers.append(peer)
		for member: Peer in peer.room.peers:
			member.socket.send_text("ready")


func _may_send(peer: Peer) -> bool:
	if messages_per_second == 0:
		return true
	var now: int = clock.call()
	if peer.allowance < 0.0:
		peer.allowance = message_burst
	else:
		peer.allowance = minf(message_burst, peer.allowance + (now - peer.allowance_msec) * messages_per_second / 1000.0)
	peer.allowance_msec = now
	if peer.allowance < 1.0:
		return false
	peer.allowance -= 1.0
	return true


func _refuse(peer: Peer, why: String) -> void:
	peer.socket.send_text("refused " + why)
	peer.until_msec = Time.get_ticks_msec() + FAREWELL_MSEC


func _pass_on(peer: Peer, bytes: PackedByteArray) -> void:
	message_count += 1
	byte_count += bytes.size()
	var letter: Letter = Letter.new()
	letter.to = peer.room.peers[1 if peer.room.peers[0] == peer else 0]
	letter.bytes = bytes
	letter.due_msec = (clock.call() as int) + delay_msec + (randi_range(0, jitter_msec) if jitter_msec > 0 else 0)
	# Like a real connection it keeps the order: nothing arrives before what was sent earlier.
	for earlier: Letter in peer.room.waiting:
		if earlier.to == letter.to:
			letter.due_msec = maxi(letter.due_msec, earlier.due_msec)
	peer.room.waiting.append(letter)


# One look at the clock for all of them: if it went on meanwhile, a later letter could overtake an earlier one.
func _deliver(room: Room) -> void:
	var now: int = clock.call()
	var later: Array[Letter] = []
	for letter: Letter in room.waiting:
		if letter.due_msec <= now:
			letter.to.socket.send(letter.bytes)
		else:
			later.append(letter)
	room.waiting = later


# The room goes with the first who leaves, so its code is good for one game.
func _leave(peer: Peer, reason: int) -> void:
	var room: Room = peer.room
	if room == null:
		return
	_rooms.erase(room.code)
	for member: Peer in room.peers:
		member.room = null
		member.until_msec = Time.get_ticks_msec() + FAREWELL_MSEC
	for letter: Letter in room.waiting:
		if letter.to != peer:
			letter.to.socket.send(letter.bytes)
	for member: Peer in room.peers:
		if member != peer:
			member.socket.send_text("gone")
	if peer.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		peer.socket.close(reason)


func _new_code() -> String:
	var code: String = ""
	while code.is_empty() or _rooms.has(code):
		code = ""
		for byte: int in _crypto.generate_random_bytes(RoomCode.LENGTH):
			# 256 is a multiple of the number of symbols, so all are equally likely.
			code += RoomCode.SYMBOLS[byte % RoomCode.SYMBOLS.length()]
	return code
