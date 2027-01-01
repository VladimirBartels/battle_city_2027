extends "res://tests/support/core_test.gd"
## Which sound follows which event or state. Sounds are compared by file name, without prefix and variant.

const BotSource: GDScript = preload("res://tests/support/bot_source.gd")
const SOUNDS: String = "res://game/assets/audio/sound_set.tres"
const FAR: Vector2i = Vector2i(0, 20) * HALF

var audio: GameAudio


func test_start_of_battle() -> void:
	start(FAR, Direction.UP, 0, 2)
	_open()
	check_eq(_heard(), [], "nothing for the first tanks of both players")
	check_eq(_music(), "stage_start", "intro")
	_close()


func test_victory_and_defeat_come_later() -> void:
	for case: Array in [
		[Simulation.State.WON, 30, "victory"], [Simulation.State.GAME_OVER, 72, "defeat"], [Simulation.State.BASE_LOST, 72, "base_lost"],
	]:
		balance.enemy_limit = 0
		start(FAR, Direction.UP)
		_open()
		if case[0] == Simulation.State.WON:
			send_no_more()
		else:
			simulation.base_lives = 1 if case[0] == Simulation.State.GAME_OVER else 2
			simulation.field.base_alive = false
		_step()
		check_eq(simulation.state, case[0], "outcome")
		for tick: int in case[1] - 1:
			_step()
		check_eq(_music(), "stage_start", "not yet: %s" % case[2])
		_step()
		check_eq(_music(), case[2], "after its delay")
		_close()


func test_victory_of_the_whole_game() -> void:
	balance.enemy_limit = 0
	for is_won: bool in [true, false]:
		start(FAR, Direction.UP)
		_open()
		audio.show_simulation(simulation, make_generator(), true)
		if is_won:
			send_no_more()
		else:
			simulation.field.base_alive = false
			_steps(72)
			check_eq([_music(), _fireworks().playing], ["stage_start", false], "not yet")
		_step()
		check_eq(_music(), "campaign_won" if is_won else "defeat", "at once, or a defeat after its delay")
		check_eq(_fireworks().playing, is_won, "fireworks start in the same tick, and only for the victory")
		for tick: int in 120:
			_step()
			check_eq(_music(), "campaign_won" if is_won else "defeat", "nothing after it")
		# Out of the window, to the menu or into a new game.
		if is_won:
			audio.show_menu()
			check_eq([_music(), _fireworks().playing], ["menu", false], "gone")
		start(FAR, Direction.UP)
		audio.show_simulation(simulation, make_generator())
		send_no_more()
		_steps(31)
		check_eq([_music(), _fireworks().playing], ["victory", false], "a stage before the last one")
		_close()


## Music and fireworks wait together, and a skip ends only the fireworks, without a click.
func test_fireworks_of_the_ceremony() -> void:
	balance.enemy_limit = 0
	for by_skip: bool in [false, true]:
		start(FAR, Direction.UP)
		_open()
		audio.show_simulation(simulation, make_generator(), true)
		send_no_more()
		_step()
		check_eq([_name_of(_fireworks().stream), _fireworks().volume_linear], ["ceremony_fireworks", 1.0], "file and volume")
		audio.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		_check_paused(true, "without focus")
		check(_fireworks().stream_paused, "the fireworks as well")
		audio.plays_without_focus = true
		check(not _fireworks().stream_paused, "with a friend they go on")
		audio.plays_without_focus = false
		audio.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		check(not _fireworks().stream_paused, "with focus")
		if by_skip:
			audio.fade_out_fireworks()
			_step()
			check(_fireworks().playing and _fireworks().volume_linear > 0.8, "fades out: %s" % _fireworks().volume_linear)
			_steps(12)
			check(not _fireworks().playing, "and ends")
			check_eq(_music(), "campaign_won", "the melody goes on")
			start(FAR, Direction.UP)
			audio.show_simulation(simulation, make_generator(), true)
			send_no_more()
			_step()
			check_eq([_fireworks().playing, _fireworks().volume_linear], [true, 1.0], "as loud as before in the next ceremony")
		start(FAR, Direction.UP)
		audio.show_simulation(simulation, make_generator())
		_steps(3)
		check(not _fireworks().playing, "gone in a new battle")
		_close()


## By the first and by the second player: a human, the computer or a friend, the sound does not know.
func test_life_taken() -> void:
	balance.enemy_limit = 0
	for index: int in 2:
		start(FAR, Direction.UP, 0, 2)
		_open()
		var player: Player = simulation.players[index]
		player.lives = 1
		simulation.call("_destroy", player.tank)
		_steps(balance.take_life_delay + 1)
		check_eq(_heard(), [], "out")
		_tick({Simulation.waiting_id(index): TankCommand.new(Direction.NONE, true)})
		check_eq(_heard(), ["life_taken"], "player %d" % index)
		_close()


