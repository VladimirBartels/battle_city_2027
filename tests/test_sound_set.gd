extends "res://tests/support/base_test.gd"
## Contents of the sound set: a missing sound would show up only in the middle of a battle.

const FOLDER: String = "res://game/assets/audio/"
const ENGINES: Array[String] = [
	"engine_player_idle", "engine_player_drive", "engine_enemy", "engine_enemy_fast", "engine_enemy_armored",
]
const INTERFACE: Array[String] = ["pause", "resume"]
const CEREMONY: Array[String] = ["ceremony_fireworks"]
const LIMITS: Dictionary[String, int] = {"hit_brick": 3, "hit_steel": 2, "shot_enemy": 2, "explosion_enemy": 2}
const NOT_IMPORTANT: Array[String] = [
	"player_spawn", "enemy_spawn", "ice_slide", "explosion_enemy", "shot_enemy", "hit_brick", "hit_steel", "hit_border",
	"hit_bullets", "hit_armor", "hit_protection",
]

var sounds: SoundSet = load(FOLDER + "sound_set.tres")


func test_every_file_is_in_its_place() -> void:
	var used: Array[String] = []
	for field: String in _fields():
		var value: Variant = sounds.get(field)
		if value is SoundEffect:
			var variants: Array[AudioStream] = (value as SoundEffect).variants
			check(not variants.is_empty(), field + " has no sound")
			for index: int in variants.size():
				var suffix: String = "_%d" % (index + 1) if variants.size() > 1 else ""
				check_eq(variants[index].resource_path, FOLDER + "sfx_%s%s.wav" % [field, suffix], field)
				used.append(variants[index].resource_path.get_file())
		elif value is AudioStream:
			var prefix: String = "sfx_" if (ENGINES + INTERFACE + CEREMONY).has(field) else "mus_"
			check_eq((value as AudioStream).resource_path, FOLDER + prefix + field + ".wav", field)
			used.append((value as AudioStream).resource_path.get_file())
		else:
			check(false, field + " is not set")
	used.sort()
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".wav"):
			files.append(file)
	files.sort()
	check_eq(used, files, "every file is used once")


func test_limits_and_important_sounds() -> void:
	for field: String in _fields():
		var effect: SoundEffect = sounds.get(field) as SoundEffect
		if effect != null:
			check_eq(effect.limit, LIMITS.get(field, 1), "limit of " + field)
			check_eq(effect.is_important, not NOT_IMPORTANT.has(field), "importance of " + field)


func test_bonus_and_engine_by_type() -> void:
	for type: Bonus.Type in Bonus.Type.values():
		var name: String = (Bonus.Type.find_key(type) as String).to_lower()
		check_eq(sounds.bonus(type).variants[0].resource_path, FOLDER + "sfx_bonus_%s.wav" % name, name)
	var engines: Array[AudioStream] = [
		sounds.engine_enemy, sounds.engine_enemy_fast, sounds.engine_enemy, sounds.engine_enemy_armored,
	]
	for type: int in 4:
		check_eq(sounds.enemy_engine(type as Tank.EnemyType), engines[type], "engine %d" % type)


## Rendered without a player: two and a half rounds must neither stop nor fall silent.
func test_only_engines_and_menu_theme_repeat() -> void:
	for field: String in _fields():
		var value: Variant = sounds.get(field)
		var streams: Array = (value as SoundEffect).variants if value is SoundEffect else [value]
		for stream: AudioStreamWAV in streams:
			var is_loop: bool = ENGINES.has(field) or field == "menu"
			check_eq(
				stream.loop_mode, AudioStreamWAV.LOOP_FORWARD if is_loop else AudioStreamWAV.LOOP_DISABLED, "loop of " + field
			)
			if not is_loop:
				continue
			check_eq(stream.loop_begin, 0, "the loop of %s begins with the file" % field)
			var playback: AudioStreamPlayback = stream.instantiate_playback()
			playback.start()
			var block: int = 2205
			for step: int in ceili(stream.get_length() * 2.5 * stream.mix_rate / block):
				var peak: float = 0.0
				for frame: Vector2 in playback.mix_audio(1.0, block):
					peak = maxf(peak, absf(frame.x))
				check(peak > 0.003, "%s is silent in block %d" % [field, step])
			check(playback.is_playing(), field + " goes on")


func _fields() -> Array[String]:
	var result: Array[String] = []
	for property: Dictionary in sounds.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result.append(property["name"])
	return result
