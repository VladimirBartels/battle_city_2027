class_name GivenSource
extends CommandSource
## Gives the command that was set last: for a player whose commands come from elsewhere, tick by tick.

var command: TankCommand = TankCommand.new()


func next_command() -> TankCommand:
	return command