func test_tank_spawned() -> void:
	balance.enemy_limit = 1
	var tank: Tank = start(FAR, Direction.UP)
	_open()
	_step()
	check_eq(_heard(), ["enemy_spawn"], "enemy")
	balance.enemy_limit = 0
	aim_at(tank)
	_step()
	check_eq(_heard(), ["explosion_player"], "the player's tank is destroyed")
	for tick: int in balance.respawn_delay:
		_step()
	check_eq(_heard(), ["player_spawn"], "the next tank of the player")
	_close()


func test_player_shot_by_stars() -> void:
	for stars: int in 4:
		start(FAR, Direction.UP, stars)
		_open()
		_step([0])
		check_eq(_heard(), ["shot_player" if stars == 0 else "shot_player_fast"], "%d stars" % stars)
		check(absf(_started()[0].pitch_scale - 1.0) <= 0.03, "pitch")
		_close()


## The star counts for the next shot, although both happen in the same tick.
func test_shot_in_tick_of_star() -> void:
	var tank: Tank = start(FAR, Direction.UP)
	_open()
	simulation.bonuses = [Bonus.new(0, Bonus.Type.STAR, tank.position)]
	_step([0])
	check_eq(_heard(), ["bonus_star", "bonus_taken", "shot_player"], "a slow bullet was fired")
	_close()


func test_players_do_not_cut_off_each_other() -> void:
	start(FAR, Direction.UP, 0, 2)
	_open()
	_step([0, 1])
	check_eq(_heard(), ["shot_player", "shot_player"], "both shots")
	_close()


func test_enemy_shot() -> void:
	for type: int in 4:
		start(FAR, Direction.UP)
		add_enemy(Vector2i(10, 10) * HALF, Direction.UP, type as Tank.EnemyType)
		_open()
		_step([1])
		check_eq(_heard(), ["shot_enemy"], "type %d" % type)
		var expected: float = 1.15 if type == Tank.EnemyType.RAPID_FIRE else 1.0
		check(absf(_started()[0].pitch_scale / expected - 1.0) <= 0.031, "pitch of type %d" % type)
		_close()


func test_hit_by_surface() -> void:
	put("B", 10, 10, 2, 2)
	put("S", 14, 10, 2, 2)
	start(FAR, Direction.UP)
	_open()
	for case: Array in [["hit_brick", Vector2i(9, 11)], ["hit_steel", Vector2i(13, 11)], ["hit_border", Vector2i(25, 2)]]:
		add_bullet(Tank.Team.PLAYER, case[1] * HALF, Direction.RIGHT)
		check_eq(_hear_hits(), [case[0]], "surface")
	add_bullet(Tank.Team.PLAYER, Vector2i(4, 2) * HALF, Direction.RIGHT)
	add_bullet(Tank.Team.ENEMY, Vector2i(8, 2) * HALF, Direction.LEFT)
	check_eq(_hear_hits(), ["hit_bullets"], "once for two bullets")
	add_bullet(Tank.Team.ENEMY, Vector2i(11, 25) * HALF, Direction.RIGHT)
	check_eq(_hear_hits(), ["explosion_base"], "no hit for the base")
	_close()


func test_hit_at_tank() -> void:
	var player: Tank = start(FAR, Direction.UP)
	var armored: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	var basic: Tank = add_enemy(Vector2i(16, 10) * HALF, Direction.UP)
	_open()
	aim_at(armored)
	_step()
	check_eq(_heard(), ["hit_armor"], "damaged")
	add_bullet(Tank.Team.ENEMY, armored.center() - Vector2i(HALF, 0), Direction.RIGHT)
	_step()
	check_eq(events_of(GameEvent.Type.BULLET_HIT).size(), 1, "a bullet of another enemy")
	check_eq(_heard(), [], "silent")
	aim_at(basic)
	_step()
	check_eq(_heard(), ["explosion_enemy"], "destroyed")
	player.protection_left = 1
	aim_at(player)
	_step()
	check_eq(_heard(), ["hit_protection"], "protected in the last tick")
	player.stars = 1
	aim_at(player)
	_step()
	check_eq(_heard(), ["hit_armor"], "a star is lost")
	_step([player.id])
	check_eq(_heard(), ["shot_player"], "the shots are slow again")
	simulation.bullets.clear()
	aim_at(player)
	_step()
	check_eq(_heard(), ["explosion_player"], "not protected any more")
	_close()


func test_bonus_sounds() -> void:
	for type: Bonus.Type in Bonus.Type.values():
		var player: Tank = start(FAR, Direction.UP)
		_open()
		simulation.bonuses = [Bonus.new(0, type, player.position)]
		_step()
		check_eq(_heard(), _sorted(["bonus_taken", "bonus_" + (Bonus.Type.find_key(type) as String).to_lower()]), "bonus")
		for tick: int in 20:
			_step()
			check_eq(_heard(), [], "nothing else in tick %d" % tick)
		_step()
		check_eq(_heard(), ["life_gained"] if type == Bonus.Type.TANK else [], "0.35 s later")
		_close()


