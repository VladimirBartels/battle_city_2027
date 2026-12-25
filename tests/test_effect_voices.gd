extends "res://tests/support/core_test.gd"
## Choice of variants and voices.

var voices: EffectVoices


func test_variant_never_repeats() -> void:
	_open()
	for count: int in [2, 3]:
		var sound: SoundEffect = _make_sound(count, 1)
		var last: AudioStream = null
		var seen: Dictionary[AudioStream, int] = {}
		var pitches: Array[float] = []
		for step: int in 200:
			voices.advance()
			voices.play(sound)
			var voice: AudioStreamPlayer = _started()[0]
			check(voice.stream != last, "step %d of %d variants" % [step, count])
			last = voice.stream
			seen[last] = seen.get(last, 0) + 1
			pitches.append(voice.pitch_scale)
		check_eq(seen.size(), count, "all variants are used")
		check(seen.values().min() > 40, "about equally often: %s" % [seen.values()])
		check(pitches.min() >= 0.97 and pitches.min() < 0.98, "lowest pitch %s" % pitches.min())
		check(pitches.max() <= 1.03 and pitches.max() > 1.02, "highest pitch %s" % pitches.max())
	_close()


func test_single_sound_keeps_its_pitch() -> void:
	_open()
	var sound: SoundEffect = _make_sound(1, 1)
	for step: int in 5:
		voices.advance()
		voices.play(sound)
		check_eq(_started()[0].pitch_scale, 1.0, "pitch")
	_close()


func test_limit_restarts_oldest() -> void:
	_open()
	for limit: int in [1, 2, 3]:
		voices.stop()
		var sound: SoundEffect = _make_sound(1, limit)
		var order: Array[AudioStreamPlayer] = []
		for step: int in limit + 3:
			voices.advance()
			voices.play(sound)
			check_eq(_busy(sound), mini(step + 1, limit), "voices with a limit of %d" % limit)
			order.append(_started()[0])
			if step >= limit:
				check_eq(order[step], order[step - limit], "the oldest one is replaced")
	_close()


func test_limit_within_one_tick() -> void:
	_open()
	var sound: SoundEffect = _make_sound(3, 2)
	voices.advance()
	var pitches: Array = []
	for step: int in 5:
		voices.play(sound)
		if step == 1:
			pitches = _started().map(func(voice: AudioStreamPlayer) -> float: return voice.pitch_scale)
	check_eq(_started().size(), 2, "no more than the limit")
	check_eq(
		_started().map(func(voice: AudioStreamPlayer) -> float: return voice.pitch_scale), pitches, "the rest is not played"
	)
	_close()


func test_limit_is_separate_for_every_source() -> void:
	_open()
	var sound: SoundEffect = _make_sound(1, 1)
	voices.advance()
	voices.play(sound, 0)
	voices.play(sound, 1)
	check_eq(_busy(sound), 2, "two players")
	voices.advance()
	voices.play(sound, 1)
	check_eq(_busy(sound), 2, "still one each")
	_close()


func test_voice_is_free_after_its_sound() -> void:
	_open()
	var sound: SoundEffect = _make_sound(1, 1)
	voices.play(sound, -1, 2.0)
	var ticks: int = ceili(sound.variants[0].get_length() / 2.0 * 60)
	for tick: int in ticks - 1:
		voices.advance()
	check_eq(_busy(sound), 1, "until the last tick")
	voices.advance()
	check_eq(_busy(sound), 0, "a higher pitch is shorter")
	_close()


func test_important_sounds_come_first() -> void:
	_open()
	var plain: Array[SoundEffect] = []
	for index: int in EffectVoices.COUNT:
		plain.append(_make_sound(1, 1))
		voices.advance()
		voices.play(plain[index])
	check_eq(_busy(), EffectVoices.COUNT, "all voices are in use")
	var important: Array[SoundEffect] = []
	for index: int in EffectVoices.COUNT:
		important.append(_make_sound(1, 1, true))
		voices.advance()
		voices.play(important[index])
		check_eq(_busy(important[index]), 1, "important sound %d is played" % index)
		check_eq(_busy(plain[index]), 0, "instead of the oldest other one")
		check_eq(_busy(), EffectVoices.COUNT, "no more voices than allowed")
	voices.advance()
	voices.play(plain[0])
	check_eq(_started().size(), 0, "nothing takes a voice from an important sound")
	voices.play(_make_sound(1, 1, true))
	check_eq(_started().size(), 1, "except another important one")
	_close()


func test_new_sound_replaces_oldest_when_all_are_busy() -> void:
	_open()
	var first: SoundEffect = _make_sound(1, 1, true)
	voices.play(first)
	var plain: SoundEffect = _make_sound(1, EffectVoices.COUNT)
	for index: int in EffectVoices.COUNT - 1:
		voices.advance()
		voices.play(plain)
	voices.advance()
	voices.play(_make_sound(1, 1))
	check_eq(_started().size(), 1, "played")
	check_eq([_busy(first), _busy(plain)], [1, EffectVoices.COUNT - 2], "not instead of the important one")
	_close()


func test_fade_out() -> void:
	_open()
	var sound: SoundEffect = _make_sound(1, 1)
	voices.play(sound, 0)
	voices.play(sound, 1)
	var players: Array[AudioStreamPlayer] = _started()
	voices.fade_out(sound, 0)
	for step: int in 3:
		check_eq(_busy(sound), 2, "still heard in step %d" % step)
		voices.advance()
		check(absf(players[0].volume_linear - (2.0 - step) / 3.0) < 0.001, "volume in step %d" % step)
		check_eq(players[1].volume_db, 0.0, "the other player is not affected")
	check_eq(_busy(sound), 1, "over after 50 ms")
	check(not players[0].playing and players[1].playing, "stopped")
	voices.play(sound, 0)
	check_eq(_started()[0], players[0], "the same voice is used again")
	check_eq(players[0].volume_db, 0.0, "the next sound on this voice is loud again")
	for step: int in 3:
		voices.advance()
		check_eq(players[0].volume_db, 0.0, "and does not fade in step %d" % step)
	check_eq(_busy(sound), 2, "both are still heard")
	_close()


func _open() -> void:
	voices = EffectVoices.new()
	voices.generator = make_generator()
	tree.root.add_child(voices)


func _close() -> void:
	voices.free()


## A second of silence per variant.
func _make_sound(count: int, limit: int, is_important: bool = false) -> SoundEffect:
	var sound: SoundEffect = SoundEffect.new()
	for index: int in count:
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		stream.mix_rate = 8000
		var data: PackedByteArray = []
		data.resize(8000)
		stream.data = data
		sound.variants.append(stream)
	sound.limit = limit
	sound.is_important = is_important
	return sound


## Voices that began in this tick.
func _started() -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for voice: AudioStreamPlayer in voices.get_children():
		if voice.get("sound") != null and voice.get("start_tick") == voices.get("_tick"):
			result.append(voice)
	return result


## Voices in use, by one sound or by all.
func _busy(sound: SoundEffect = null) -> int:
	return voices.get_children().filter(func(voice: Node) -> bool:
		return voice.get("sound") != null and (sound == null or voice.get("sound") == sound)).size()
