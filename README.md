# Battle City 2027

A 3D game based on the mechanics of classic tank arcades. Godot 4, GDScript. A campaign of 30 stages is playable from the first to the last, in games of 10, 20 or 30 stages, on four levels of difficulty, with bonuses and score, the "Diorama" models and effects, and sound. There is no music during the battle, only at its start and end. Whoever wins the last stage gets a ceremony with fireworks.

## Running the game
You need Godot 4.8. From the project root:
```bash
tools/godot.sh --path .
```
When you open the project for the first time, run `tools/test.sh` first: it imports the assets and runs the tests.

### Playing with a friend over the internet
Both need the same version of the game and an internet connection, but no account.

1. Both choose "With a friend" in the menu and give their tank a name.
2. One chooses "Create game" and sends the code of 4 characters to the other one, for example in a chat.
3. The other one chooses "Join game" and types in the code. The game starts by itself.

The code is good for one game. Commands and tank names go through a small server; nothing about the players is stored there. On a slow connection the tanks of both react a little later, up to 0.3 seconds.

### Trying a game with a friend on one Mac
```bash
tools/two_players.sh
```
This starts a small relay on this Mac and two copies of the game side by side. The right one is silent. In the left window choose "With a friend" and "Create game", in the right one "With a friend" and "Join game" and type in the code. Keys go to the window that has the focus, so click into the other one to drive the other tank. When both windows are closed, the relay stops as well. `tools/two_players.sh --delay=100 --jitter=20` imitates a slow connection, in milliseconds one way. Nothing of it leaves this Mac.

### Building the macOS app
You also need the macOS export templates of the same Godot version (in the editor: Editor > Manage Export Templates). Then:
```bash
tools/build_macos.sh
```
The result is `build/macos/Battle City 2027 v<version> preview.app`, which opens by double click on the Mac that built it, and a `.zip` of it with the same name. The next preview of the same version replaces it. `tools/build_macos.sh --release` makes a release, without "preview" in the name, and stops if there is one of this version already. The version comes from `project.godot`. The app is built for Apple silicon (macOS 13 or later) and Intel (macOS 11 or later), but the Intel part has never been run. The volumes are shared with the game run from source.

The app has only an ad-hoc signature: there is no Apple developer certificate behind it, and Apple has not notarized it. On another Mac, macOS (Gatekeeper) blocks a downloaded copy when it is opened. To play there, build the app from source on that Mac.

## How to play
Destroy all 20 enemy tanks to win the stage. The next one follows, and you keep your score, your lives and the stars of your tank. The battle goes on for 4 seconds after the last enemy. The base has 3 lives for the whole game, shown as blue flags: when it is destroyed, even by your own bullet, the stage starts again with a fresh tank: the lives of the start, no stars, and the score from the beginning of the stage. When you run out of your own lives, with a partner when both of you have, the base falls as well. You lose when the base has no lives left. After a defeat the game starts again from stage 1. An enemy bullet destroys your tank only when it has no stars left. Up to 4 enemies are on the field at once, 6 in a game with the computer:

- almost white, a plain box: basic
- light gray, an arrow with a wing: fast
- medium gray, two long guns: fires fast bullets
- dark gray, a broad block: armored, takes 4 hits and loses parts with each one

Enemies number 3, 8, 13 and 18 flash ivory and petrol, a dark blue-green. The first hit on one of them makes a bonus appear somewhere on the field. Drive over it to take it. When the next flashing enemy arrives, it stays for 3 more seconds and then disappears:

- star: 1 fast bullets, 2 two bullets at once, 3 bullets pierce steel; every hit by an enemy takes one star
- grenade: destroys all enemies on the field, without points for them
- clock: stops the enemies for 10 seconds, they turn blue and wear ice
- shovel: repairs the wall around the base and makes it steel for 20 seconds, it blinks before the end
- tank: an extra life
- helmet: 10 seconds of protection

An enemy that happens to drive over a bonus takes it away from you, with a falling sound:

- star: its shots get better in the same three steps as yours, and it turns light red, red and dark red
- grenade: every player's tank takes one hit
- clock: you stand still for 3 seconds, in ice
- shovel: the wall around the base is gone for 10 seconds, it blinks before it comes back
- tank: the enemy destroyed last comes back at the end
- helmet: the enemy cannot be harmed for 5 seconds

"Difficulty" in the settings sets the level for all kinds of game, at first Medium: 5 lives on Easy, 3 on Medium, 2 on Hard and Expert, and the enemies arrive and shoot more slowly or faster. On Hard and Expert they also head for the base more often. "Game length" sets how many stages a game has: 10, 20 or 30, at first 20. It always starts at stage 1. In a game with a friend, the level and the length of the one who creates the game count for both.

"With computer" in the menu gives you a partner that the computer drives. It has its own lives, stars and score. Your bullets do not harm each other, but a hit stops the other tank for a second. Grenade, clock and shovel help both, the other bonuses only the one who takes them. If one of you runs out of lives, the other goes on alone. Whoever is out can press the fire key to take a life from a partner who has at least 2, and otherwise comes back in the next stage with 1 life. The computer never takes one.

"With a friend" lets another human drive the second tank, with the same rules. Either of you can pause and continue, and what one chooses in a window counts for both. Give your tank a name of up to 12 characters, so that you see who is who. Letters of any alphabet are allowed, but Chinese characters may appear as boxes.

Score: 100, 200, 300 and 400 points for the enemies in the order of the list above, 500 for every bonus, and an extra life for every 20,000 (30,000 on Hard, 40,000 on Expert). The score starts from zero in every game.

"2 players" is for two people at one keyboard. Player 1 has the yellow tank, WASD to move and Space to shoot. Player 2 has the indigo tank, the arrow keys to move and the right Shift, or the key left of it, to shoot. The rest is as in a game with the computer.

In all other games you can use the keys of both players. The settings list them under "Controls". In every game: `Esc` or `P` to pause, `R` for a new game after a defeat or after the last stage, `M` to switch the sound off and on.

## Documents

- [Roadmap](docs/ROADMAP.md)
- [Game rules](docs/GAME_DESIGN.md)
- [Architecture](docs/ARCHITECTURE.md)

Graphics, sound and maps are original. The project is not affiliated with the owners of Battle City.
