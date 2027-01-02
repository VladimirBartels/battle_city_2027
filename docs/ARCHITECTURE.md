# Architecture

## Technology
Godot 4.8 stable, the standard build without Mono, and typed GDScript. The Mobile renderer is designed for mobile GPUs and is the same on macOS and iOS (tried on an iPhone 17; speed, heat and battery are not measured yet). It is sufficient for a single light with a shadow. 3D is drawn with 4x MSAA.

## Layers
```
command sources -> core (simulation) -> events -> view / audio / ui
```
- **core**: rules, field, tanks, bullets, waves, score. Knows nothing about scene nodes, graphics, sound or the keyboard. Fixed step of 60 ticks per second, randomness through a seed. Tested without a window.
- **Command source**: gives a tank its direction and shot for each tick. Implementations: keyboard (one `KeyboardSource` per human at this computer, each with its own keys), the computer driving enemies, the computer as a partner, commands that come from a game with a friend (`GivenSource`), and a touch screen (`TouchSource`), later a gamepad. `CombinedSource` gives one human several devices: on a touch device the keyboard and the touch screen. A second player is only one more source: which source drives which player is decided in `_make_sources` of `game/main.gd` and nowhere else; `_human_source` beside it gives the source of the only human at this device, also for a game with a friend.
- **view, audio, ui**: read the state and events, never change the rules.

`Simulation.players` holds what outlives a tank: lives, score, the spawn point, the wait for a new tank. A respawned tank is a new `Tank` with a new id. `BattleCommands` collects the commands of a tick: from one source per player and from an `EnemySource` for every enemy.

`Simulation` is one battle on one stage. `Simulation.progress()` gives a `PlayerProgress` for every player (lives, score, stars), and the simulation of the next stage takes this list as `carried`, together with `Simulation.base_lives`. Nothing else goes from stage to stage. Without the list a battle starts afresh. Whoever is out when the stage is won gets `Balance.comeback_lives` in `progress()`. A player with 0 lives in the list would get no tank and stay out. When nobody has a life left, `Simulation` destroys the base itself, with the event `BASE_DESTROYED`, so there is only one way to lose. When the base falls with lives left, the battle ends with `State.BASE_LOST` and the event `STAGE_LOST` instead of `GAME_OVER`. The same stage then starts with fresh lives and no stars; only the score comes from the list the lost battle began with.

A player without a tank has no `Tank.id`, so `BattleCommands` gives its command under `Simulation.waiting_id(index)`. A new press of fire there takes a life of a partner (`can_take_life`).

Several players: `Simulation.enemy_limit()` depends on the number of players of the battle, also while one of them is out. `Tank.stopped_left` counts the ticks a player's tank stands still after the bullet of an ally. `Simulation.is_held` answers whether a tank ignores its commands, because of a clock (`is_frozen`) or of an ally, and both times run side by side. Stops are applied after all damage of the tick, so the order of bullets does not matter. A bullet knows its player, so one that outlived its tank does not stop the next tank of the same player.

An `EnemySource` reads the simulation and takes chance only from the generator it is given. The main scene creates a generator with a new seed for every battle (`battle_seed`), so a battle can be repeated from its seed and the player's commands. Bonuses have a generator of their own, given to `Simulation` and seeded with `battle_seed + 1`: a bonus that appears therefore does not change how enemies choose, only its effect does. The partner has one as well, seeded with `battle_seed + 3` (sound has `battle_seed + 2`). Enemies do not know where a bonus is: `EnemySource` never reads `Simulation.bonuses`. A frozen enemy is not asked for commands, so after the clock it goes on where it stopped. The source of a frozen or stopped player is asked and its command dropped, like that of a player without a tank, so held keys count again afterwards.

`PartnerSource` drives the tank of a player, of any index. It is a defender: its part of the field begins at `home_row`, and as long as another player has lives it takes goals only there. In every tick the first rule that applies gives the command:
1. Defense: it shoots a bullet that comes at it or steps aside, only sometimes and after its reaction time.
2. Giving way to another player who pushes against it or waits for the spawn point.
3. Attack on an enemy that has been in line for `aim_time`, with nothing in between and no ally in or near the line. Towards the base or its wall it shoots only when the enemy cannot leave the line in time.
4. Driving along the `RouteMap` to the cheapest goal: a place from which an enemy in its part or up to `border_range` above it can be shot, a bonus in its part, or else its guard post. It shoots brick out of its way, and steel with 3 stars, but never the wall around the base.

Enemies farther up are shot at when they come into line, but nobody drives after them. The guard post is the best of the places within `guard_range` of the base: between the base and the nearest known enemy, with a long view up and to the sides, away from the other player, that player's line of fire and spawn point, and not on ice. The posts are weighed anew when the time at a post is over, and then another one is taken, or when the danger has moved. At a post it turns towards the danger.

Water, steel and the wall of the base can cut its part in two, as on stage 10. `RouteMap` closes all rows above its part, so no way leads through the upper half, and only posts it can reach count (`RouteMap.region`, brick can be shot away). An enemy it cannot reach is no goal, but it may still shoot at it across the water. The region is worked out with every choice of a post, so a new tank or a gap in a wall counts at once. There is one exception: if a known enemy is on the other side of its part and no other player is within `danger_range` of it, the partner drives over once, without other goals on the way, and stays there. It takes about 3 seconds, `cross_time` at most, and the next change is possible after `cross_pause`.

