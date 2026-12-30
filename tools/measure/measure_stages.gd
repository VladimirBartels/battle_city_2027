extends SceneTree
## Plays battles without a picture and faster than real time, and prints one line for each. Started by
## tools/measure_stages.sh, which adds them up.
##
## Options after `--`: --stages=<first>-<last> (default all), --level=<easy, medium, hard or expert> (default
## medium), --seeds=<battles per stage and kind of game>, --part=<number>/<count> to play only a part of the battles.
##
## Line: battle <stage> <alone or partner> <seed> <won, base, lives or limit> <lives lost by all players> <ticks>

const BotSource: GDScript = preload("res://tests/support/bot_source.gd")
## Of the battle. No battle takes this long unless nobody can get at the last enemies.
const LIMIT_TICKS: int = 60 * 600


func _initialize() -> void:
	var campaign: Campaign = load("res://game/data/campaign.tres")
	var level: Difficulty.Level = Difficulty.Level.MEDIUM
	var first: int = 1
	var last: int = campaign.stage_paths.size()
	var seeds: int = 1
	var part: int = 1
	var parts: int = 1
	for argument: String in OS.get_cmdline_user_args():
		var value: String = argument.get_slice("=", 1)
		if argument.begins_with("--stages="):
			first = maxi(1, value.get_slice("-", 0).to_int())
			last = mini(last, value.get_slice("-", value.get_slice_count("-") - 1).to_int())
		elif argument.begins_with("--level=") and Difficulty.TITLES.values().has(value.capitalize()):
			level = Difficulty.TITLES.find_key(value.capitalize())
		elif argument.begins_with("--seeds="):
			seeds = value.to_int()
		elif argument.begins_with("--part="):
			part = value.get_slice("/", 0).to_int()
			parts = value.get_slice("/", 1).to_int()
		else:
			printerr("Unknown option: ", argument)
			quit(1)
			return
	var difficulty: Difficulty = load("res://game/data/difficulty_%s.tres" % Difficulty.TITLES[level].to_lower())
	var balance: Balance = difficulty.make_balance(load("res://game/data/balance.tres") as Balance)
	var number: int = 0
	for battle_seed: int in range(1, seeds + 1):
		for index: int in range(first - 1, last):
			for has_partner: bool in [false, true]:
				number += 1
				# Whole stages would make the parts unequal: a hard stage takes longer.
				if number % parts == part - 1:
					var stage: Stage = load(campaign.stage_paths[index])
					var kind: String = "partner" if has_partner else "alone"
					print("battle %d %s %d %s" % [index + 1, kind, battle_seed, _play(stage, balance, battle_seed, has_partner)])
	quit()


## Everybody starts afresh, as on stage 1. The bot plays the human.
func _play(stage: Stage, balance: Balance, battle_seed: int, has_partner: bool) -> String:
	var simulation: Simulation = Simulation.new(stage, balance, _generator(battle_seed, 0), 2 if has_partner else 1)
	var sources: Array[CommandSource] = [BotSource.new(simulation, 0)]
	if has_partner:
		sources.append(PartnerSource.new(simulation, 1, balance.partner_behavior, _generator(battle_seed, 1)))
	var commands: BattleCommands = BattleCommands.new(simulation, sources, balance.enemy_behavior, _generator(battle_seed, 2))
	var ticks: int = 0
	var lost: int = 0
	while simulation.state == Simulation.State.PLAYING and ticks < LIMIT_TICKS:
		simulation.tick(commands.next_commands())
		ticks += 1
		for event: GameEvent in simulation.events:
			if event.type == GameEvent.Type.TANK_DESTROYED and event.team == Tank.Team.PLAYER:
				lost += 1
	var outcome: String = "limit"
	if simulation.state == Simulation.State.WON:
		outcome = "won"
	elif simulation.state != Simulation.State.PLAYING:
		# Without players the base falls as well.
		outcome = "lives" if simulation.are_all_out() else "base"
	return "%s %d %d" % [outcome, lost, ticks]


## A generator of its own for each purpose, as in the game.
func _generator(battle_seed: int, purpose: int) -> RandomNumberGenerator:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.seed = battle_seed * 10 + purpose
	return generator
