class_name CombinedSource
extends CommandSource
## Several devices in the hands of one human. The first one that gives a direction decides it, any of them can fire.

var _sources: Array[CommandSource]


func _init(sources: Array[CommandSource]) -> void:
	_sources = sources


func next_command() -> TankCommand:
	var result: TankCommand = TankCommand.new()
	# All are asked: a shot tapped on one of them must not wait there.
	for source: CommandSource in _sources:
		var command: TankCommand = source.next_command()
		if result.direction == Direction.NONE:
			result.direction = command.direction
		result.fire = result.fire or command.fire
	return result
