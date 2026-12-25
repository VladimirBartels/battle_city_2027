class_name TankName
extends RefCounted
## The name a player gives the own tank in a game with a friend. It is stored and sent as code points: unlike a text in
## UTF-8 they can be checked one by one before they become a text.

const MAX_LENGTH: int = 12
## Letters of any alphabet with their marks, digits, space, hyphen.
const ALLOWED: String = "[\\p{L}\\p{M}\\p{Nd} \\-]"
## Marks pile up over a letter. More than these are not needed in any name.
const MAX_MARKS: int = 2
const MAX_CODE_POINT: int = 0x10ffff
const SURROGATES: Vector2i = Vector2i(0xd800, 0xdfff)


## While it is typed: leaves out what is not allowed and what is too much.
static func filter(text: String) -> String:
	var allowed: RegEx = RegEx.create_from_string(ALLOWED)
	var mark: RegEx = RegEx.create_from_string("\\p{M}")
	var result: String = ""
	# Without a letter before it a mark has nowhere to stand.
	var marks: int = MAX_MARKS
	for symbol: String in text:
		if result.length() == MAX_LENGTH:
			break
		if allowed.search(symbol) == null:
			continue
		marks = marks + 1 if mark.search(symbol) != null else 0
		if marks <= MAX_MARKS:
			result += symbol
	return result


## As it is used: also without spaces that nobody sees. Empty without a name.
static func clean(text: String) -> String:
	return filter(" ".join(filter(text).split(" ", false)))


static func or_default(name: String, player_index: int) -> String:
	return name if not name.is_empty() else "Player %d" % (player_index + 1)


static func to_code_points(name: String) -> PackedInt64Array:
	var result: PackedInt64Array = []
	for index: int in name.length():
		result.append(name.unicode_at(index))
	return result


## Empty for anything that is not a clean name.
static func from_code_points(codes: PackedInt64Array) -> String:
	if codes.size() > MAX_LENGTH:
		return ""
	var result: String = ""
	for code: int in codes:
		if code <= 0 or code > MAX_CODE_POINT or (code >= SURROGATES.x and code <= SURROGATES.y):
			return ""
		result += char(code)
	return result if clean(result) == result else ""
