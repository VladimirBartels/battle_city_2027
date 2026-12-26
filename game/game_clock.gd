class_name GameClock
extends RefCounted
## The clock for everything that is due after a real time, also while the game time stands still. Tests replace it by
## one that goes on with the frames: they run faster than real time.

## 0: the clock of the computer.
static var _frames_per_second: int = 0


static func msec() -> int:
	if _frames_per_second > 0:
		return Engine.get_process_frames() * 1000 / _frames_per_second
	return Time.get_ticks_msec()


## For a run with `--fixed-fps`, with the same number.
static func follow_frames(frames_per_second: int) -> void:
	_frames_per_second = frames_per_second