## One sound for all kinds, and none of those of a gain. The hits of a grenade are heard as well.
func test_bonus_taken_by_enemy() -> void:
	for type: Bonus.Type in Bonus.Type.values():
		var player: Tank = start(FAR, Direction.UP, 1)
		var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
		_open()
		simulation.bonuses = [Bonus.new(0, type, enemy.position)]
		_step()
		check_eq(_heard(), ["bonus_lost", "hit_armor"] if type == Bonus.Type.GRENADE else ["bonus_lost"], "bonus %d" % type)
		var voice: AudioStreamPlayer = _find_started("bonus_lost")
		check_eq([voice.pitch_scale, voice.volume_db], [1.0, 0.0], "as it is in its file")
		if type == Bonus.Type.GRENADE:
			simulation.bonuses = [Bonus.new(1, type, enemy.position)]
			_step()
			check_eq(_heard(), ["bonus_lost", "explosion_player"], "the tank is destroyed")
			check_eq(player.hits_left, 0, "by the second one")
		for tick: int in 30:
			_step()
			check(not _heard().has("life_gained") and not _heard().has("explosion_enemy"), "no sound of a gain, tick %d" % tick)
		_close()


func test_shot_of_improved_enemy() -> void:
	start(FAR, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.RIGHT)
	_open()
	_step([enemy.id])
	check(absf(_find_started("shot_enemy").pitch_scale - 1.0) <= 0.03, "usual")
	simulation.bullets.clear()
	simulation.bonuses = [Bonus.new(0, Bonus.Type.STAR, enemy.position)]
	_step()
	_step([enemy.id])
	check(_find_started("shot_enemy").pitch_scale > 1.1, "fast bullets sound higher")
	_close()


## The engine is silent and a slide falls silent while the player cannot drive.
func test_player_stands_still() -> void:
	put("I", 0, 0, 26, 26)
	balance.players_clock_time = 100
	start(Vector2i(4, 10) * HALF, Direction.RIGHT)
	var enemy: Tank = add_enemy(Vector2i(10, 2) * HALF, Direction.UP)
	_open()
	for tick: int in 8:
		_drive(Direction.RIGHT)
	_step()
	check_eq(_heard(), ["ice_slide"], "slides")
	var voice: AudioStreamPlayer = _find_started("ice_slide")
	simulation.bonuses = [Bonus.new(0, Bonus.Type.CLOCK, enemy.position)]
	_step()
	_steps(8)
	check(not voice.playing, "the slide is not heard any more")
	check_eq([_engine("player_idle"), _engine("player_drive")], [0.0, 0.0], "no engine")
	while simulation.players_freeze_left > 61:
		_step()
		check_eq(_heard(), [], "silence")
	_step()
	check_eq(_heard(), ["freeze_end"], "it is about to end")
	while simulation.players_freeze_left > 0:
		_step()
	check_eq(_heard(), ["ice_slide"], "the slide goes on")
	_step()
	check(_engine("player_idle") > 0.0, "the engine as well")
	_close()


func test_bonus_spawned() -> void:
	start(FAR, Direction.UP)
	var carrier: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP, Tank.EnemyType.ARMORED)
	carrier.is_flashing = true
	_open()
	aim_at(carrier)
	_step()
	check_eq(_heard(), ["bonus_spawn", "hit_armor"], "bonus")
	_close()


## Every kind is heard, and what sounds the same only once.
func test_two_bonuses_in_one_tick() -> void:
	var player: Tank = start(FAR, Direction.UP)
	for index: int in 2:
		add_enemy(Vector2i(10 + index * 6, 10) * HALF, Direction.UP)
	_open()
	for types: Array in [[Bonus.Type.STAR, Bonus.Type.HELMET], [Bonus.Type.CLOCK, Bonus.Type.CLOCK]]:
		player.position = FAR
		simulation.bonuses = [Bonus.new(1000, types[0], FAR + Vector2i(HALF, 0)), Bonus.new(1001, types[1], FAR - Vector2i(HALF, 0))]
		_step()
		check(simulation.bonuses.is_empty(), "both are taken")
		check_eq(_heard(), ["bonus_helmet", "bonus_star", "bonus_taken"] if types[0] == Bonus.Type.STAR else ["bonus_clock", "bonus_taken"], "sounds")
		_steps(100)
	# A grenade and a life: both keep their delay.
	simulation.bonuses = [
		Bonus.new(1002, Bonus.Type.GRENADE, FAR + Vector2i(HALF, 0)), Bonus.new(1003, Bonus.Type.TANK, FAR - Vector2i(HALF, 0)),
	]
	_step()
	check_eq(_heard(), ["bonus_grenade", "bonus_taken", "bonus_tank", "explosion_enemy"], "grenade and life")
	check_eq((audio.get("_delayed") as Array).size(), 2, "the second explosion and the life are due later")
	_close()