It also leaves its part in two other cases. An enemy it has shot at near the border may be followed up to `border_range` above it, for `finish_time`. When no other player has lives left, the whole field is its part, and an enemy near the base (`danger_range`) comes before all others.

It knows an enemy only after `reaction_time` and remembers one that went into the forest for `memory_time`. A bonus nearer to another player is left alone for `bonus_patience`. This time runs for every bonus on its own. The partner does not know when a bonus will disappear. The numbers are the `PartnerBehavior` in `balance.tres`, some of them changed on the level Easy. `RouteMap` searches at most 60 places per tick, so a choice takes several ticks and none of them is long.

The steps of a tick in `Simulation.tick`: taking a life of the partner, commands and turns, movement, shots, bullets, hits (a hit on a flashing enemy creates the bonus after all hits), timers, taking bonuses with their effects (all players before all enemies, each effect at once), the time of old bonuses, respawning, arrival of an enemy, outcome. `Simulation.bonuses` is in order of creation. A flashing enemy that arrives sets `Bonus.time_left` to `Balance.old_bonus_time` for every bonus that was on the field before the tick and has no limit yet. A new bonus changes nothing about the others. Without enemies the battle goes on for `Balance.victory_delay` before it is won. A tank destroyed in a tick therefore takes nothing in it, and an effect lasts for its full number of ticks after the one it was taken in.

`Tank.order_index` is the place of an enemy in `Simulation.enemy_order`, the list of all enemies of the stage. An enemy added outside of the order has -1. `Simulation.remaining_order()` gives the places of all enemies still to be destroyed. Those yet to arrive are in the queue `_waiting`, the destroyed ones in `_destroyed`. A tank bonus taken by an enemy moves the last of `_destroyed` to the end of `_waiting`, so every enemy is always in one place only.

`Tank.stars` is the star level of players and enemies. For an enemy it starts at `EnemyStats.stars` and is no armor. Once an enemy has taken a star (`Tank.is_improved`), its shots follow the players' tables in `Balance` for that level, but no value gets worse than that of its type. `freeze_left` stops the enemies, `players_freeze_left` the players, `is_frozen` answers for any tank. Of `steel_wall_left` and `open_wall_left` at most one is running.

## Folders
```
project.godot
game/
  core/      rules and simulation
  input/     command sources
  audio/     event-driven playback
  view/      3D presentation, camera
  net/       a game with a friend: lockstep, messages, the way to the relay
  ui/        score during the battle, main menu, settings, a game with a friend, name of the stage, pause, outcome, ceremony
  data/      balance, levels of difficulty, maps and their order
  assets/    models, materials, vfx, environment, ui, audio, themes
tests/       automated tests
tools/       scripts to run, test and build; relay: the local relay; measure: battles of the bot; ceremony: a look at it; art, audio: asset generators
server/      the relay on the internet, not part of the app
build/       built apps, not in Git
docs/
```
Folders are created together with their first content.

## Conventions
- The origin is the top left corner of the field, columns run along +X, rows along +Z.
- A tile is 1 × 1 m. Y is up, models face −Z, the pivot is at the center of the bottom.
- A map is a Godot resource in text format, `game/data/stages/stage_01.tres`. Such resources are included in a build without extra export settings, plain `.txt` files are not.
- A level of difficulty is a `Difficulty` resource, `game/data/difficulty_easy.tres` and so on. It lists only the values that differ from `balance.tres`, by their names; that of Medium is empty. `make_balance` gives a full `Balance` that shares nothing with the base one. `Main` makes it for every new game and uses it for the simulation, the enemies and the partner until the next one. Nothing in `core` asks for the level.
- The order of the stages is the `Campaign` resource `game/data/campaign.tres`, a list of paths of any length. A new stage has to be added there: `tests/test_campaign.gd` compares the list with the files in `game/data/stages/`, in the order of their names. `Main` loads and checks all stages when the game starts.
- The map field `rows` has 26 rows of 26 characters, one per half tile (`B` brick, `S` steel, `W` water, `F` forest, `I` ice, `E` base, `.` empty). The base takes up a 2 × 2 block. Spawn points are in the same resource: the lists `enemy_spawns` and `player_spawns` hold the top left corner of the tank in half tiles (column, row). The field `enemies` is a string with the 20 enemies in order of appearance, one character each (`B` basic, `F` fast, `R` rapid-fire, `A` armored). The loader rejects a map with a wrong size or character, with a number of enemies other than 20, without exactly one 2 × 2 base, without enemy or player spawn points, or with a point that is off the field, blocked or overlapping another one. Forest and ice do not block a point.
- Coordinates in core are integers: a tile is 256 units, speeds are in units per tick. The result therefore does not depend on rounding. Smooth motion between ticks comes from Godot's built-in physics interpolation, and nodes move only in `_physics_process`.
- A core event is a `GameEvent` with a type from the list below. The events of the last tick are in `Simulation.events`. Types are added together with the mechanics.
- `*.import` and `*.uid` files from `game/` are committed, and so are `*.uid` files from `tests/`. `docs/` and `tools/` contain a `.gdignore` so that Godot does not import them.
- Files and variables use `snake_case`, classes use `PascalCase`.

