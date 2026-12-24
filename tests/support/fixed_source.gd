extends CommandSource
## Always gives the same command.

var command: TankCommand = TankCommand.new()
var asked: int = 0


func next_command() -> TankCommand:
	asked += 1
	return command