func test_life_for_points_sounds_at_once() -> void:
	var player: Tank = start(FAR, Direction.UP)
	_open()
	simulation.players[0].score = balance.extra_life_score - balance.bonus_points
	simulation.bonuses = [Bonus.new(0, Bonus.Type.HELMET, player.position)]
	_step()
	check_eq(_heard(), ["bonus_helmet", "bonus_taken", "life_gained"], "no delay")
	_close()


func test_grenade() -> void:
	for count: int in [1, 2, 4]:
		var player: Tank = start(FAR, Direction.UP)
		for index: int in count:
			add_enemy(Vector2i(index * 4, 4) * HALF, Direction.UP)
		_open()
		simulation.bonuses = [Bonus.new(0, Bonus.Type.GRENADE, player.position)]
		_step()
		check_eq(_heard(), ["bonus_grenade", "bonus_taken", "explosion_enemy"], "%d enemies" % count)
		var first: AudioStream = _find_started("explosion_enemy").stream
		check_eq(_find_started("explosion_enemy").volume_db, 0.0, "the first is loud")
		for tick: int in 4:
			_step()
			check_eq(_heard(), [], "nothing in between")
		_step()
		check_eq(_heard(), ["explosion_enemy"] if count > 1 else [], "0.08 s later with %d enemies" % count)
		if count > 1:
			check(is_equal_approx(_started()[0].volume_db, -4.0), "quieter")
			check(_started()[0].stream != first, "another variant")
		for tick: int in 60:
			_step()
			check_eq(_heard(), [], "no third explosion")
		_close()


func test_two_enemies_destroyed_by_bullets() -> void:
	start(FAR, Direction.UP)
	for index: int in 3:
		aim_at(add_enemy(Vector2i(4 + index * 4, 4) * HALF, Direction.UP))
	_open()
	_step()
	check_eq(_heard(), ["explosion_enemy", "explosion_enemy"], "at once, at most two")
	_close()


func test_warnings() -> void:
	start(FAR, Direction.UP)
	_open()
	simulation.freeze_left = 100
	simulation.steel_wall_left = 200
	var heard: Dictionary[int, Array] = {}
	for tick: int in range(1, 220):
		_step()
		if not _heard().is_empty():
			heard[tick] = _heard()
	check_eq(heard, {
		20: ["wall_warning"], 40: ["freeze_end"], 80: ["wall_warning"], 140: ["wall_warning"],
	} as Dictionary[int, Array], "ticks")
	_close()


func test_warnings_before_the_wall_comes_back() -> void:
	start(FAR, Direction.UP)
	_open()
	simulation.open_wall_left = 200
	var heard: Array[int] = []
	for tick: int in range(1, 220):
		_step()
		if _heard() == ["wall_warning"]:
			heard.append(tick)
	check_eq(heard, [20, 80, 140] as Array[int], "ticks")
	_close()


## The same bonus again starts the time anew: no warning in between, and none for the value itself.
func test_no_warning_when_time_starts_anew() -> void:
	balance.clock_time = 60
	balance.shovel_time = 180
	var player: Tank = start(FAR, Direction.UP)
	_open()
	for type: Bonus.Type in [Bonus.Type.CLOCK, Bonus.Type.SHOVEL]:
		simulation.freeze_left = 62
		simulation.steel_wall_left = 182
		_steps(2)
		check_eq(_heard(), ["freeze_end", "wall_warning"], "time runs down")
		simulation.freeze_left = 30
		simulation.steel_wall_left = 130
		_step()
		simulation.bonuses = [Bonus.new(0, type, player.position)]
		_step()
		check_eq(_heard(), _sorted(["bonus_taken", "bonus_" + (Bonus.Type.find_key(type) as String).to_lower()]), "taken")
	_close()


func test_no_warning_after_outcome() -> void:
	start(FAR, Direction.UP)
	_open()
	simulation.freeze_left = 62
	simulation.steel_wall_left = 62
	_step()
	simulation.field.base_alive = false
	_step()
	check_eq(_heard(), ["freeze_end", "wall_warning"], "in the last tick")
	for tick: int in 10:
		_step()
		check_eq(_heard(), [], "time stands still")
	_close()


func test_full_slide_sounds_to_its_end() -> void:
	put("I", 0, 0, 26, 20)
	start(Vector2i(4, 10) * HALF, Direction.RIGHT)
	_open()
	_drive(Direction.RIGHT)
	check_eq(_heard(), [], "driving on ice")
	_step()
	check_eq(_heard(), ["ice_slide"], "the slide starts")
	var voice: AudioStreamPlayer = _started()[0]
	while simulation.tanks[0].slide_left > 0:
		_step()
		check_eq(_heard(), [], "only once")
	for tick: int in 4:
		_step()
		check_eq(voice.volume_db, 0.0, "no fade after a full slide")
	_close()