## Assets
- Models are `.glb`, effects and music are `.wav` (music is compressed on import, there is no OGG encoder here). Names: `tank_player_0.glb`, `sfx_shot_player.wav`, `mus_stage_start.wav`.
- A visual theme in `game/assets/themes/` holds references to models, materials and the environment. `view` uses nothing else. It is a `VisualTheme` resource whose fields are scenes (a `.glb` works): terrain is drawn through MultiMesh (`ModelBatch`, the base class of `TerrainLayer`), and only meshes are taken from its scenes. The tank of a player has one scene per star level, in `player_tanks` for the first and in `player_2_tanks` for the second player, the armored tank one per number of hits left (the first is for the last hit, while the diorama models are named by hits taken). When the stars or hits change, `GameView` replaces the model without interrupting its motion. A flashing or frozen enemy keeps its model and gets an overlay material from the theme on all its meshes (in the diorama models that is the one mesh `Body`). The material itself keeps the rhythm of the flashing. A frozen enemy also gets the scene `frozen` around it. An enemy that is both keeps the flashing overlay, and the ice shows the other state. Frozen players look the same way. The scene `stopped` stands around a tank for as long as the bullet of an ally stops it, together with ice or protection if there are any. An enemy that has taken a star gets `enemy_star_materials` of the theme as `material_override` on all its meshes, again on every new model. The reserve keeps the materials of the scenes. An effect scene stands on the ground, starts by itself when it is added to the tree, and `view` removes it after the time set in the theme. The active theme is set on the `View` node in `game/main.tscn`: `game/assets/themes/diorama/diorama.tres`. The placeholder theme `game/assets/themes/placeholder/` stays complete as well. The diorama theme takes only the text with points from its folder, and the placeholder theme uses the overlay materials of the diorama.
- The tracks of a tank run by the instance uniform `track_shift` in the materials of its model: the distance driven forwards in tiles. `TankTracks` sets it on all meshes of the tank, in every frame, because physics interpolation smooths only positions. It is kept by `Tank.id`, so it goes on when the model is replaced, and begins again at 0 after `TankTracks.WRAP`, which must be a multiple of the distance after which the picture of the tracks repeats. Materials without the uniform ignore it. Everything that is not a tank of the battle stays at 0.
- `bullet_hit` shows an impact on brick, steel, the border, a tank and another bullet. The base and a tank destroyed in the same tick have an explosion instead.
- Warm-up: the first time a material is drawn costs a few frames while the graphics card's program is compiled. `GameView` therefore draws a bullet, an effect, protection, a bonus, ice, the sign of a stopped tank, both overlays on an enemy, the frozen one on a tank of each player, a red enemy, a player board with all its parts and the text with points once under the ground when a theme is first shown, and removes them with the first tick after they were drawn. In the menu, where nothing ticks, they stay until the battle starts. New kinds of materials belong in `_warm_up`. Terrain and the models of the enemies are not in it, because stage 1 behind the menu shows all of them: this must stay so, `tests/test_campaign.gd` checks the terrain and `tests/core/test_stages.gd` the enemies. `Performance.PIPELINE_COMPILATIONS_SURFACE` must not grow during a battle. The ceremony needs no warm-up of its own: it uses only kinds of materials that the battle has shown before, and its scene is part of `main.tscn`, so nothing is loaded at the moment of the victory. Measured with empty caches: no frame over 21 ms, and the number does not grow.
- The environment of a theme (light, sky, table, ground, stand) is a scene in field coordinates. `GameView` adds it, keeps it on a restart and replaces it when `show_simulation` is called with another theme. The camera belongs to `game/main.tscn`. `View` stays at the world origin, because the terrain shaders use world position.
- The enemy reserve is the scene `reserve` of the theme, in field coordinates: `Slots/Slot01` to `Slot20` are `Marker3D` nodes with the place, turn and scale of each model, in order of arrival. `EnemyReserve` draws the enemy models of the theme there, the armored one undamaged, with one `ModelBatch` (MultiMesh) per enemy type and without shadows. It compares its models with `Simulation.remaining_order()` in every tick, so it needs no events. A model that is no longer in the list shrinks for `reserve_shrink_seconds`, counted in ticks, and one that is in the list again grows back in the same time. Behind the menu all 20 are shown, as before a battle.
- The boards of the players are two scenes of the theme: `player_boards` holds the places `Board1` and `Board2` in field coordinates, `player_board` is one board with `Tank` (`Marker3D`), `Lives` (`Label3D`), `Stars/Star1` to `Star3` and `Out`. `PlayerBoards` puts one board in place for every entry of `Simulation.players`, so there is none behind the menu, and changes a board only when the lives or the stars of its player change. The tank is the model of the theme for that player and that number of stars. Without lives left `Out` is shown and the tank is gone. `base_board` of the theme is in field coordinates, `BaseBoard` shows one of `Flag1` to `Flag3` for every life of the base, and there is none behind the menu.
- The designer makes light and surroundings as separate scenes in `game/assets/environment/` and the interface theme in `game/assets/ui/`. The developer connects them.
- `GameEvent` describes the tank it is about (side, kind, stars) as it was at that moment, because the tank may be gone or changed by the end of the tick. `bullet_hit` lists the tanks the bullet touched and says whether one of them was protected, so an impact or a sound does not have to be guessed from places. `bonus_spawned` and `bonus_taken` carry the bonus. `tank_stopped` tells that the bullet of an ally stopped a tank.
- `tank_hit` means damage that the tank survived: a hit less for an armored enemy, a star less for a player. Then `stars` in the event is the new level. View, board and sound need nothing else, because they compare the state in every tick. A bullet that stops at a tank without harm gives only `bullet_hit`, and `tank_stopped` if it was that of an ally.
- `TerrainLayer` can show again what it has hidden, but only at places known when it was created. The wall around the base (`Simulation.wall`: the brick of the map that touches the base) is always among them, for brick and for steel.
- `bonus_taken` tells by `team` who took the bonus. For an enemy it has no points, `view` shows the pickup without a number, and `GameAudio` plays only `bonus_lost`, whatever the kind of the bonus.
- `bonus_taken` and `tank_destroyed` carry the points a player got. `life_gained` comes once for every life, with the place where it was earned: `view` shows a heart with "+1" there (`life_popup` of the theme), under the points. Nothing remembers which lives for points were given: the score only grows, so a life is due when it passes a multiple of `Balance.extra_life_score`. A player who is out gets it as well and comes back. A bonus whose time is over gives no event: `view` compares `Simulation.bonuses`.
- Core events for sound and effects: `tank_spawned`, `tank_hit`, `tank_stopped`, `tank_destroyed`, `shot_fired`, `bullet_hit` (with the terrain type), `bonus_spawned`, `bonus_taken`, `life_gained`, `base_destroyed`, `stage_started`, `stage_won`, `stage_lost`, `life_taken`, `game_over`.

