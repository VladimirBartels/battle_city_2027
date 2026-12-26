extends SceneTree
## Runs the local relay: tools/relay.sh. Options after `--`: --port=<number> (default 8765), --delay=<ms> and
## --jitter=<ms> to try out a slow connection, --limit for the limit of messages of the relay on the internet, --stats to print how much was sent every 10 seconds.

const RelayServer: GDScript = preload("res://tools/relay/relay_server.gd")
const STATS_MSEC: int = 10000

var _relay: RelayServer = RelayServer.new()
var _prints_stats: bool = false
var _next_stats_msec: int = STATS_MSEC


func _initialize() -> void:
	var port: int = 8765
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--port="):
			port = argument.trim_prefix("--port=").to_int()
		elif argument.begins_with("--delay="):
			_relay.delay_msec = argument.trim_prefix("--delay=").to_int()
		elif argument.begins_with("--jitter="):
			_relay.jitter_msec = argument.trim_prefix("--jitter=").to_int()
		elif argument == "--limit":
			_relay.messages_per_second = 30
			_relay.message_burst = 120
		elif argument == "--stats":
			_prints_stats = true
		else:
			print("Unknown option: ", argument)
			quit(1)
			return
	var error: Error = _relay.start(port)
	if error != OK:
		print("The relay cannot listen on port %d: %s" % [port, error_string(error)])
		quit(1)
		return
	print("Relay on ws://127.0.0.1:%d" % _relay.port())


func _process(_delta: float) -> bool:
	_relay.poll()
	# Nothing here has to be faster than this, and the computer can rest.
	OS.delay_msec(1)
	if _prints_stats and Time.get_ticks_msec() >= _next_stats_msec:
		_next_stats_msec += STATS_MSEC
		print("%d s: %d messages, %d bytes" % [Time.get_ticks_msec() / 1000, _relay.message_count, _relay.byte_count])
	return false
