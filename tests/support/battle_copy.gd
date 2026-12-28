extends RefCounted
## One of two copies of the game without its scene: what `Main` does with a `FriendGame`, and a record of every tick.

const BotSource: GDScript = preload("res://tests/support/bot_source.gd")

enum State { NOTHING, BATTLE, PAUSE, OUTCOME }

var game: FriendGame
var stages: Array[Stage] = []
var balance: Balance
var state: State = State.NOTHING
var stage_index: int = 0
var simulation: Simulation
var commands: BattleCommands
## Who plays here. Without one a bot does.
var human: CommandSource = null
## Hash after every tick of the whole game, and the commands of both in it.
var hashes: PackedInt64Array = []
var played: Array[String] = []
var wins: int = 0
var battles: int = 0

var _bot: CommandSource

var _carried: Array[PlayerProgress] = []


func _init(link: FriendLink, index: int, p_stages: Array[Stage], p_balance: Balance, game_seed: int = 77) -> void:
	stages = p_stages
	balance = p_balance
	game = FriendGame.new(link, index, RulesFingerprint.of(balance, [], stages), game_seed, Difficulty.Level.MEDIUM, 20, ["Anna", "Björn"][index])


## One tick of the engine.
func step(now_msec: int) -> void:
	game.poll(now_msec)
	match game.take_decision():
		FriendGame.Choice.NEW_GAME:
			_open(0, [])
		FriendGame.Choice.NEXT_STAGE:
			_open(stage_index + 1, simulation.progress(), simulation.base_lives)
		FriendGame.Choice.STAGE_AGAIN:
			_open(stage_index, _carried, simulation.base_lives)
		FriendGame.Choice.CONTINUE:
			game.begin_battle()
			state = State.BATTLE
	if state != State.BATTLE or game.step != FriendGame.Step.PLAYING:
		return
	match game.advance(human if human != null else _bot):
		FriendGame.Turn.WAIT:
			return
		FriendGame.Turn.PAUSE:
			game.begin_choice([FriendGame.Choice.CONTINUE, FriendGame.Choice.NEW_GAME], commands.state_hash())
			state = State.PAUSE
			return
	played.append(" ".join(game.sources.map(func(source: GivenSource) -> String:
		return "%d%s" % [source.command.direction, "!" if source.command.fire else ""])))
	simulation.tick(commands.next_commands())
	hashes.append(commands.state_hash())
	if game.needs_check():
		game.add_check(hashes[-1])
	if simulation.state != Simulation.State.PLAYING:
		game.begin_choice([after_outcome()], hashes[-1])
		state = State.OUTCOME


## The only thing to choose besides leaving.
func after_outcome() -> FriendGame.Choice:
	var goes_on: bool = simulation.state == Simulation.State.WON and stage_index + 1 < stages.size()
	if simulation.state == Simulation.State.BASE_LOST:
		return FriendGame.Choice.STAGE_AGAIN
	return FriendGame.Choice.NEXT_STAGE if goes_on else FriendGame.Choice.NEW_GAME


func _open(index: int, carried: Array[PlayerProgress], base_lives: int = 0) -> void:
	_carried = carried
	battles += 1
	stage_index = index
	game.begin_battle()
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.seed = game.next_battle_seed()
	var bonuses: RandomNumberGenerator = RandomNumberGenerator.new()
	bonuses.seed = generator.seed + 1
	simulation = Simulation.new(stages[index], balance, bonuses, 2, carried, base_lives)
	commands = BattleCommands.new(simulation, [game.sources[0], game.sources[1]], balance.enemy_behavior, generator)
	_bot = BotSource.new(simulation, game.player_index)
	state = State.BATTLE