## Menu and pause
- `game/main.gd` has five states: `MENU`, `OPENING`, `BATTLE`, `PAUSE`, `OUTCOME`. `_enter` is the only place that changes them: it closes all windows, forgets held keys and sets the clock. The rules are in `GAME_DESIGN.md`.
- `_open_stage` starts every battle: `_start_game` calls it for the first stage without carried progress, `_start_next_stage` for the next one with it, and "Play stage again" for the same one with `Simulation.progress_again()`: the lives of the level, no stars, and the score from the start of the lost battle. The simulation, the view, the sound and the numbers of the new battle are made there at once, so the reserve is full and the boards show the carried values. Its first tick comes after `OPENING`, which is counted in ticks (`OPENING_SECONDS`). Until then the picture lives (water, trees, the appearance of the tank), the intro plays and the engines are silent. Without focus the ticks of the opening and `Engine.time_scale` stand still.
- The main menu sends `play_chosen` with a `MainMenu.Mode`: one player, two players at this computer, or with the computer. `Main` keeps it in `_mode`, so every `_start_game` goes on with it until the next choice in the menu. The menu itself always opens with "1 player" selected.
- `Main._player_names` gives the names for the tags above the field, the outcome window and the ceremony: `Outcome.NAMES` with the computer, `Outcome.SHARED_NAMES` for two players at one computer, the names of the tanks with a friend, none for a player alone.
- `Hud.own_indices` says who plays at this computer. Only they get the sign for taking a life, each on the side of their index.
- `ConfirmButton` asks "Lose this game?" before it sends `confirmed`. It takes the question back when it loses the selection, which also happens when its window closes. A press that begins within `LOCK_MSEC` after the question does not count, measured by the clock of the computer, because `Engine.time_scale` is 0 in a pause. `asks` switches the question off.
- Behind the menu stands a `Simulation` with 0 players that never ticks: the map without tanks. After the outcome the ticks go on, for the last effects and the delayed music.
- A pause means no ticks and `Engine.time_scale = 0`. This stops animations and the `TIME` of shaders, so the whole picture stands still, water and trees as well. Whatever has to run in a pause must ignore the time scale, like the timer of `Notice`.
- The windows in `game/ui/` are `Control` scenes with the theme on their root and `MenuWindow` as their base class. It keeps one selection for keyboard and pointer: the pointer selects only when it moves. A new window gets its first item selected.
- `Main` holds back repeats of keys pressed before a window opened, and clicks and touches for 0.2 s after the window got its focus back and for 0.5 s after the main menu opened (`_ignore_clicks`). Only the press is held back: without it a button or a slider ignores the release. A button that is enabled later has to forget earlier presses, see `Outcome` and `Hud.can_pause`.
- The windows of a game with a friend are in `FriendLobby`, the volumes, the level of difficulty and the length of a game in `SettingsWindow`, the keys in `ControlsWindow`, which takes their names from `KeyLayout`. All of them stand over the empty battlefield in the state `MENU`. `Esc` goes one step back.
- `Hud` shows a `ScoreTag` for every entry of `Simulation.players`, centered above the field, so there is none in the menu. The pictures of the tanks are the list `player_icons` of `hud.tscn`, by index of the player. The number has a fixed width for six digits, so that nothing moves when it grows.
- Built-in `ui_*` actions move the selection. `Main` adds `W A S D` to them by physical key. `Esc`, `P`, `R` and `M` are read by physical key too.
- `KeyLayout` holds the keys of a human: `SHARED` for two players at one computer, with names for the texts, and `ALONE`, which is both of them together. On macOS Godot reports the release of one Shift as a press while the other one is held. `ShiftKeys` corrects this in `Main._input`, before any tank gets the event. A window that keeps a Shift event for itself would break this.
- `GameSettings` keeps the volumes, the level of difficulty, the length of a game and the name of the tank in `user://settings.cfg` and saves every change. It reads the file itself, because `ConfigFile` reports a damaged file as an engine error. Tests set `settings_path` of the main scene to a file of their own: extend `tests/support/main_test.gd`. Its `_open` skips the opening of the stage.

