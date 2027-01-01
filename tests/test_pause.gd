extends "res://tests/support/main_test.gd"
## A pause holds the battle and everything seen and heard of it, and goes on from the same place.

const CoreTest: GDScript = preload("res://tests/support/core_test.gd")


func test_pause_changes_nothing() -> void:
	await _open(false)
	await _wait_ticks(40)
	var simulation: Simulation = main.simulation
	# Something that turns, something that lasts and something that is due later.
	simulation.bonuses = [Bonus.new(0, Bonus.Type.HELMET, Vector2i(24, 24) * Field.HALF_TILE)]
	simulation.bullets.append(_bullet(simulation.tanks[0]))
	await _wait_ticks(4)
	# Taken by an enemy.
	simulation.players_freeze_left = 100
	simulation.open_wall_left = 100
	await _wait_ticks(1)
	var view: GameView = main.get_node("View")
	var audio: GameAudio = main.get_node("Audio")
	audio.call("_delay", 5.0, func() -> void: pass)
	var effects: Dictionary = view.get("_effects")
	check(not effects.is_empty(), "there is an effect")
	await _tap(KEY_P)
	# Motion between two ticks comes to its end first.
	var before: Array = _state()
	check(before[2].size() >= 2, "animations are compared")
	await tree.create_timer(0.5, true, false, true).timeout
	check_eq(_state(), before, "nothing has changed")
	main.set_physics_process(false)
	await _tap(KEY_P)
	check_eq(CoreTest.snapshot(simulation), before[0], "goes on from the same place")
	main.set_physics_process(true)
	await _wait_ticks(5)
	check(_state()[2] != before[2], "animations go on")
	check(CoreTest.snapshot(simulation) != before[0], "the battle as well")
	await _close()


## A pause while the model of a destroyed enemy shrinks in the reserve, then the ways out of it.
func test_reserve_in_pause_new_game_and_menu() -> void:
	await _open(false)
	await _wait_ticks(5)
	main.simulation.tanks.remove_at(1)
	await _wait_ticks(3)
	await _tap(KEY_P)
	var left: Dictionary = _reserve_ticks()
	check(left.has(0) and left[0] < left[1], "the first model shrinks")
	await tree.create_timer(0.5, true, false, true).timeout
	check_eq(_reserve_ticks(), left, "it stands still in a pause")
	await _tap(KEY_P)
	await _wait_ticks(60)
	check_eq(_reserve_models(), range(1, Stage.ENEMY_COUNT), "gone after the pause")
	main.call("_start_game")
	check_eq(_reserve_models().size(), Stage.ENEMY_COUNT, "all are back in a new game")
	_skip_opening()
	await _wait_ticks(3)
	main.simulation.tanks = main.simulation.tanks.filter(func(tank: Tank) -> bool: return tank.team == Tank.Team.PLAYER)
	await _wait_ticks(3)
	main.call("_pause")
	main.call("_show_menu")
	check_eq(_reserve_models().size(), Stage.ENEMY_COUNT, "all in the menu")
	check_eq(_reserve_ticks().values().min(), _reserve_ticks().values().max(), "none of them shrinks")
	await _close()


## Shaders have no other clock than this one: the flashing of an enemy stops with it.
func test_time_of_shaders_stops() -> void:
	await _open()
	check_eq(Engine.time_scale, 1.0, "battle")
	await _tap(KEY_P)
	check_eq(Engine.time_scale, 0.0, "pause")
	await _tap(KEY_P)
	check_eq(Engine.time_scale, 1.0, "goes on")
	await _tap(KEY_P)
	await _close()
	check_eq(Engine.time_scale, 1.0, "the scene is gone")


## With the ticks and frames of the real game.
func test_tracks_stand_still() -> void:
	await _open()
	_press(KEY_W)
	await _wait_ticks(20)
	await _tap(KEY_P)
	var tank: Tank = main.simulation.tanks[0]
	var driven: int = main.simulation.players[0].spawn.y - tank.position.y
	check(driven > 5 * tank.speed, "it has driven")
	var model: Node3D = (main.get_node("View").get("_tanks") as Dictionary)[tank.id]
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	for frame: int in 10:
		await tree.process_frame
		var shift: float = mesh.get_instance_shader_parameter(TankTracks.PARAMETER)
		check(is_equal_approx(shift, fposmod(float(driven) / Field.TILE, TankTracks.WRAP)), "%f after %d units, frame %d" % [shift, driven, frame])
	_press(KEY_W, false)
	await _close()


## The same commands with and without pauses give the same battle.
func test_battle_with_pauses_is_the_same() -> void:
	await _open(false)
	main.set_physics_process(false)
	var again: Simulation = Simulation.new(
		load(main.campaign.stage_paths[0]) as Stage, main.balance, CoreTest.make_generator(main.battle_seed + 1)
	)
	var commands: BattleCommands = BattleCommands.new(
		again, [KeyboardSource.new()] as Array[CommandSource], main.balance.enemy_behavior,
		CoreTest.make_generator(main.battle_seed)
	)
	for tick: int in 300:
		if tick % 50 == 20:
			main.call("_pause")
			for count: int in 10:
				main.call("_physics_process", 0.0)
			main.call("_resume")
		main.call("_physics_process", 0.0)
		again.tick(commands.next_commands())
	check_eq(CoreTest.snapshot(main.simulation), CoreTest.snapshot(again), "the same battle")
	await _close()


func test_sounds_wait() -> void:
	await _open()
	_press(KEY_SPACE)
	await _wait_for_input()
	_press(KEY_SPACE, false)
	var audio: GameAudio = main.get_node("Audio")
	await _tap(KEY_ESCAPE)
	var interface: AudioStreamPlayer = audio.get("_interface")
	check(interface.playing and interface.stream == audio.sounds.pause, "sound of the pause")
	check((audio.get("_music") as AudioStreamPlayer).stream_paused, "music waits")
	await _tap(KEY_ESCAPE)
	check(interface.playing and interface.stream == audio.sounds.resume, "sound of going on")
	check(not (audio.get("_music") as AudioStreamPlayer).stream_paused, "music goes on")
	await _close()


## Ticks left for every model of the reserve.
func _reserve_ticks() -> Dictionary:
	return (((main.get_node("View") as GameView).get("_reserve") as EnemyReserve).get("_ticks_left") as Dictionary).duplicate()


## The battle, the effects with their time left, the animations, the voices and the delayed sounds.
func _state() -> Array:
	var view: GameView = main.get_node("View")
	var audio: GameAudio = main.get_node("Audio")
	var animations: Array[float] = []
	for player: AnimationPlayer in view.find_children("*", "AnimationPlayer", true, false):
		if player.is_playing():
			animations.append(player.current_animation_position)
	return [
		CoreTest.snapshot(main.simulation), (view.get("_effects") as Dictionary).values(), animations,
		(audio.get("_effects") as EffectVoices).get("_tick"),
		(audio.get("_delayed") as Array).map(func(delayed: RefCounted) -> int: return delayed.get("ticks_left")),
	]


func _bullet(target: Tank) -> Bullet:
	var bullet: Bullet = Bullet.new()
	bullet.owner_id = -1
	bullet.team = Tank.Team.ENEMY
	bullet.position = target.center()
	bullet.direction = Direction.UP
	bullet.speed = Field.CELL
	return bullet
