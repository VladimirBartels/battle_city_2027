#!/usr/bin/env python3
"""Measures the finished sounds, renders a mixed battle from them and compares the ceremony with its timeline.

    python3 tools/audio/check.py [battle.wav [ceremony.wav]]

The exit code is not 0 if a file or the mix breaks a limit. Whether it sounds good can only be judged by ear.
"""
import math
import multiprocessing
import random
import sys

import ceremony
import music
from build import AUDIO, OVERLAP, jobs
from synth import RATE, add, db, filtered, loudness, powers, read_wav, samples, silence, to_db, write_wav

SECONDS = 30.0
BANDS = (250, 500, 1000, 2000, 4000)
# Lead over everything else at the same moment, in the best octave: warnings need a clear one. Events that the player
# also sees may be level with the rest or a little below it, which is still above the masking threshold.
WARNINGS = {"wall_warning", "freeze_end", "bonus_spawn", "bonus_lost", "life_gained", "explosion_player",
            "explosion_base"}
EVENTS = {"life_taken", "shot_player", "shot_player_fast", "hit_armor", "bonus_taken", "enemy_spawn"}
LEADS = {**dict.fromkeys(WARNINGS, 6), **dict.fromkeys(EVENTS, -3)}

MUSIC, FIREWORKS = "mus_campaign_won", "sfx_ceremony_fireworks"
# How far, in seconds, an accent or a burst may be from its place, and two sounds of the ceremony from each other.
TOLERANCE = 0.05
# Any 0.4 s of the fireworks are at least this much quieter than the music, in LU.
BEHIND = 3


def level(value):
    return 20 * math.log10(max(abs(value), 1e-6))


def load(name):
    """The channels of a file, a loop without its overlap."""
    channels = read_wav(AUDIO / (name + ".wav"))
    if not jobs()[name][2]:
        return channels
    if any(x[-OVERLAP:] != x[:OVERLAP] for x in channels):
        raise ValueError("%s does not repeat its beginning after the end of the loop" % name)
    settings = (AUDIO / (name + ".wav.import")).read_text()
    if "edit/loop_end=%d\n" % (len(channels[0]) - OVERLAP) not in settings:
        raise ValueError("%s has a new length: delete its .import file and build it again" % name)
    return [x[:-OVERLAP] for x in channels]


