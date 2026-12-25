extends FriendLink
## Connects two copies of the game within a test. Time is a number that the test sets, so every run is the same.
## Like the real connection it keeps the order and loses nothing, however late a message is.

const MemoryLink: GDScript = preload("res://tests/support/memory_link.gd")

## Common to both ends.
class Line:
	var now_msec: int = 0
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	## One way, and up to `jitter_msec` more for every message.
	var delay_msec: int = 0
	var jitter_msec: int = 0
	## Nothing arrives until this time, and then all at once.
	var held_until_msec: int = 0


var line: Line
## What this end has sent.
var sent: Array[PackedByteArray] = []

## Without a cycle of references.
var _other: WeakRef
var _arriving: Array[PackedByteArray] = []
var _due_msec: Array[int] = []


static func make_pair(network: Line) -> Array:
	var ends: Array = [MemoryLink.new(), MemoryLink.new()]
	for index: int in 2:
		var end: MemoryLink = ends[index]
		end.line = network
		end._other = weakref(ends[1 - index])
		end.state = State.READY
	return ends


func poll() -> void:
	pass


func receive() -> Array[PackedByteArray]:
	var result: Array[PackedByteArray] = []
	while line.now_msec >= line.held_until_msec and not _arriving.is_empty() and _due_msec[0] <= line.now_msec:
		result.append(_arriving.pop_front())
		_due_msec.pop_front()
	# The relay says that the friend is gone after all its messages.
	var other: MemoryLink = _other.get_ref()
	if _arriving.is_empty() and state == State.READY and (other == null or other.state == State.CLOSED):
		state = State.CLOSED
		problem = Problem.FRIEND_GONE
	return result


func send(message: PackedByteArray) -> void:
	if state != State.READY:
		return
	sent.append(message)
	var other: MemoryLink = _other.get_ref()
	if other != null:
		other.put(message)


## A message from the other end, or one that a test has made up.
func put(message: PackedByteArray) -> void:
	var due: int = line.now_msec + line.delay_msec + line.generator.randi_range(0, line.jitter_msec)
	_arriving.append(message)
	_due_msec.append(maxi(due, _due_msec[-1] if not _due_msec.is_empty() else 0))


func close() -> void:
	state = State.CLOSED