func test_interrupted_slide_fades_out() -> void:
	for reason: String in ["command", "wall", "leaves ice", "destroyed"]:
		stage = make_stage()
		put("I", 0, 0, 6 if reason == "leaves ice" else 26, 20)
		if reason == "wall":
			put("S", 7, 10, 2, 2)
		start(Vector2i(4, 10) * HALF, Direction.RIGHT, 0, 2)
		_open()
		_drive(Direction.RIGHT)
		_step()
		check_eq(_heard(), ["ice_slide"], "the slide starts: " + reason)
		var voice: AudioStreamPlayer = _started()[0]
		_step()
		if reason == "command":
			_drive(Direction.LEFT)
		elif reason == "destroyed":
			aim_at(simulation.tanks[0])
			_step()
		else:
			while simulation.tanks[0].slide_left > 0:
				check_eq(voice.volume_db, 0.0, "loud during the slide")
				_step()
		check(voice.playing, "not cut off at once: " + reason)
		for tick: int in 3:
			_drive(Direction.LEFT)
		check(not voice.playing, "silent after 50 ms: " + reason)
		_close()


func test_no_sound_without_slide() -> void:
	start(Vector2i(4, 10) * HALF, Direction.RIGHT)
	_open()
	_drive(Direction.RIGHT)
	_step()
	check_eq(_heard(), [], "no ice")
	_close()


func test_slides_of_two_players() -> void:
	put("I", 0, 0, 26, 26)
	put("E", 12, 24, 2, 2)
	start(Vector2i(4, 10) * HALF, Direction.RIGHT, 0, 2)
	_open()
	_tick({0: TankCommand.new(Direction.RIGHT), 1: TankCommand.new(Direction.UP)})
	_tick({1: TankCommand.new(Direction.UP)})
	check_eq(_heard(), ["ice_slide"], "the first player slides")
	var first: AudioStreamPlayer = _started()[0]
	_step()
	check_eq(_heard(), ["ice_slide"], "the second one too")
	_tick({1: TankCommand.new(Direction.UP)})
	for tick: int in 3:
		_step()
	check(first.playing and first.volume_db == 0.0, "the first slide is not affected by the second")
	_close()


func test_player_engine() -> void:
	var tank: Tank = start(FAR, Direction.UP)
	_open()
	check_eq(_engine("player_idle"), 0.0, "silent before the first tick")
	_step()
	check(_engine("player_idle") > 0.0 and _engine("player_idle") < 1.0, "fades in")
	_steps(7)
	_check_engines({"player_idle": 1.0}, "standing")
	for engine: AudioStreamPlayer in _engine_players():
		check(engine.playing, "all loops run")
	for tick: int in 7:
		var before: Array[float] = [_engine("player_idle"), _engine("player_drive")]
		_drive(Direction.UP)
		check(_engine("player_idle") < before[0] and _engine("player_drive") > before[1], "crossfade in tick %d" % tick)
	_check_engines({"player_drive": 1.0}, "driving, after 0.12 s")
	_steps(7)
	_check_engines({"player_idle": 1.0}, "standing again")
	aim_at(tank)
	_step()
	check(_engine("player_idle") > 0.0, "not cut off")
	_steps(6)
	_check_engines({}, "no tank")
	_steps(balance.respawn_delay + 7)
	_check_engines({"player_idle": 1.0}, "a new tank")
	_close()


func test_engines_of_two_players() -> void:
	start(FAR, Direction.UP, 0, 2)
	_open()
	for tick: int in 8:
		_tick({1: TankCommand.new(Direction.UP)})
	var idle: Array = audio.get("_idle_engines")
	var drive_loops: Array = audio.get("_drive_engines")
	check_eq(_volumes(idle), [1.0, 0.0], "the first one stands")
	check_eq(_volumes(drive_loops), [0.0, 1.0], "the second one drives")
	aim_at(simulation.players[1].tank)
	_steps(8)
	check_eq(_volumes(idle), [1.0, 0.0], "the first one is still heard")
	check_eq(_volumes(drive_loops), [0.0, 0.0], "the second one is gone")
	_close()


## What an enemy takes does not delay the sounds of the players in the same tick.
func test_bonus_of_an_enemy_delays_nothing() -> void:
	for type: Bonus.Type in [Bonus.Type.TANK, Bonus.Type.GRENADE]:
		start(FAR, Direction.UP)
		var player: Player = simulation.players[0]
		player.tank.protection_left = 10
		player.score = balance.extra_life_score - 200
		var enemies: Array[Tank] = []
		for index: int in 3:
			enemies.append(add_enemy(Vector2i(4 + index * 4, 4) * HALF, Direction.UP))
		_open()
		for index: int in 2:
			aim_at(enemies[index])
			simulation.bullets.back().player = player
		simulation.bonuses = [Bonus.new(0, type, enemies[2].position)]
		_step()
		check(simulation.bonuses.is_empty() and player.score == balance.extra_life_score, "taken by the enemy, and a life for points")
		check_eq(_heard(), ["bonus_lost", "explosion_enemy", "explosion_enemy", "life_gained"], "all at once, bonus %d" % type)
		check_eq((audio.get("_delayed") as Array).size(), 0, "nothing is due later, bonus %d" % type)
		_close()


