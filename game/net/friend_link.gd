@abstract
class_name FriendLink
extends RefCounted
## The way to the friend's copy of the game. It keeps the order of the messages and loses none of them.
## It knows nothing about the game: `FriendGame` does.

enum State {
	## No answer from the other end yet.
	CONNECTING,
	## The room is open and has its `code`, the friend is not there yet.
	WAITING,
	## Both are there. From now on messages may be sent.
	READY,
	CLOSED,
}
## Why it was closed.
enum Problem { NONE, NO_RELAY, UNKNOWN_CODE, FULL, BUSY, FRIEND_GONE, LOST }

var state: State = State.CONNECTING
var problem: Problem = Problem.NONE
## Of the room, for the one who created it.
var code: String = ""


## Called regularly. Messages that have arrived are ready afterwards, also after the link was closed.
@abstract func poll() -> void


## The messages that have arrived since the last call, in their order.
@abstract func receive() -> Array[PackedByteArray]


@abstract func send(message: PackedByteArray) -> void


## For developers: how the connection ended.
func report() -> String:
	return Problem.keys()[problem]


## What was sent before still arrives.
@abstract func close() -> void