### Ceremony
- `Ceremony` (`game/ui/`) is a `MenuWindow` around the scene of the designer, whose contract is in `ART_DIRECTION.md`. `Main` opens it instead of `Outcome` in the same state `OUTCOME`, hides `View` and `Hud`, and `_enter` brings them and the camera back, so every way out does.
- The scene is there from the start and is only hidden. Every one of its animations sets everything from its first key on, so nothing is left of the last ceremony. Only the tanks are put in and removed.
- `is_running` lasts until the end of the timeline or a skip, `can_choose` says that the buttons work. The seconds for skipping are those of the timeline.
- Picture and sound start in the tick of `STAGE_WON`, `GameAudio` by the event and the picture by `Main`. Without focus `Engine.time_scale` stops the one and `stream_paused` the other. They are not compared afterwards: over 10 seconds they stay within a few hundredths of a second.
- With a friend `Main` polls the game while the ceremony runs but reacts to nothing. `FriendGame.holds_choice` leaves a choice of the friend unanswered, so the friend waits in the own ceremony and both begin the next battle together. The sign for that is `Ceremony.waiting_sign`, because the usual one would cover the buttons.
- `tools/show_ceremony.sh [solo|computer|you|draw|friend]` shows it in the real game without playing the campaign.

## A game with a friend
Two copies of the game calculate the same battle and send each other only commands and choices. Core knows nothing about it.

- `FriendGame` (`game/net/`) is the lockstep. It knows neither scenes nor a clock nor the internet: `poll` gets the time, and messages go through a `FriendLink`. `RelayLink` is the real one, tests have one in memory with a delay of their own. `Main` holds the game in `_friend`, null in every other game.
- **Rounds.** Both copies count rounds in the same way. A battle is a round of ticks and ends with a pause or an outcome. Then comes a round without ticks that ends with one choice, and the next battle, or the rest of the old one, follows. Every message names its round, so nothing old can count.
- **Delay.** It is chosen once for the whole game, `FriendGame.delay`, 6 to 18 ticks. After the greeting the creator sends 20 probes, one every 50 ms, and the friend sends them back. `delay_for` takes half of the usual time, adds what the slow probes need beyond it, without the 4 slowest ones, and the time a command waits for its message. After 1.8 s at the latest it decides, and a probe still under way counts with its age. The friend accepts only a value within the limits. From 12 ticks on both see a note at the first stage.
- **Ticks.** The command for tick T + `delay` is taken from the player in tick T and sent. A tick is played when the commands of both for it are known. The first `delay` ticks of a round have empty commands. The pause is a bit in the command, so both have it in the same tick. At most one tick is played per tick of the engine: a wait is never made up for by running faster. Whoever is ahead has fewer commands in reserve and lets single ticks go by until both have the same.
- **Choices.** `Main._choose` acts at once in a local game. With a friend it sends the choice, the other copy answers with its own one or with "nothing", and each copy applies the same result when it has both. If both chose, the later one in `FriendGame.Choice` counts: a new game before everything else. Leaving does not wait for an answer and ends the game for both.
- **Seeds.** The creator sends one seed for the game. A generator with it gives the `battle_seed` of every battle on both sides.
- **Checks.** `BattleCommands.state_hash()` covers the whole state: `state_numbers()` of the simulation, tanks, bullets, players and bonuses, the generators, and the sources of the enemies. It is compared every 60 ticks and at the end of every round. A new variable in one of these classes has to be added there: `tests/test_state_hash.gd` finds a forgotten one.
- **Versions.** The greeting carries `FriendMessage.PROTOCOL` and `RulesFingerprint`, a hash of the version, the balance, the levels of difficulty and all stages. **The protocol number must be raised with every change of the messages, of the delay or of rules in code.**
- **Waiting.** After half a second a sign appears, and the picture and the sounds are held. There is no next tick then and so no pause: `Esc`, `P` and the pause button open the `LeaveWindow` instead, which closes by itself when the battle goes on. After 8 seconds without a word the friend is lost. A copy that has nothing to send says every 2 seconds that it is there.
- **Untrusted input.** `FriendMessage.read` accepts only exact sizes and known values, `FriendGame` only what may come at this moment: the round, the next tick, a limited number of commands and of waiting messages, an allowed choice. Anything else ends the game. The name comes as code points and is checked by `TankName` again.
- **Windows that open by themselves.** The friend can pause or leave while the other one is still shooting. `MenuWindow.lock()` keeps the buttons of such a window off for a second and then selects the first item again: the pause of the friend, the message at the end with the main menu after it, and the `LeaveWindow`. `Outcome` has a delay of its own. A pause that the player has asked for is not locked. Every new window that may open during a battle needs this as well.
- **Names.** `TankName` says what a name may contain. What an older version allows beyond that is left out on arrival. `ShortName` limits the width where a label has no ellipsis of its own. The font of the game has no Chinese characters, and those of macOS are not drawn by Godot: they appear as boxes. `GameSettings` stores it as code points, so the file stays plain ASCII.
- Losing the focus releases the keys and nothing else; `GameAudio.plays_without_focus` keeps the sound on.

