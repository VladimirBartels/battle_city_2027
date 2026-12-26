class_name RelayLink
extends FriendLink
## The way to the friend through a relay server. Its protocol is described in docs/ARCHITECTURE.md: the relay speaks to
## us in texts, binary messages come from the friend.

const CREATE_PATH: String = "/create"
const JOIN_PATH: String = "/join/"
## Some servers turn away whoever does not say what it is. Always the same, so it says nothing about the player.
const HEADERS: PackedStringArray = ["User-Agent: Battle2027"]
const CONNECT_MSEC: int = 6000
## The socket itself then asks whether the relay is still there. This is no message that the relay counts.
const HEARTBEAT_SECONDS: float = 5.0
## Far more than the game sends. The socket closes itself when a message does not fit.
const BUFFER_SIZE: int = 4096
const MAX_PACKETS: int = 256
## A socket that gets the end of the connection together with a message drops the message. So after our last words the
## connection stays open for this long in the background, or until the friend has answered by leaving as well.
const LAST_WORDS_MSEC: int = 1000
## How long the end itself may take.
const FAREWELL_MSEC: int = 2000

var _socket: WebSocketPeer = WebSocketPeer.new()
var _started_msec: int = Time.get_ticks_msec()
var _is_open: bool = false
var _messages: Array[PackedByteArray] = []


## `address`: of the relay, like "ws://127.0.0.1:8765". Without a `room` a new one is created.
func _init(address: String, room: String = "") -> void:
	_socket.inbound_buffer_size = BUFFER_SIZE
	_socket.outbound_buffer_size = BUFFER_SIZE
	_socket.max_queued_packets = MAX_PACKETS
	_socket.heartbeat_interval = HEARTBEAT_SECONDS
	_socket.handshake_headers = HEADERS
	var path: String = CREATE_PATH if room.is_empty() else JOIN_PATH + room
	# With wss:// the certificate of the relay is checked against those of the system or of Godot.
	# Godot reports an address without a protocol as an error of the engine.
	var is_address: bool = address.begins_with("ws://") or address.begins_with("wss://")
	if not is_address or _socket.connect_to_url(address.trim_suffix("/") + path, TLSOptions.client()) != OK:
		_end(Problem.NO_RELAY)


func poll() -> void:
	if state == State.CLOSED:
		return
	_socket.poll()
	var socket_state: WebSocketPeer.State = _socket.get_ready_state()
	if socket_state == WebSocketPeer.STATE_OPEN and not _is_open:
		_is_open = true
		# Small messages must not wait for each other.
		_socket.set_no_delay(true)
	while state != State.CLOSED and _socket.get_available_packet_count() > 0:
		var packet: PackedByteArray = _socket.get_packet()
		if _socket.was_string_packet():
			_obey(packet.get_string_from_ascii())
		elif state == State.READY:
			_messages.append(packet)
	if state == State.CLOSED:
		return
	if socket_state == WebSocketPeer.STATE_CLOSED:
		_end(Problem.LOST if _is_open else Problem.NO_RELAY)
	elif state == State.CONNECTING and Time.get_ticks_msec() - _started_msec > CONNECT_MSEC:
		_end(Problem.NO_RELAY)


func receive() -> Array[PackedByteArray]:
	var result: Array[PackedByteArray] = _messages
	_messages = []
	return result


func send(message: PackedByteArray) -> void:
	if state == State.READY:
		_socket.send(message)


## Close codes: 1000 a normal end, 1008 the relay does not allow what we sent, -1 a connection that broke.
func report() -> String:
	return "%s, close code %d, reason '%s', %d ms after connecting" % [
		super(), _socket.get_close_code(), _socket.get_close_reason(), Time.get_ticks_msec() - _started_msec,
	]


func close() -> void:
	if state != State.CLOSED:
		_end(Problem.NONE)


# Whatever else the relay says is nothing we know.
func _obey(text: String) -> void:
	var is_new: bool = state == State.CONNECTING
	if is_new and text.begins_with("room ") and RoomCode.is_complete(text.trim_prefix("room ")):
		code = text.trim_prefix("room ")
		state = State.WAITING
	elif text == "ready" and state != State.READY:
		state = State.READY
	elif text == "refused unknown" and is_new:
		_end(Problem.UNKNOWN_CODE)
	elif text == "refused full" and is_new:
		_end(Problem.FULL)
	elif text == "refused busy" and is_new:
		_end(Problem.BUSY)
	elif text == "gone":
		_end(Problem.FRIEND_GONE)
	else:
		_end(Problem.LOST if _is_open and not is_new else Problem.NO_RELAY)


func _end(why: Problem) -> void:
	var has_last_words: bool = state == State.READY and why == Problem.NONE
	state = State.CLOSED
	problem = why
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		return
	_say_farewell(_socket, Time.get_ticks_msec() + (LAST_WORDS_MSEC if has_last_words else 0))


# Without the link: nobody else has to wait for it.
static func _say_farewell(socket: WebSocketPeer, close_msec: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var is_closing: bool = false
	while socket.get_ready_state() != WebSocketPeer.STATE_CLOSED and Time.get_ticks_msec() < close_msec + FAREWELL_MSEC:
		var is_over: bool = Time.get_ticks_msec() >= close_msec
		while socket.get_available_packet_count() > 0:
			var packet: PackedByteArray = socket.get_packet()
			is_over = is_over or (socket.was_string_packet() and packet.get_string_from_ascii() == "gone")
		if is_over and not is_closing:
			is_closing = true
			socket.close()
		socket.poll()
		await tree.process_frame
