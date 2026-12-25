class_name EngineLoop
extends AudioStreamPlayer
## An engine that runs all the time and is only turned up and down.

const FADE_SECONDS: float = 0.12

var _target: float = 0.0
var _gain: float = 0.0
## Change per tick.
var _step: float = 0.0


func _init(p_stream: AudioStream) -> void:
	stream = p_stream
	bus = &"SFX"
	volume_linear = 0.0


## Called once per tick with the gain the engine should have, 0 for silence. Reaches it after `FADE_SECONDS`.
func advance(target: float) -> void:
	if target != _target:
		_target = target
		_step = absf(_target - _gain) / GameAudio.to_ticks(FADE_SECONDS)
	if _gain != _target:
		_gain = move_toward(_gain, _target, _step)
		volume_linear = _gain