### Messages between the copies
Binary, little-endian, first byte is the type. The exact layout is in `game/net/friend_message.gd`.

| Message | Content | Bytes |
|---|---|---|
| HELLO | "BC", protocol, fingerprint, seed, level, number of stages, name | 23 to 71 |
| PROBE | number | 2 |
| START | delay in ticks | 2 |
| COMMANDS | round, first tick, reserve, one byte per tick, usually 3 | 13 |
| CHECKED_COMMANDS | the same with the tick and the hash of a check | 21 |
| ROUND_END | round, ticks played, hash | 13 |
| CHOICE | round, choice | 6 |
| ALIVE | | 1 |
| END | reason: left, lost, different, broken | 2 |

That is 20 messages a second and player in a battle, about 1,200 a minute with 16 KB, and 30 a minute in a pause.

### Relay protocol
The relay brings two copies together by a code and passes messages on. It knows nothing about the game. One WebSocket connection per copy; the path of the address says what is wanted, so that a relay on the internet can choose the room before it accepts the connection.

| Path | Meaning |
|---|---|
| `/create` | open a room |
| `/join/ABCD` | enter the room with this code |

Texts come only from the relay:

| Text | Meaning |
|---|---|
| `room ABCD` | the room is open, this is its code; wait for the friend |
| `ready` | to both: the friend is there, from now on messages are passed on |
| `refused unknown` | there is no such room (any more) |
| `refused full` | two are already in it |
| `refused busy` | too many attempts or too many rooms, try again later |
| `gone` | the other one has left, no more messages |

- Every **binary** message goes to the other one unchanged and in order, up to 256 bytes. A copy sends no texts and nothing before `ready`; otherwise the relay closes its connection.
- A code has 4 symbols of `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`. The room goes with the first one who leaves, so a code is good for one game.
- After `gone` and `refused` the copy closes the connection, not the relay: a `WebSocketPeer` that gets the end together with a message drops the message. For the same reason a copy that leaves stays connected for a second after its last message, or until `gone`.
- The copies use the ping of the WebSocket protocol to notice a dead connection.

The relay on the internet is a Cloudflare Worker in `server/relay/`. Its README describes the deployment, the limits and what it knows about the players. It answers unknown paths with 404 and limits attempts, messages and the length of a game. Cloudflare deploys it from `main` by itself. The local relay says `refused busy` when more than 32 connections are open, and with `--limit` it allows as many messages as the one on the internet: 30 a second and 120 at once. A game sends about 20 a second, in every battle and on every connection: whoever waits for the other sends nothing, and nothing is ever sent twice.

`tools/test_two_copies.sh --relay=<address> -- --wins=2 --rest=25` plays through a running relay at real speed. A run that is faster than real time breaks the limit, and the relay then closes with code 1008. With `-- --network-log` the game prints how a game with a friend ended, with this code; the player sees only the message.

`tools/check_relay.sh <address>` checks a running relay, `server/relay/test.sh` tests the Worker without Cloudflare.

The address is the project setting `desk_tanks/friend/relay_address`, one line in `project.godot`. The app and a normal start use it. It is the relay on the internet, `wss://desktanks-relay.vladimirbartels.workers.dev`. `-- --relay=<address>` on the command line and `relay_address` of the main scene replace it: `tools/two_players.sh`, `tools/test_two_copies.sh` and the tests name their relay themselves and never use the setting. With `wss://` the certificate is checked. Every copy sends the same header `User-Agent: DeskTanks`, and no other data about itself.

The local relay is `tools/relay.sh`. It listens only on 127.0.0.1 and is not part of the app. `--delay` and `--jitter` imitate a slow connection, `--stats` counts the messages.

