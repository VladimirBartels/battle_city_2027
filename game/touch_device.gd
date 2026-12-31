class_name TouchDevice
extends RefCounted
## The only place that decides whether the game is played on a touch screen.

const OPTION: String = "--touch"

## On an iPhone or iPad, and on a computer with `-- --touch`. Tests set it before they open a scene.
static var is_present: bool = OS.has_feature("mobile") or is_imitated()


## The mouse is a finger then, see `Main`.
static func is_imitated() -> bool:
	return OS.get_cmdline_user_args().has(OPTION)
