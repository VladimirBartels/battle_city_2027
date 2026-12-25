# Audio direction

**Status: the direction is approved by the user. The first sound set is accepted as a working version and may change after longer play.**

A modern sound with a hint of 8-bit: simple synth waves on top of full-bodied impacts. All melodies are original.

## List for the first version
- Music: short stage intro, victory, victory of the whole game, defeat, menu theme. No music during battle for now, so the engines can be heard. It may be added later.
- Tank: engine idling and moving, sliding on ice.
- Battle: shot, hits on brick, steel and armor, tank explosion, base explosion.
- Events: enemy appears, bonus appears and is picked up, bonus lost to an enemy, extra life, pause.

Buses: `Master`, `Music`, `SFX`, `UI`.

All sounds are generated: `python3 tools/audio/build.py` builds them, `python3 tools/audio/check.py` measures them. The balance is part of the files, so everything is played at 0 dB, with two exceptions set in `game/audio/game_audio.gd`:
- An enemy engine loop stands for all enemies with that sound: +2 dB for two tanks, +3 dB for three or more.
- The second of the two explosions that stand for all enemies destroyed by a grenade: −4 dB.
