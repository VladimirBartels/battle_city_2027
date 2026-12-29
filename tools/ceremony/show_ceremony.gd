extends SceneTree
## The whole game with only its last stage, which is won a second after it begins, with sample scores. Started by
## tools/show_ceremony.sh.
##
## Options after `--`: --show=<solo, computer, you, draw or friend>. For the two copies of `friend` also
## --code-file=<path>, --join (otherwise it creates the game) and --relay=<address>.

const Main: GDScript = preload("res://game/main.gd")
## Score and stars of every player. In a game with a friend the first one has created it.
const SAMPLES: Dictionary[String, Array] = {
	"solo": [[123400, 3]],
	"computer": [[84300, 1], [97100, 3]],
	"you": [[131200, 3], [97100, 2]],
	"draw": [[100500, 2], [100500, 3]],
	"friend": [[118900, 2], [132600, 3]],
}
const NAMES: Array[String] = ["Anna", "Boris"]
## Of the battle, before it is won.
const BATTLE_TICKS: int = 60

var main: Main

var _players: Array = []
var _code_file: String = ""
var _joins: bool = false
var _battle: Simulation = null


func _initialize() -> void:
	var show: String = "solo"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--show="):
			show = argument.trim_prefix("--show=")
		elif argument.begins_with("--code-file="):
			_code_file = argument.trim_prefix("--code-file=")
		elif argument == "--join":
			_joins = true
	_players = SAMPLES[show]
	_start.call_deferred()


func _start() -> void:
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	var last_stage: String = main.campaign.stage_paths[-1]
	main.campaign = Campaign.new()
	main.campaign.stage_paths = [last_stage]
	if not _code_file.is_empty():
		# Not the name in the settings of the user.
		main.settings_path = _code_file + ("_join.cfg" if _joins else "_create.cfg")
		GameSettings.new(main.settings_path).tank_name = NAMES[int(_joins)]
	root.add_child(main)
	if _code_file.is_empty():
		(main.get_node("MainMenu") as MainMenu).play_chosen.emit(
			MainMenu.Mode.WITH_COMPUTER if _players.size() > 1 else MainMenu.Mode.ONE_PLAYER
		)
	else:
		main.call("_open_lobby")
		(main.get_node("FriendLobby/FriendMenu/Center/Plate/Items/" + ("Join" if _joins else "Create")) as Button).pressed.emit()


func _physics_process(_delta: float) -> bool:
	if main == null:
		return false
	if not _code_file.is_empty() and _battle == null:
		_find_each_other()
	if main.state == Main.State.OPENING and main.simulation != _battle:
		_battle = main.simulation
		_prepare()
	return false


# Before the first tick. In a game with a friend both copies do the same.
func _prepare() -> void:
	for index: int in mini(_players.size(), _battle.players.size()):
		_battle.players[index].score = _players[index][0]
		_battle.players[index].tank.stars = _players[index][1]
	(_battle.get("_waiting") as Array).clear()
	_battle.set("_victory_left", BATTLE_TICKS)
	main.set("_opening_left", 1)


# The code goes from one copy to the other through a file.
func _find_each_other() -> void:
	var lobby: FriendLobby = main.get_node("FriendLobby")
	if not _joins:
		var code: String = (lobby.get_node("FriendCode/Center/Plate/Items/Code") as Label).text
		if RoomCode.is_complete(code) and not FileAccess.file_exists(_code_file):
			FileAccess.open(_code_file, FileAccess.WRITE).store_string(code)
	elif lobby.get("_game") == null and FileAccess.file_exists(_code_file):
		var code: String = FileAccess.get_file_as_string(_code_file)
		if RoomCode.is_complete(code):
			(lobby.get_node("FriendJoin") as FriendJoin).join_chosen.emit(code)
