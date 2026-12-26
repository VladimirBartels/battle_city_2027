class_name RoomCode
extends RefCounted
## The code that a friend types in to join a game.

const LENGTH: int = 4
## Without O and 0, I and 1, which look alike.
const SYMBOLS: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


## Small letters count as capital ones. Everything that cannot be in a code is left out, and so is what is too much.
static func clean(text: String) -> String:
	var result: String = ""
	for symbol: String in text.to_upper():
		if SYMBOLS.contains(symbol) and result.length() < LENGTH:
			result += symbol
	return result


static func is_complete(text: String) -> bool:
	return text.length() == LENGTH and clean(text) == text