func test_tank_stopped_by_an_ally() -> void:
	put("I", 0, 0, 26, 24)
	balance.ally_stop_time = 30
	for index: int in 2:
		start(Vector2i(4, 10) * HALF, Direction.UP, 0, 2)
		simulation.players[1].tank.position = Vector2i(16, 10) * HALF
		_open()
		var tank: Tank = simulation.players[index].tank
		for tick: int in 8:
			_tick({tank.id: TankCommand.new(Direction.UP)})
		add_bullet(Tank.Team.PLAYER, tank.center() - Vector2i(HALF, 0), Direction.RIGHT)
		simulation.bullets[0].player = simulation.players[1 - index]
		_tick({tank.id: TankCommand.new(Direction.UP)})
		check_eq(_heard(), ["hit_steel"], "a clank for player %d" % index)
		for tick: int in 29:
			_tick({tank.id: TankCommand.new(Direction.UP)})
			check_eq(_heard(), [], "nothing more")
		var volumes: Array = [_volumes(audio.get("_idle_engines"))[index], _volumes(audio.get("_drive_engines"))[index]]
		check_eq(volumes, [0.0, 0.0], "its engine is silent")
		check_eq(_volumes(audio.get("_idle_engines"))[1 - index], 1.0, "the other one is heard")
		_steps(3)
		check(_volumes(audio.get("_drive_engines"))[index] + _volumes(audio.get("_idle_engines"))[index] > 0.0, "heard again")
		_close()


func test_enemy_engines_by_type_and_count() -> void:
	var names: Array[String] = ["enemy", "enemy_fast", "enemy", "enemy_armored"]
	for type: int in 4:
		start(FAR, Direction.UP)
		_open()
		for count: int in range(1, 5):
			add_enemy(Vector2i(count * 4, 4) * HALF, Direction.UP, type as Tank.EnemyType)
			_steps(8)
			var gain: float = db_to_linear([0.0, 2.0, 3.0, 3.0][count - 1])
			_check_engines({"player_idle": 1.0, names[type]: gain}, "%d of type %d" % [count, type])
		_close()


func test_mixed_enemy_engines() -> void:
	start(FAR, Direction.UP)
	_open()
	for type: int in 4:
		add_enemy(Vector2i(type * 4, 4) * HALF, Direction.UP, type as Tank.EnemyType)
	_steps(8)
	_check_engines({
		"player_idle": 1.0, "enemy": db_to_linear(2.0), "enemy_fast": 1.0, "enemy_armored": 1.0,
	}, "basic and rapid-fire share a loop")
	aim_at(simulation.tanks[2])
	_steps(8)
	_check_engines({"player_idle": 1.0, "enemy": db_to_linear(2.0), "enemy_armored": 1.0}, "the fast one is gone")
	simulation.freeze_left = 20
	_steps(8)
	_check_engines({"player_idle": 1.0}, "frozen")
	_steps(20)
	_check_engines({"player_idle": 1.0, "enemy": db_to_linear(2.0), "enemy_armored": 1.0}, "they drive again")
	_close()


func test_engines_stop_with_outcome() -> void:
	for victory: bool in [true, false]:
		start(FAR, Direction.UP)
		if not victory:
			add_enemy(Vector2i(10, 4) * HALF, Direction.UP)
		_open()
		_steps(8)
		if victory:
			send_no_more()
		else:
			simulation.field.base_alive = false
		_step()
		check(simulation.state != Simulation.State.PLAYING and _engine("player_idle") > 0.0, "fades out")
		_steps(6)
		_check_engines({}, "silent, victory %s" % victory)
		_close()


func test_restart_stops_everything() -> void:
	var player: Tank = start(FAR, Direction.UP)
	for index: int in 3:
		add_enemy(Vector2i(4 + index * 4, 4) * HALF, Direction.UP)
	_open()
	_steps(8)
	# The second explosion, the life and the defeat are still to come.
	simulation.bonuses = [Bonus.new(0, Bonus.Type.GRENADE, player.position)]
	_step()
	simulation.bonuses = [Bonus.new(1, Bonus.Type.TANK, player.position)]
	simulation.field.base_alive = false
	_step()
	check_eq((audio.get("_delayed") as Array).size(), 3, "delayed sounds")
	start(FAR, Direction.UP)
	audio.show_simulation(simulation, make_generator())
	check_eq(_busy(), 0, "no effect goes on")
	check_eq(_music(), "stage_start", "the intro")
	check(_engine("enemy") == 0.0, "no enemy is heard")
	for tick: int in 100:
		_step()
		check_eq(_heard(), [], "nothing from the battle before in tick %d" % tick)
		check_eq(_music(), "stage_start", "no defeat music")
	_close()


