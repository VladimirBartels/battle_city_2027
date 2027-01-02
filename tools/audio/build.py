#!/usr/bin/env python3
"""Generates all sounds and music in game/assets/audio/ with their import settings.

    python3 tools/audio/build.py [part of a name ...]

Every sound has a random generator of its own, seeded with its name, so a new build gives the same files.
"""
import hashlib
import multiprocessing
import pathlib
import random
import sys

import ceremony
import effects
import music
from synth import finish, write_wav

# The old name of the game on purpose: another seed would change the sounds.
SEED = "battle-city-2027"
AUDIO = pathlib.Path(__file__).resolve().parents[2] / "game" / "assets" / "audio"
PEAK = -1.5
# Effects stay PCM: they are small and start without decoding. Music is packed as QOA, a fifth of the size.
PCM, QOA = 0, 2
# A loop file goes on for some samples after the end of the loop, with a copy of its beginning. Godot reads one sample
# beyond the end when it interpolates: without the copy that is random memory, a loud click. With the default end, -1,
# it leaves out the last sample instead.
OVERLAP = 16
IMPORT = """[remap]

importer="wav"
type="AudioStreamWAV"
uid="%s"

[deps]

source_file="%s"

[params]

force/8_bit=false
force/mono=false
force/max_rate=false
force/max_rate_hz=44100
edit/trim=false
edit/normalize=false
edit/loop_mode=%d
edit/loop_begin=0
edit/loop_end=%d
compress/mode=%d
"""


def jobs():
    """File name -> (recipe, level, loop, is music, highest peak in dB). The fireworks of the ceremony count as music too:
    in stereo, with a level that is the average, and packed."""
    out = {}
    for name, (recipe, level, variants) in effects.ALL.items():
        for i in range(variants):
            out["sfx_%s%s" % (name, "_%d" % (i + 1) if variants > 1 else "")] = (recipe, level, False, False, PEAK)
    for name, (recipe, level) in effects.LOOPS.items():
        out["sfx_" + name] = (recipe, level, True, False, PEAK)
    for name, (recipe, level, loop) in music.ALL.items():
        out["mus_" + name] = (recipe, level, loop, True, PEAK)
    for name, (recipe, level, peak) in ceremony.ALL.items():
        out[name] = (recipe, level, False, True, peak)
    return out


def write_import(path, frames, loop, is_music):
    """Written only if it is missing. The uid comes from the path, so a clean build gives the same one."""
    target = path.with_name(path.name + ".import")
    if target.exists():
        return
    resource = "res://" + path.relative_to(AUDIO.parents[2]).as_posix()
    number = int.from_bytes(hashlib.sha256(resource.encode()).digest()[:8], "big") >> 2
    text = ""
    while number:
        number, digit = divmod(number, 34)
        text = "abcdefghijklmnopqrstuvwxy012345678"[digit] + text
    # In the import settings, 1 is "disabled" and 2 is "forward".
    settings = (2, frames) if loop else (1, -1)
    target.write_text(IMPORT % (("uid://" + text, resource) + settings + (QOA if is_music else PCM,)))


def make(name):
    recipe, level, loop, is_music, peak = jobs()[name]
    signal = recipe(random.Random("%s/%s" % (SEED, name)))
    channels = signal if is_music else [signal]
    path = AUDIO / (name + ".wav")
    channels = finish(channels, level, loop, is_music, peak)
    write_wav(path, [x + x[:OVERLAP] for x in channels] if loop else channels)
    write_import(path, len(channels[0]), loop, is_music)
    return name


def main():
    AUDIO.mkdir(parents=True, exist_ok=True)
    names = [n for n in jobs() if len(sys.argv) < 2 or any(part in n for part in sys.argv[1:])]
    names.sort(key=lambda n: not jobs()[n][3])  # the longest work first
    with multiprocessing.Pool() as pool:
        for name in pool.imap_unordered(make, names, 1):
            print(name)


if __name__ == "__main__":
    main()
