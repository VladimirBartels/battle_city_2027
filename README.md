# Battle City 2027

A 3D game based on the mechanics of classic tank arcades. Godot 4, GDScript. A complete battle on one map is playable, with the "Diorama" models, placeholder effects, and without sound, bonuses and score.

## Running the game
You need Godot 4.8. From the project root:
```bash
tools/godot.sh --path .
```
When you open the project for the first time, run `tools/test.sh` first: it imports the assets and runs the tests.

Destroy all 20 enemy tanks to win. You lose if the base is destroyed, even by your own bullet, or if you run out of your 3 lives. Up to 4 enemies are on the field at once:

- light gray: basic
- teal: fast
- violet: fires fast bullets
- crimson: armored, takes 4 hits and gets darker with each one

Controls: arrow keys or WASD to move, Space to shoot, `R` to restart.

## Documents

- [Roadmap](docs/ROADMAP.md)
- [Game rules](docs/GAME_DESIGN.md)
- [Architecture](docs/ARCHITECTURE.md)

Graphics, sound and maps are original. The project is not affiliated with the owners of Battle City.