func test_focus_pauses_engines_and_music() -> void:
	start(FAR, Direction.UP)
	_open()
	for focus: Array in [
		[Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_IN],
		[Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN],
	]:
		_check_paused(false, "with focus")
		audio.notification(focus[0])
		_check_paused(true, "without focus")
		_step([0])
		check_eq(_heard(), ["shot_player"], "effects are still heard")
		audio.notification(focus[1])
		_check_paused(false, "focus is back")
		wait_for_hits()
	# What starts without focus waits as well.
	audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	start(FAR, Direction.UP)
	audio.show_simulation(simulation, make_generator())
	_check_paused(true, "restarted without focus")
	simulation.field.base_alive = false
	_steps(73)
	check_eq(_music(), "defeat", "defeat without focus")
	_check_paused(true, "defeat without focus")
	audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check_paused(false, "the music is heard now")
	_close()


func test_pause_holds_everything() -> void:
	start(FAR, Direction.UP)
	_open()
	_step([0])
	var shot: AudioStreamPlayer = _started()[0]
	audio.pause()
	_check_paused(true, "in a pause")
	check(shot.stream_paused, "the shot waits")
	check_eq(_interface(), "pause", "sound of the pause")
	# Focus comes and goes, the pause stays.
	audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check_paused(true, "focus is back")
	audio.resume()
	_check_paused(false, "after the pause")
	check(not shot.stream_paused and shot.playing, "the shot goes on")
	check_eq(_interface(), "resume", "sound of going on")
	# Without focus going on is not enough.
	audio.pause()
	audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	audio.resume()
	_check_paused(true, "without focus")
	audio.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check_paused(false, "with focus again")
	# A new battle out of a pause.
	audio.pause()
	start(FAR, Direction.UP)
	audio.show_simulation(simulation, make_generator())
	_check_paused(false, "restarted")
	_step([0])
	check(not _started()[0].stream_paused, "effects as well")
	_close()


func test_menu_theme() -> void:
	start(FAR, Direction.UP)
	_open()
	_step([0])
	audio.pause()
	audio.show_menu()
	check_eq(_music(), "menu", "theme")
	var music: AudioStreamPlayer = audio.get("_music")
	check(not music.stream_paused, "the pause is over")
	for player: AudioStreamPlayer in audio.find_children("*", "AudioStreamPlayer", true, false):
		check(player == music or not player.playing, "silent: " + player.name)
	audio.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(music.stream_paused, "without focus")
	audio.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(not music.stream_paused and music.playing, "with focus")
	start(FAR, Direction.UP)
	audio.show_simulation(simulation, make_generator())
	check_eq(_music(), "stage_start", "gone in a battle")
	_close()


func test_volumes() -> void:
	start(FAR, Direction.UP)
	_open()
	for case: Array in [[10, 0.0], [5, -10.0], [1, -33.2]]:
		audio.set_volumes(case[0], 10)
		for bus: String in ["SFX", "UI"]:
			var index: int = AudioServer.get_bus_index(bus)
			check(absf(AudioServer.get_bus_volume_db(index) - case[1]) < 0.05, "%s at %d" % [bus, case[0]])
			check(not AudioServer.is_bus_mute(index), "%s is heard at %d" % [bus, case[0]])
		check_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), 0.0, "music stays")
	audio.is_muted = true
	audio.set_volumes(0, 5)
	check_eq(_muted_buses(), ["Master", "SFX", "UI"], "no sounds")
	audio.set_volumes(5, 0)
	check_eq(_muted_buses(), ["Master", "Music"], "no music")
	audio.is_muted = false
	check_eq(_muted_buses(), ["Music"], "sound on again keeps the volumes")
	audio.set_volumes(10, 10)
	check_eq(_muted_buses(), [], "all is heard")
	_close()


func test_buses() -> void:
	start(FAR, Direction.UP)
	_open()
	for player: AudioStreamPlayer in audio.find_children("*", "AudioStreamPlayer", true, false):
		var expected: StringName = &"SFX"
		if player == audio.get("_music"):
			expected = &"Music"
		elif player == audio.get("_interface"):
			expected = &"UI"
		check_eq(player.bus, expected, "bus of " + player.name)
	for bus: String in ["Music", "SFX", "UI"]:
		check(AudioServer.get_bus_index(bus) > 0, "there is a bus " + bus)
	_close()


## Whole battles with chance as in the game: nothing piles up, and sound does not change the battle.
func test_many_battles_leave_nothing_and_stay_the_same() -> void:
	balance = load("res://game/data/balance.tres")
	stage = load("res://game/data/stages/stage_01.tres")
	var node_count: int = 0
	for battle: int in 2:
		var silent: Array = _play_battle(battle, false)
		var loud: Array = _play_battle(battle, true)
		check_eq(loud, silent, "battle %d is the same with sound" % battle)
		for tick: int in 300:
			_step()
		check_eq(_busy(), 0, "no voice is in use any more")
		check((audio.get("_delayed") as Array).is_empty(), "nothing is delayed")
		_check_engines({}, "after battle %d" % battle)
		if battle == 0:
			node_count = audio.find_children("*", "", true, false).size()
		check_eq(audio.find_children("*", "", true, false).size(), node_count, "players after battle %d" % battle)
	for restart: int in 50:
		simulation = Simulation.new(stage, balance, make_generator())
		audio.show_simulation(simulation, make_generator())
		for tick: int in 20:
			_step([0])
	check_eq(audio.find_children("*", "", true, false).size(), node_count, "players after many restarts")
	_close()