## Sound
- `GameAudio` in `game/main.tscn` works like `GameView`: `show_simulation` starts from scratch, `refresh` follows every tick. It reads events and state and changes nothing. Its generator is its own, seeded with `battle_seed + 2`, so sound does not change a battle.
- The sounds are a `SoundSet` resource, `game/assets/audio/sound_set.tres`. A `SoundEffect` in it holds the variants of a sound, how many of them may be heard at once, and whether it is important. Volume is not set there: it is part of the files.
- `EffectVoices` plays all effects on 16 voices. At the limit of a sound its oldest voice starts anew. When all voices are busy, the oldest one without an important sound gives way. An important sound therefore always gets a voice. The shots and slides of a player are counted for each player separately. A stopped tank sounds like a bullet on steel, and its engine and slide are silent as with a clock. In a campaign of two players with bots at most 10 of them were busy.
- Every engine is an `EngineLoop` that runs from the start of the battle and is only turned up and down: two per player (standing and driving), one per enemy sound, however many tanks it stands for.
- Delays, fades and busy voices are counted in ticks, so that tests do not depend on an audio device.
- `show_simulation` is told whether the stage is the last one. Then a victory plays `campaign_won` together with `ceremony_fireworks` at once, instead of `victory` after half a second. Core does not know about it. The fireworks have a player of their own on the bus `SFX`, which waits together with the music.
- `show_menu` plays the menu theme instead of a battle. Without window focus the music waits, in the menu and after the outcome.
- `pause` holds music, engines and effects that are playing, `resume` lets them go on from the same place. Losing the focus during a battle pauses it. The sounds of the pause itself are on the bus `UI` and are not held.
- `is_held` holds everything like a pause, but without the sounds of a pause: while the commands of a friend are missing.
- Volumes: "Sounds" sets the buses `SFX` and `UI`, "Music" the bus `Music`. 10 is 0 dB, half the number is 10 dB less and sounds about half as loud, 0 mutes the bus.
- The `M` key mutes the bus `Master`, independent of the volumes. The audio server keeps this until the game is closed.
- When the main scene goes, it stops all sounds and waits 0.1 s: Godot reports sounds that still play on exit as leaks.
- Without `--headless`, a run is silent with `--audio-driver Dummy`.

## Tests
Our own small runner without external add-ons. The command works from any folder:
```
tools/test.sh
```
It imports changes and runs `tests/run_tests.gd` in four processes, each with a part of the test files. With arguments, for example `--dir=res://tests/core`, there is only one process. Godot is located by `tools/godot.sh`: the `GODOT` variable, then `PATH`, then `/Applications/Godot.app`.

- All `.gd` files in `game/` are loaded before the tests, so a parse error is caught even in a script that no test needs. An untyped declaration counts as an error.
- The tests do not wait in real time: `--fixed-fps` lets the frames follow each other at once, and timers go with them. Whatever is due after a real time in the game asks `GameClock.msec()`, which then follows the frames as well. Only real connections still need real time, see `_until` in `two_mains.gd`.
- Small stages for tests are in `tests/data/`.
- `tests/support/two_mains.gd` is the base of tests with two whole main scenes and a real local relay in one process. `tools/test_two_copies.sh` lets two processes play the whole campaign with bots and compares every tick. It is not part of `tools/test.sh`, because it takes minutes: run it after changes in `game/core/`, `game/input/` or `game/net/`.
- `tools/measure_stages.sh` shows how hard the stages are: the bot of the tests plays battles with fixed seeds on every stage, alone and with the computer, faster than real time and in four processes. It prints the share of battles won, lost by the base and lost by lives, and those that never end. It checks nothing. Use it to compare stages or balance values before and after a change, with `--stages=11-20 --seeds=40` for fewer stages and a smaller error, and `--level=easy`, `hard` or `expert` for another level than Medium.
- Tests live in `tests/**/test_*.gd`, extend `res://tests/support/base_test.gd` and use `check` and `check_eq`. Each `test_*` method gets a new instance and may use `await`.
- The exit code is not 0 on: a failed check, a load or parse error, any engine or script error during a test (including `push_error`), an `await` longer than 10 seconds, an early exit, a `test_*.gd` file without `test_*` methods, no tests found.
- Not detected: runtime errors in `_ready()` of autoload scripts, because they run before the tests; an infinite loop without `await` (the process hangs); leaks that Godot reports on exit; warnings.

## Window
- The default window is 900 × 563, the minimum is 640 × 480. These are sizes at scale 1, `game/window_layout.gd` multiplies them by the screen scale.
- At startup the window is shrunk to the usable area of its screen (without the menu bar and the Dock, with room for the title bar), keeps 16:10 and is centered. It gets smaller than the minimum only on a screen that has no room for it. Headless runs, iOS, fullscreen and the window embedded in the editor are left alone.
- `-- --touch` makes a computer a touch device with the mouse as the finger, see "Preparing for iOS".
- `-- --half=left` or `right` puts the window into one half of the screen, `-- --settings=<path>` gives a copy its own settings file: for two copies on one computer.
- On macOS, Godot measures all screens by the largest scale among them. A regular 1920 × 1080 monitor next to a Retina display is reported as 3840 × 2160, so the scale comes from `screen_get_max_scale()`, not from the window's own screen.
- `project.godot` holds the default size at scale 2, so that the window does not change its size at startup on a Mac with a Retina display.

## macOS build
`tools/build_macos.sh` imports the assets, exports the preset `macOS` from `export_presets.cfg` and checks the result: signature, bundle identifier, version, no entitlements, no texts for permissions, and a start without a window. An error in Godot's output stops the build even if Godot exits with 0. Then it packs the app into a `.zip` and checks the signature in it. Both have the version in the name: `Desk Tanks v<version> preview`, or with `--release` `Desk Tanks v<version>`. A preview replaces only the last preview of the same version, and only when it has passed. A release never replaces anything: if there is one of this version, the build stops. Inside, a preview is the same as a release, the menu shows the same number.

