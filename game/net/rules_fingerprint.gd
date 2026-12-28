class_name RulesFingerprint
extends RefCounted
## A short number for the rules in `game/data/`: two copies of the game can play together only if it is the same.
## Rules in code are not in it, for them there is `FriendMessage.PROTOCOL`.


static func of(balance: Balance, levels: Array[Difficulty], stages: Array[Stage]) -> PackedByteArray:
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	var parts: PackedStringArray = [version]
	_describe(balance, parts)
	for level: Difficulty in levels:
		_describe(level, parts)
	for stage: Stage in stages:
		_describe(stage, parts)
	return "\n".join(parts).sha256_buffer().slice(0, FriendMessage.FINGERPRINT_SIZE)


# All values set in a resource, by name, and the resources in it.
static func _describe(value: Variant, parts: PackedStringArray) -> void:
	if value is Resource:
		var resource: Resource = value
		for property: Dictionary in resource.get_property_list():
			var usage: int = property["usage"]
			var name: String = property["name"]
			if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
				parts.append(name)
				_describe(resource.get(name), parts)
	elif typeof(value) == TYPE_ARRAY:
		var list: Array = value
		parts.append(str(list.size()))
		for item: Variant in list:
			_describe(item, parts)
	else:
		parts.append(var_to_str(value))
