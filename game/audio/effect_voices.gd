class_name EffectVoices
extends Node
## Plays effects on a fixed number of voices. A voice is busy for the length of its sound, counted in ticks: the choice
## of voices then does not depend on the audio device.

const COUNT: int = 16
## Sounds with variants also differ in pitch by up to this share.
const PITCH_SPREAD: float = 0.03
const FADE_SECONDS: float = 0.05

## For variants and pitch only.
var generator: RandomNumberGenerator

var _voices: Array[Voice] = []
var _tick: int = 0
## Index of the variant played last.
var _last_variants: Dictionary[SoundEffect, int] = {}


func _init() -> void:
	for index: int in COUNT:
		var voice: Voice = Voice.new()
		voice.bus = &"SFX"
		_voices.append(voice)
		add_child(voice)


## Called once per tick before anything is played in it.
func advance() -> void:
	_tick += 1
	for voice: Voice in _voices:
		if voice.fade_step > 0.0:
			voice.volume_linear = move_toward(voice.volume_linear, 0.0, voice.fade_step)
			if is_zero_approx(voice.volume_linear):
				voice.release()
		if _tick >= voice.end_tick:
			voice.sound = null


## With all allowed voices of a sound in use, the oldest of them starts anew. `source` tells the players apart.
func play(sound: SoundEffect, source: int = -1, pitch: float = 1.0, gain_db: float = 0.0) -> void:
	var voice: Voice = _find_voice(sound, source)
	if voice == null:
		return
	voice.release()
	voice.stream = _choose_variant(sound)
	if sound.variants.size() > 1:
		pitch *= generator.randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	voice.pitch_scale = pitch
	voice.volume_db = gain_db
	voice.sound = sound
	voice.source = source
	voice.start_tick = _tick
	voice.end_tick = _tick + ceili(voice.stream.get_length() / pitch * Engine.physics_ticks_per_second)
	voice.play()


func fade_out(sound: SoundEffect, source: int) -> void:
	for voice: Voice in _voices:
		if voice.sound == sound and voice.source == source:
			voice.fade_step = voice.volume_linear / GameAudio.to_ticks(FADE_SECONDS)


## Sounds that are playing wait and go on from the same place.
func set_paused(is_paused: bool) -> void:
	for voice: Voice in _voices:
		voice.stream_paused = is_paused


func stop() -> void:
	for voice: Voice in _voices:
		voice.release()


# null if the sound is not to be played.
func _find_voice(sound: SoundEffect, source: int) -> Voice:
	var same: Array[Voice] = _voices.filter(
		func(voice: Voice) -> bool: return voice.sound == sound and voice.source == source
	)
	if same.size() >= sound.limit:
		var oldest: Voice = _oldest(same)
		# The same sound twice in one tick would only cut off its own beginning.
		return oldest if oldest.start_tick < _tick else null
	for voice: Voice in _voices:
		if voice.sound == null:
			return voice
	var replaceable: Array[Voice] = _voices.filter(func(voice: Voice) -> bool: return not voice.sound.is_important)
	if replaceable.is_empty() and sound.is_important:
		replaceable = _voices
	return _oldest(replaceable)


# null for an empty list.
func _oldest(voices: Array[Voice]) -> Voice:
	var result: Voice = null
	for voice: Voice in voices:
		if result == null or voice.start_tick < result.start_tick:
			result = voice
	return result


func _choose_variant(sound: SoundEffect) -> AudioStream:
	var count: int = sound.variants.size()
	var index: int = 0
	if not _last_variants.has(sound):
		index = generator.randi_range(0, count - 1)
	elif count > 1:
		# Any step but a full circle leads to another variant.
		index = (_last_variants[sound] + generator.randi_range(1, count - 1)) % count
	_last_variants[sound] = index
	return sound.variants[index]


class Voice extends AudioStreamPlayer:
	## null while the voice is free.
	var sound: SoundEffect = null
	var source: int = -1
	var start_tick: int = 0
	var end_tick: int = 0
	## Change of the volume per tick, 0 without a fade.
	var fade_step: float = 0.0


	func release() -> void:
		stop()
		sound = null
		fade_step = 0.0