func _play_battle(battle: int, with_sound: bool) -> Array:
	simulation = Simulation.new(stage, balance, make_generator(battle + 100))
	if with_sound:
		if audio == null:
			_open()
		else:
			audio.show_simulation(simulation, make_generator())
	var commands: BattleCommands = BattleCommands.new(
		simulation, [BotSource.new(simulation)], balance.enemy_behavior, make_generator(battle)
	)
	var ticks: int = 0
	while simulation.state == Simulation.State.PLAYING and ticks < 20000:
		simulation.tick(commands.next_commands())
		ticks += 1
		if with_sound:
			audio.refresh()
			check(_busy() <= EffectVoices.COUNT, "voices")
	check(simulation.state != Simulation.State.PLAYING, "the battle ended")
	return [ticks, snapshot(simulation)]


func _open() -> void:
	audio = GameAudio.new()
	audio.sounds = load(SOUNDS)
	tree.root.add_child(audio)
	audio.show_simulation(simulation, make_generator())


func _close() -> void:
	audio.free()


## One tick in which the tanks with these ids fire.
func _step(shooters: Array[int] = []) -> void:
	shoot(shooters)
	audio.refresh()


func _steps(count: int) -> void:
	for tick: int in count:
		_step()


func _tick(commands: Dictionary[int, TankCommand]) -> void:
	simulation.tick(commands)
	audio.refresh()


func _drive(direction: int) -> void:
	_tick({0: TankCommand.new(direction)})


## Everything heard until all bullets are gone.
func _hear_hits() -> Array[String]:
	var result: Array[String] = []
	while not simulation.bullets.is_empty():
		_step()
		result.append_array(_heard())
	return result


## Voices that began in this tick.
func _started() -> Array[AudioStreamPlayer]:
	var voices: EffectVoices = audio.get("_effects")
	var result: Array[AudioStreamPlayer] = []
	for voice: AudioStreamPlayer in voices.get_children():
		if voice.get("sound") != null and voice.get("start_tick") == voices.get("_tick"):
			check(voice.playing, "a busy voice plays")
			result.append(voice)
	return result


## Sounds that began in this tick, in alphabetical order.
func _heard() -> Array[String]:
	var result: Array[String] = []
	for voice: AudioStreamPlayer in _started():
		result.append(_name_of(voice.stream))
	result.sort()
	return result


func _find_started(sound: String) -> AudioStreamPlayer:
	return _started().filter(func(voice: AudioStreamPlayer) -> bool: return _name_of(voice.stream) == sound)[0]


func _busy() -> int:
	var voices: EffectVoices = audio.get("_effects")
	return voices.get_children().filter(func(voice: Node) -> bool: return voice.get("sound") != null).size()


func _music() -> String:
	var music: AudioStreamPlayer = audio.get("_music")
	# A paused player does not count as playing.
	check(music.playing or music.stream_paused, "music plays")
	return _name_of(music.stream)


func _fireworks() -> AudioStreamPlayer:
	return audio.get("_fireworks")


func _interface() -> String:
	var player: AudioStreamPlayer = audio.get("_interface")
	check(player.playing and not player.stream_paused, "the interface is heard")
	return _name_of(player.stream)


func _muted_buses() -> Array:
	return range(AudioServer.bus_count).filter(AudioServer.is_bus_mute).map(AudioServer.get_bus_name)


func _engine_players() -> Array:
	return audio.call("_engines")


## Loudness of the only loop with this sound.
func _engine(sound: String) -> float:
	for engine: AudioStreamPlayer in _engine_players():
		if _name_of(engine.stream) == "engine_" + sound:
			return engine.volume_linear
	return -1.0


## Loops that are not listed must be silent.
func _check_engines(expected: Dictionary, title: String) -> void:
	for engine: AudioStreamPlayer in _engine_players():
		var gain: float = expected.get(_name_of(engine.stream).trim_prefix("engine_"), 0.0)
		check(absf(engine.volume_linear - gain) < 0.001, "%s: %s has %s" % [title, engine.stream.resource_path, engine.volume_linear])


func _volumes(engines: Array) -> Array:
	return engines.map(func(engine: AudioStreamPlayer) -> float: return snappedf(engine.volume_linear, 0.001))


func _check_paused(expected: bool, title: String) -> void:
	for player: AudioStreamPlayer in _engine_players() + [audio.get("_music")]:
		check_eq(player.stream_paused, expected, "%s: %s" % [title, player.stream.resource_path.get_file()])


static func _name_of(stream: AudioStream) -> String:
	return stream.resource_path.get_file().get_basename().trim_prefix("sfx_").trim_prefix("mus_").rstrip("_123")


static func _sorted(names: Array[String]) -> Array[String]:
	names.sort()
	return names
