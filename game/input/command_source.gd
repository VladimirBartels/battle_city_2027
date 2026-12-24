@abstract
class_name CommandSource
extends RefCounted
## Command source for one tank: a human, the computer or a touch screen.


## Command for the next tick. Called exactly once per tick.
@abstract func next_command() -> TankCommand