- The version is set only in `project.godot` (`application/config/version`), the icon as well (`application/config/icon`). The fields in the preset stay empty and take them from there.
- The app is universal (arm64 and x86_64). Godot then requires `import_etc2_astc`. No texture is compressed for the graphics card, so the setting changes nothing in the picture.
- Everything in the project is in the build except what `exclude_filter` names: tests, the iOS icon and the placeholder theme without `points_popup.tscn`, which the diorama theme uses. `tests/test_export.gd` checks that the filter leaves out none of these: scripts in `game/`, the main scene, the campaign with all its stages, the icon, `default_bus_layout.tres`, and files that a resource in the build refers to. Other files loaded only by a path in code are not checked there. A new file in the placeholder folder has to be added to the filter.
- The signature is ad hoc and there is no notarization, sandbox or entitlement.
- `user://` is the same folder as in runs from source: `~/Library/Application Support/Godot/app_userdata/Desk Tanks`. It depends on `application/config/name`.
- The app accepts `--audio-driver`, `--headless` and `--quit-after`, but refuses `--path`, `--scene` and `--main-pack`.

## iOS build
`tools/build_ios.sh --simulator` or `--device` imports the assets, exports the preset `iOS` as a project for Xcode, builds it with `xcodebuild` and checks the app: bundle identifier, version, minimum iOS, architecture, both landscape orientations, icon, launch screen, game data, no texts for permissions, and for a device the signature and no entitlements beyond those of every app in development. The results are in `build/ios/simulator` and `build/ios/device`, the output of Xcode in `build/ios/xcodebuild.log`. The script deletes nothing outside `build/ios`.

- The version comes from `project.godot`, as on macOS. The filter is the same as well. Godot reads the iOS icon and the launch image from the project when it exports, so they are not in the game data.
- The repository is public. The preset has only the placeholder `0000000000` for the team, because Godot refuses an empty one. `--device` takes the real ID from `IOS_TEAM_ID` or from `tools/ios/team_id`, which Git ignores, and puts it into the generated project in `build/ios/project`.
- `--device` signs automatically and installs on a connected device. It changes nothing in the Apple account unless `--allow-provisioning-updates` is given: then Xcode may register the app and the device and make a profile or a certificate.
- Godot writes empty texts for camera, microphone and photos into `Info.plist`. The script removes them.
- The launch screen has the color of the ground. `tools/ios/launch_image.png` is one pixel of it: without an image Godot would show its logo.
- Simulator: the templates of Godot 4.8 have only x86_64 code for it, the simulators of Xcode 27 run only arm64. `tools/ios/simulator_library.py` makes the library out of the one for the iPhone by changing the platform named in its object files. `tools/ios/simulator_metal.m` covers four gaps in the Metal of the simulator, so that the Mobile renderer runs. Neither is part of a build for a device. The simulator shows layout, touch and flow of the game, not its speed.

## Preparing for iOS
- Landscape orientation only, both ways (sensor landscape). The view is designed for aspect ratios from 4:3, see "Window" for the sizes on a Mac. `game/view/field_camera.gd` holds what the field, the player boards and the enemy reserve need in height and in width, and the tighter one sets the angle, so all of them stay visible in any window. The field is in the center. The place and the tilt are set in `game/main.tscn`. `tests/test_main_scene.gd` checks the corners of all of them.
- The interface respects different aspect ratios.
- `TouchDevice.is_present` is the only place that decides whether there is a touch screen: true in a mobile build and with `-- --touch`. The touch controls, the row "Steering", the shorter main menu, the texts without keys and the safe areas depend on it. Without it nothing changes. Tests set it before they open a scene.
- Touch controls: `TouchLayout` says where they are and where they react, `TouchSource` what the fingers mean, `TouchControls` in `ui` shows both, and a `TouchShape` is the picture of one part, with another one for a finger on it. Only real touch events count, not the mouse events Godot makes from them. The controls take no input themselves, so the pause button and the windows get their touches first. They are there from the opening of a stage on: a finger put down then counts when the battle begins.
- The controls stand in the columns beside the field. At 4:3 these are only 58 units wide: the controls are smaller there and cover the frame, and the cross also a third of a tile of the field.
- Safe areas: `SafeArea` turns `DisplayServer.get_display_safe_area()` into units of the viewport. On a touch device `Main` looks at it in every frame, because the size of the screen stays the same when a phone is turned over, and fits the numbers, hints, signs, the version and the touch controls into it. The windows are in the center and fit without it. Tests and pictures put their own function into `SafeArea.read_area`.
- The keyboard on the screen covers the lower half. `MenuWindow._type_on_screen` moves a window with a text field up, so that the field and its message stay visible; Return or a touch beside the field closes the keyboard. `SafeArea.read_keyboard_height` stands for its height in tests.
- No required action is available only from the keyboard.
- The target is 60 frames per second, without heavy screen effects.
