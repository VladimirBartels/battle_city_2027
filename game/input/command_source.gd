@abstract
class_name CommandSource
extends RefCounted
## Источник команд для одного танка: человек, компьютер или сенсорный экран.


## Команда на очередной тик. Вызывается ровно один раз за тик.
@abstract func next_command() -> TankCommand
