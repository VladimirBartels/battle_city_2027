# Audio direction

**Status: the direction is approved by the user. The first sound set is accepted as a working version and may change after longer play.**

A modern sound with a hint of 8-bit: simple synth waves on top of full-bodied impacts. All melodies are original.

## List for the first version
- Music: short stage intro, victory, defeat, base destroyed with lives left, menu theme. No music during battle for now, so the engines can be heard. It may be added later.
- Tank: engine idling and moving, sliding on ice.
- Battle: shot, hits on brick, steel and armor, tank explosion, base explosion.
- Events: enemy appears, bonus appears and is picked up, bonus lost to an enemy, extra life, life taken from the partner, pause.
- Ceremony after the last stage: a solemn fanfare with brass, timpani and full chords, and fireworks behind it. Both start with the picture at 0.0 s and are silent by 11.5 s. Accents of the music at 0, 2, 4 (the main one) and 8.5 s (the final chord), bursts at 4, 5.2, 6.4, 7.4 and 8.5 s, smaller ones of the finale at 8.7, 8.9, 9.1 and 9.3 s. The times are set in `tools/audio/ceremony.py`.

Buses: `Master`, `Music`, `SFX`, `UI`.

All sounds are generated: `python3 tools/audio/build.py` builds them, `python3 tools/audio/check.py` measures them, the timeline of the ceremony included. The balance is part of the files, so everything is played at 0 dB, with two exceptions set in `game/audio/game_audio.gd`:
- An enemy engine loop stands for all enemies with that sound: +2 dB for two tanks, +3 dB for three or more.
- The second of the two explosions that stand for all enemies destroyed by a grenade: −4 dB.