def measure(name):
    _, target, loop, is_music, _ = jobs()[name]
    channels = load(name)
    x = channels[0]
    peak = max(abs(v) for c in channels for v in c)
    offset = max(abs(sum(c) / len(c)) for c in channels)
    start = min(next(i for i, v in enumerate(c) if abs(v) > peak / 32) for c in channels) / RATE * 1000
    loud = loudness(channels, None if loop or is_music else 0.1)
    # The same behind a filter that does roughly what a laptop or phone speaker does.
    small = loudness([filtered(filtered(c, "high", 200), "high", 200) for c in channels], None if loop or is_music else 0.1)
    treble = to_db(powers(filtered(x, "high", 4000), len(x) / RATE, 1)[0]) - to_db(powers(x, len(x) / RATE, 1)[0])
    problems = []
    if peak > db(-1):
        problems.append("peak")
    if offset > 0.001:
        problems.append("offset")
    if abs(loud - target) > 1:
        problems.append("loudness")
    if loop:
        # The wave may not bend more at the joint than it does inside. Engines are compared with their steepest bends.
        # The menu theme starts with notes, so its joint is compared with the bar lines, which have them too.
        edge = 0.0
        for c in channels:
            bends = [abs(c[i - 1] - 2 * c[i] + c[i + 1]) for i in range(-1, len(c) - 1)]
            if is_music:
                bar = len(c) // music.MENU_BARS
                limit = max(max(bends[i:i + 3]) for i in range(bar, len(c), bar))
            else:
                limit = sorted(bends[2:])[int(len(bends) * 0.9995)]
            edge = max(edge, max(bends[:3]) / limit)
        note = "joint %.2f of the limit" % edge
        if edge > 1:
            problems.append("joint")
    else:
        edge = max(max(abs(c[0]), abs(c[-1])) for c in channels)
        note = "ends %.0f dB, starts at %.1f ms" % (level(edge), start)
        if edge > db(-60):
            problems.append("click")
        if start > 5 and name != FIREWORKS:  # they wait for the main accent
            problems.append("late")
    row = "%-26s %6.2f s  %d ch  peak %6.1f  loudness %6.1f  small speaker %6.1f  treble %5.1f  offset %.5f  %4d KB  %s" % (
        name, len(x) / RATE, len(channels), level(peak), loud, small, treble, offset,
        (AUDIO / (name + ".wav")).stat().st_size // 1024, note)
    return row, problems


def battle():
    """Typical events as (name, start, level in dB, end of a loop). Four enemies drive all the time, which is the worst case."""
    rng = random.Random("battle")
    pick = lambda name, count: "%s_%d" % (name, rng.randint(1, count))
    out = []
    # The player drives and stops. Changing engines crossfades.
    for at, end, name in ((0, 2.5, "idle"), (2.5, 9, "drive"), (9, 11, "idle"), (11, 16.2, "drive"), (18.6, 24.9, "drive")):
        out.append(("engine_player_" + name, at, 0, end))
    for name, volume in (("engine_enemy", 2), ("engine_enemy_fast", 0), ("engine_enemy_armored", 0)):
        out += [(name, 0.5, volume, 12.4), (name, 19.5, volume, 23.9)]  # frozen in between, gone at the end
    single = lambda name, at, volume=0: out.append((name, at, volume, None))
    fast = False
    at = 1.0
    while at < 24.6:
        if not 16 < at < 18.8:
            single(pick("shot_player_fast" if fast else "shot_player", 3), at)
            single(pick("hit_brick", 3) if rng.random() < 0.7 else pick("hit_steel", 2), at + rng.uniform(0.12, 0.4))
        fast = at > 6.5
        at += rng.uniform(0.35, 0.8)
    for start, end in ((1.0, 12.3), (19.6, 23.7)):
        for _ in range(4):
            at = start + rng.uniform(0, 1.5)
            while at < end:
                single(pick("shot_enemy", 3), at)
                single(rng.choice((pick("hit_brick", 3), pick("hit_brick", 3), "hit_border", "hit_bullets")), at + rng.uniform(0.15, 0.6))
                at += rng.uniform(0.75, 2.75)
    for at in (0.5, 3.5, 6.5, 9.5, 22.0):
        single("enemy_spawn", at)
    for at in (3.1, 8.2, 10.6, 14.0, 21.2):
        single(pick("explosion_enemy", 3), at)
    for at in (4.4, 5.0, 5.7):
        single(pick("hit_armor", 2), at)
    for name, at in (("bonus_spawn", 4.45), ("bonus_taken", 6.4), ("bonus_star", 6.4), ("bonus_lost", 7.6),
                     ("ice_slide", 9.0), ("bonus_spawn", 10.65),
                     ("bonus_taken", 12.4), ("bonus_clock", 12.4), ("life_gained", 14.1), ("explosion_player", 16.2),
                     ("player_spawn", 18.4), ("hit_protection", 19.0), ("freeze_end", 18.6), ("wall_warning", 20.4),
                     ("wall_warning", 21.4), ("wall_warning", 22.4), ("life_taken", 21.6), ("player_spawn", 21.6),
                     ("bonus_spawn", 22.9), ("bonus_taken", 23.9),
                     ("bonus_grenade", 23.9), ("explosion_enemy_1", 23.9), ("explosion_enemy_2", 23.98),
                     ("explosion_base", 24.9),
                     ("mus_stage_start", 0), ("mus_defeat", 26.1)):
        single(name, at, -4 if name == "explosion_enemy_2" else 0)
    return out


def sound(name, at, volume, end):
    channels = load(name if name.startswith("mus_") else "sfx_" + name)
    x = [sum(frame) / len(frame) for frame in zip(*channels)]
    if end is None:
        return [v * db(volume) for v in x]
    count, size = min(samples(end - at), samples(SECONDS - at)), len(x)
    edge = samples(0.12)
    return [x[i % size] * db(volume) * min(1, i / edge, (count - i) / edge) for i in range(count)]


def octaves(x):
    return [filtered(x, "band", band, 1.4) for band in BANDS]


def lead(x, rest):
    """How far the loudest tenths of a second of `x` stand out of `rest` in the best octave, in dB."""
    best = -99.0
    for a, b in zip(octaves(x), octaves(rest)):
        a, b = powers(a, 0.1, 0.05), powers(b, 0.1, 0.05)
        best = max([best] + [to_db(p) - to_db(q) for p, q in zip(a, b) if p > max(a) / 4 and p > 1e-6])
    return min(best, 99.0)


def check_battle(path):
    events = battle()
    total = silence(SECONDS)
    for event in events:
        add(total, sound(*event), event[1])
    peak = max(map(abs, total))
    print("\nMixed battle: %.0f s, peak before the limiter %.1f dB, %d samples above 0 dB, average loudness %.1f" % (
        SECONDS, level(peak), sum(abs(v) > 1 for v in total), loudness([total], None)))
    if path:
        write_wav(path, [[v * min(1, 0.97 / peak) for v in total]])
    problems = []
    engines = silence(SECONDS)
    for event in events:
        if event[0].startswith("engine"):
            add(engines, sound(*event), event[1])
    for name, at, volume, end in events:
        kind = name.rstrip("_123")
        if kind not in LEADS:
            continue
        x = sound(name, at, volume, end)
        if kind == "bonus_taken":  # heard together with the accent of the bonus
            accent = next(e for e in events if e[1] == at and e[0].startswith("bonus") and e[0] != name)
            other = sound(*accent)
            x = add(x + [0.0] * max(0, len(other) - len(x)), other)
        first = samples(at)
        rest = [a - b for a, b in zip(total[first:], x)]
        over_rest, over_engines = lead(x, rest), lead(x, engines[first:first + len(x)])
        print("  %-20s at %5.2f s: %5.1f dB over everything else, %5.1f dB over the engines" % (
            name, at, over_rest, over_engines))
        if over_rest < LEADS[kind] or over_engines < 10:
            problems.append("%s at %.2f s is masked" % (name, at))
    if peak > db(3):
        problems.append("the mix leaves too much to the limiter")
    return problems


def onset(channels, at):
    """Where the power rises most around `at`, and by how much the tenth of a second after it is louder, in dB."""
    window, hop, reach = 0.02, 0.001, 0.15
    first = samples(max(0, at - reach - window))
    last = samples(at + reach + window)
    parts = [powers([0.0] * samples(window) * (at == 0) + c[first:last], window, hop) for c in channels]
    power, step = [sum(p) for p in zip(*parts)], int(window / hop)
    rises = [b - a for a, b in zip(power, power[step:])]
    found = (first - samples(window) * (at == 0)) / RATE + window + rises.index(max(rises)) * hop
    edge, tenth = samples(found), samples(0.1)
    before, after = (sum(v * v for c in channels for v in c[max(0, a):a + tenth]) for a in (edge - tenth, edge))
    return found, min(99, to_db(after) - to_db(before))


def check_ceremony(path):
    problems = []
    tune, sparks = load(MUSIC), load(FIREWORKS)
    for name, channels in ((MUSIC, tune), (FIREWORKS, sparks)):
        if len(channels[0]) > samples(ceremony.END):
            problems.append("%s is too long" % name)
    print("\nCeremony")
    # The bursts are found below the whistles and the crackle.
    lows = [filtered(filtered(c, "low", 600), "low", 600) for c in sparks]
    for name, channels, times, least in (("accent", tune, ceremony.ACCENTS, 3), ("burst", lows, ceremony.BURSTS, 9),
                                         ("finale", lows, ceremony.FINALE, 1)):
        for at in times:
            found, step = onset(channels, at)
            print("  %-7s at %4.1f s: found at %6.3f s, %5.1f dB up" % (name, at, found, step))
            if abs(found - at) > TOLERANCE:
                problems.append("%s at %.1f s is off its place" % (name, at))
            if step < least:
                problems.append("%s at %.1f s does not stand out" % (name, at))
    # Every accent is stronger than the one before, half a second each.
    strengths = [loudness([c[samples(at):samples(at + 0.5)] for c in tune], 0.4) for at in ceremony.ACCENTS]
    print("  accents of the music: " + ", ".join("%.1f" % v for v in strengths) + " LUFS")
    if strengths != sorted(strengths):
        problems.append("the accents of the music do not grow")
    gaps = []
    for start in range(0, samples(ceremony.ACCENTS[-1] + 1.5) - samples(0.4) + 1, samples(0.1)):
        a, b = (loudness([c[start:start + samples(0.4)] for c in x], None) for x in (tune, sparks))
        gaps.append((a - b, start / RATE))
    print("  the music leads the fireworks by at least %.1f LU, at %.1f s" % min(gaps))
    if min(gaps)[0] < BEHIND:
        problems.append("the fireworks cover the music")
    # The two may start a moment apart.
    peaks = []
    for shift in (-TOLERANCE, -0.02, -0.01, 0, 0.01, 0.02, TOLERANCE):
        total = [silence(max(len(tune[0]), len(sparks[0])) / RATE + 2 * TOLERANCE) for _ in tune]
        for out, a, b in zip(total, tune, sparks):
            add(add(out, a, TOLERANCE), b, TOLERANCE + shift)
        peaks.append(max(abs(v) for c in total for v in c))
        if path and shift == 0:
            write_wav(path, total)
    print("  peak of both together %.1f dB, at worst %.1f dB when they start up to %.2f s apart" % (
        level(peaks[3]), level(max(peaks)), TOLERANCE))
    if max(peaks) > db(-0.5):
        problems.append("music and fireworks clip together")
    return problems


def main():
    failed = []
    with multiprocessing.Pool() as pool:
        for name, (row, problems) in zip(jobs(), pool.imap(measure, jobs())):
            print(row + ("  <-- " + ", ".join(problems) if problems else ""))
            failed += ["%s: %s" % (name, p) for p in problems]
    failed += check_battle(sys.argv[1] if len(sys.argv) > 1 else None)
    failed += check_ceremony(sys.argv[2] if len(sys.argv) > 2 else None)
    print("\n" + ("\n".join(failed) if failed else "All limits are kept."))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
