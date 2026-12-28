"""The ceremony after the last stage: a solemn fanfare and the fireworks beside it, both started at 0.0.

The music, the fireworks and the picture share one timeline, in seconds. `check.py` measures that the files keep it.
Unlike the toy orchestra of the other music this one is in 4/4, with brass, timpani and full chords. A soft pulse wave,
the hint of 8-bit, doubles the melody and plays the broken chords.
"""
import functools

from music import Score, box, pad, pitch
from synth import (add, drive, fade, filtered, held_noise, noise, room, shape, silence, strike, tone)

# The podium, the second place, the first place, the final chord.
ACCENTS = (0.0, 2.0, 4.0, 8.5)
# The last one opens the finale.
BURSTS = (4.0, 5.2, 6.4, 7.4, 8.5)
FINALE = (8.7, 8.9, 9.1, 9.3)
# Both files are silent from here on.
END = 11.5

# --- Music -----------------------------------------------------------------------------------------------------------

# Length of every quarter. From the main accent on two of them reach from burst to burst: broad at first, then forward,
# and broad again into the final chord.
QUARTERS = (0.5,) * 8 + (0.6, 0.6, 0.62, 0.58, 0.515, 0.485, 0.52, 0.58)

# Lengths are in eighths, as in music.py. A bar has 8 of them, the final chord follows after 32.
MELODY = "A4:3 C5:1 D5:2 G4:2  Bb4:3 D5:1 E5:2 F5:1 G5:1  A5:3 C6:1 B5:2 G5:2  Bb5:2 D6:2 C6:2 E6:2"
SECOND = "F4:3 A4:1 A4:2 E4:2  F4:3 Bb4:1 C5:2 D5:1 E5:1  F5:3 A5:1 G5:2 D5:2  F5:2 Bb5:2 F5:2 Bb5:2"
# The bass falls from the home note, then climbs back to it for the main accent.
BASS = "F3:4 D3:2 C3:2  Bb2:4 C3:2 D3:1 E3:1  F3:2 A2:2 B2:4  Bb2:2 G2:2 C3:4"
# Start, length, horns.
CHORDS = (
    (0, 4, "F3 A3 C4"), (4, 2, "F3 A3 D4"), (6, 2, "E3 G3 C4"),
    (8, 4, "F3 Bb3 D4"), (12, 2, "G3 C4 E4"), (14, 1, "F3 A3 D4"), (15, 1, "G3 C4 E4"),
    (16, 4, "A3 C4 F4"), (20, 4, "G3 B3 D4 G4"), (24, 2, "Bb3 D4 F4"), (26, 2, "Bb3 D4 G4"),
    (28, 2, "C4 F4 G4"), (30, 2, "C4 E4 Bb4"),
)


def clock(eighths):
    """The second at which a place in the score sounds."""
    whole = int(eighths // 2)
    return sum(QUARTERS[:whole]) + (eighths - 2 * whole) / 2 * (QUARTERS[whole] if whole < len(QUARTERS) else 0.5)


@functools.lru_cache(maxsize=None)
def brass(name, seconds, edge, release=0.12):
    """Three saws behind a filter that opens with the attack. `edge` is how far, in multiples of the note."""
    f, total = pitch(name), seconds + release
    layers = [tone("saw", f * d, total, 16, 0.004, 5.2) for d in (0.9965, 1.0, 1.0042)]
    x = [(a + b + c) * 0.45 for a, b, c in zip(*layers)]
    x = filtered(x, "low", [(0, f * 1.3), (0.045, f * edge), (0.35, f * edge * 0.6), (max(0.4, total), f * edge * 0.5)], 0.8)
    soft = min(0.2, seconds * 0.6)
    return shape(drive(x, 1.3), [(0, 0), (0.022, 1), (soft, 0.82), (seconds, 0.74), (total, 0)])


@functools.lru_cache(maxsize=None)
def chip(name, seconds):
    x = filtered(tone("pulse", pitch(name), seconds + 0.05, 9, 0.005), "low", 3600)
    return shape(x, [(0, 0), (0.008, 1), (min(0.12, seconds * 0.6), 0.65), (seconds, 0.45), (seconds + 0.05, 0)])


@functools.lru_cache(maxsize=None)
def low_brass(name, seconds, release=0.12):
    """The bass, with a wave an octave lower below it."""
    x = brass(name, seconds, 7, release)
    under = tone("triangle", pitch(name) / 2, seconds + release, 7)
    return add(x[:], shape(under, [(0, 0), (0.015, 1), (seconds, 0.7), (seconds + release, 0)]), 0, 0.3)


@functools.lru_cache(maxsize=None)
def tubular(name):
    f = pitch(name)
    return strike([(f, 0.7, 0.7), (f * 2, 0.5, 0.5), (f * 2.99, 0.3, 0.3), (f * 4.17, 0.18, 0.15), (f * 0.5, 0.3, 0.5)], 2.4)


class Ceremony(Score):
    """Places are in seconds."""

    def __init__(self, rng):
        super().__init__(rng, 10.7, 1.0)

    def line(self, instrument, text, level, side, *args):
        """`level` may grow: it is a pair for the beginning and the end."""
        at, (low, high) = 0, level
        for word in text.split():
            name, length = word.split(":")
            start, stop = clock(at), clock(at + int(length))
            # A breath before the next note, so that every one of them speaks.
            x = instrument(name, round((stop - start) * 0.9 - 0.02, 6), *args)
            self.put(x, start, low + (high - low) * at / 32, side)
            at += int(length)

    def timpani(self, at, name, level=1.0):
        f = pitch(name)
        x = strike([(f, 0.75, 0.3), (f * 1.5, 0.6, 0.26), (f * 1.98, 0.5, 0.2), (f * 2.44, 0.3, 0.12)], 1.6)
        add(x, fade(filtered(noise(self.rng, 0.06), "low", 1400), 0.012), 0, 1.1)
        self.put(drive(x, 1.8), at, 0.24 * level, -0.15)

    def timpani_on(self, name):
        return lambda at, level: self.timpani(at, name, level)

    def snare(self, at, level=1.0):
        x = fade(filtered(noise(self.rng, 0.16), "band", 2300, 0.6), 0.03, 0.0015)
        add(x, fade(tone("triangle", [(0, 230), (0.05, 180)], 0.1), 0.025), 0, 0.5)
        self.put(x, at, 0.16 * level, 0.2)

    def crash(self, at, level=1.0):
        for side in (-0.6, 0.6):
            x = filtered(noise(self.rng, 2.1), "high", [(0, 2600), (2.1, 5200)])
            self.put(shape(fade(x, 0.55, 0.002), [(0, 1), (1.2, 1), (2.1, 0)]), at, 0.13 * level, side)

    def swell(self, until, seconds, level):
        """A cymbal that grows and stops short of the accent."""
        x = filtered(noise(self.rng, seconds), "high", [(0, 5200), (seconds, 2800)])
        self.put(shape(x, [(0, 0), (seconds * 0.6, 0.25), (seconds - 0.05, 1), (seconds, 0)]), until - seconds - 0.02,
                 0.1 * level)

    def roll(self, drum, start, end, step, low, high):
        """Strokes that grow or fade from `low` to `high`."""
        count = int(round((end - start) / step))
        for i in range(count):
            drum(start + i * (end - start) / count, (low + (high - low) * i / count) * self.rng.uniform(0.9, 1.05))


def campaign_won(rng):
    """Four bars and a final chord. A calm call, the same a step higher, a climb to the main accent. There the melody
    stands an octave higher over full chords, touches the raised fourth of the other music, and closes with a real
    cadence: fourth, second, held fifth, fifth, home."""
    s = Ceremony(rng)
    main, last = ACCENTS[2], ACCENTS[3]

    s.line(brass, MELODY, (0.25, 0.46), -0.1, 6)
    s.line(brass, SECOND, (0.12, 0.34), 0.3, 5)
    s.line(chip, MELODY, (0.05, 0.13), 0.0)
    s.line(low_brass, BASS, (0.17, 0.3), 0.0)
    for at, length, names in CHORDS:
        start, seconds, full = clock(at), clock(at + length) - clock(at), at >= 16
        for i, name in enumerate(names.split()):
            side = -0.45 + 0.3 * i
            s.put(brass(name, round(seconds * 0.93, 6), 4), start, 0.19 if full else 0.1, side)
            if full:
                s.put(pad(name, round(seconds, 6)), start, 0.1, -side)
        # Trumpets repeat the chord in short notes, more and more of them.
        for offset in (2.5, 3, 3.5) if at in (0, 8) else (1, 1.5) if at >= 16 else ():
            for i, name in enumerate(names.split()[-3:]):
                s.put(brass(name[:-1] + str(int(name[-1]) + 1), 0.09, 6), clock(at + offset), 0.06 + 0.05 * full, 0.5 - 0.2 * i)
        if full:  # broken chords in sixteenths, two octaves up
            tones = [name[:-1] + str(int(name[-1]) + 2) for name in names.split()]
            for i in range(length * 2):
                s.put(chip(tones[(0, 2, 1, 2)[i % 4]], 0.07), clock(at + i / 2), 0.075, 0.5 if i % 2 else -0.5)

    for at, name, level in (
            (0, "F2", 1.1), (3, "F2", 0.4), (4, "D3", 0.6), (6, "C3", 0.6), (7, "C3", 0.4), (7.5, "C3", 0.4),
            (8, "Bb2", 1.6), (11, "Bb2", 0.5), (12, "C3", 0.7),
            (16, "F2", 1.7), (19, "C3", 0.6), (19.5, "C3", 0.6), (20, "G2", 1.1), (23, "G2", 0.6), (23.5, "G2", 0.6),
            (24, "Bb2", 1.1), (26, "G2", 0.8), (27.5, "G2", 0.6), (28, "C3", 1.2), (32, "F2", 1.6)):
        s.timpani(clock(at), name, level)
    s.roll(s.timpani_on("C3"), clock(13), main - 0.05, 0.075, 0.15, 0.8)
    s.roll(s.timpani_on("C3"), clock(29), last - 0.05, 0.075, 0.2, 0.9)
    s.roll(s.timpani_on("F2"), last + 0.16, last + 1.1, 0.08, 0.4, 0.05)
    s.roll(s.snare, clock(12), main - 0.05, 0.0625, 0.15, 1.1)
    s.roll(s.snare, clock(30), last - 0.05, 0.0625, 0.3, 1.2)
    for bar in (16, 24):
        for offset, level in ((0, 1.0), (2, 0.5), (3, 0.4), (3.5, 0.5), (4, 0.8), (5, 0.35), (5.5, 0.4)):
            s.snare(clock(bar + offset), level)
    for at, level in zip(ACCENTS, (0.45, 0.8, 1.1, 1.0)):
        s.crash(at, level)
    s.swell(main, 1.1, 1.0)
    s.swell(last, 0.9, 1.0)
    s.put(tubular("F4"), main, 0.26, -0.3)
    s.put(tubular("C5"), main, 0.2, 0.3)
    for name, side in (("F4", 0.4), ("A4", -0.4), ("C5", 0.2)):  # everybody
        s.put(brass(name, 1.05, 6), main, 0.17, side)

    # The final chord, over all registers, held until the ceremony is over.
    held, release = 1.4, 0.5
    for name, level, edge, side in (
            ("F6", 0.2, 4, -0.1), ("C6", 0.2, 5, 0.3), ("A5", 0.22, 5, -0.4), ("F5", 0.24, 6, 0.1), ("C5", 0.18, 6, 0.4),
            ("A4", 0.17, 6, -0.3), ("F4", 0.16, 5, 0.2), ("C4", 0.15, 5, -0.2), ("F3", 0.14, 5, 0.0)):
        s.put(brass(name, held, edge, release), last, 1.1 * level, side)
    s.put(low_brass("F2", held, release), last, 0.24)
    s.put(low_brass("F3", held, release), last, 0.17)
    s.put(chip("F6", held), last, 0.09)
    for i, name in enumerate(("F4", "A4", "C5", "F5")):
        s.put(pad(name, held), last, 0.1, (-0.6, 0.6, -0.3, 0.3)[i])
    s.put(tubular("F4"), last, 0.24, 0.3)
    s.put(tubular("F5"), last, 0.16, -0.3)
    for i, name in enumerate("F5 A5 C6 F6 A6 C6 F6 A6 C7 A6 C7 F7".split()):
        s.put(chip(name, 0.07), last + 0.075 * (i + 1), 0.07, 0.5 if i % 2 else -0.5)
        s.put(box(name, 1.0), last + 0.075 * (i + 1), 0.05, -0.4 if i % 2 else 0.4)

    ending = [(0, 1), (10.2, 1), (11.3, 0)]
    return [shape(room(x, 1.1, 0.2, 0.6, spread), ending) for x, spread in ((s.left, 0), (s.right, 37))]


# --- Fireworks -------------------------------------------------------------------------------------------------------

def whistle(rng, seconds, top):
    """A rocket on its way up. It goes out shortly before the burst."""
    glide = [(0, top * 0.38), (seconds * 0.7, top * 0.86), (seconds, top)]
    voice = tone("triangle", glide, seconds, 3, 0.012, rng.uniform(15, 19))
    air = filtered(noise(rng, seconds), "band", [(t, f * 1.4) for t, f in glide], 2.5)
    x = [0.5 * a + 0.9 * b for a, b in zip(voice, air)]
    return shape(x, [(0, 0), (seconds * 0.3, 0.35), (seconds * 0.8, 1), (seconds - 0.09, 0.5), (seconds - 0.05, 0)])


def boom(rng, size):
    """Soft and far away: mostly air and a low sine, with some knock for small speakers."""
    seconds = 0.9 * size
    air = filtered(noise(rng, seconds), "low", [(0, 2000), (0.12 * size, 800), (seconds, 250)], 0.8)
    low = tone("sine", [(0, 150 / size ** 0.5), (0.12 * size, 72 / size ** 0.4), (seconds, 48)], seconds)
    pop = filtered(held_noise(rng, 0.2, [(0, 6000), (0.2, 1500)]), "low", 2400)
    out = drive(fade(air, 0.11 * size, 0.003), 1.8)
    add(out, drive(fade(low, 0.12 * size, 0.003), 2.2), 0, 0.8)
    add(out, fade(tone("triangle", [(0, 420), (0.1, 170)], 0.3), 0.05, 0.002), 0, 0.5)
    return add(out, fade(pop, 0.03, 0.002), 0, 0.4)


def crackle(rng, count, seconds):
    """Sparks: tiny clicks of different color, dense at first."""
    out = silence(seconds + 0.05)
    for _ in range(count):
        place = rng.random() ** 1.7
        spark = fade(filtered(noise(rng, 0.03), "band", 2200 * 2.4 ** rng.random(), 1.8), rng.uniform(0.002, 0.006), 0.0005)
        add(out, spark, seconds * place, rng.uniform(0.3, 1.0) * (1 - 0.8 * place))
    return out


def fireworks(rng):
    """Six places in the sky, from left to right. The whistles end where the bursts begin."""
    s = Score(rng, 10.8, 1.0)

    def shot(at, side, size, level, seconds=0.0, top=0.0, sparks=60):
        if seconds:
            s.put(whistle(rng, seconds, top), at - seconds, 0.2 * level, side * 0.8)
        s.put(boom(rng, size), at, 0.8 * level, side * 0.6)
        s.put(crackle(rng, sparks, 0.95 * size), at + 0.1, 0.65 * level, side)
        s.put(crackle(rng, sparks // 2, 0.8 * size), at + 0.2, 0.45 * level, -side * 0.4)

    shot(BURSTS[0], -0.35, 1.2, 1.05, 1.0, 2100, 70)
    shot(BURSTS[1], 0.55, 0.9, 0.7, 0.85, 2450)
    shot(BURSTS[2], -0.6, 1.0, 0.75, 0.9, 1950)
    shot(BURSTS[3], 0.25, 0.9, 0.75, 0.8, 2300)
    shot(BURSTS[4], 0.0, 1.45, 1.1, 0.9, 1850, 110)
    for at, side, seconds, top in ((BURSTS[4], -0.8, 0.72, 2350), (BURSTS[4], 0.8, 0.6, 2700)):
        s.put(whistle(rng, seconds, top), at - seconds, 0.15, side)
    for at, side, size, level in zip(FINALE, (-0.8, 0.75, -0.4, 0.45), (0.7, 0.65, 0.7, 1.1), (1.2, 0.8, 0.7, 0.7)):
        shot(at, side, size, level, sparks=45)
    ending = [(0, 1), (10.3, 1), (11.3, 0)]
    return [shape(room(x, 1.0, 0.16, 0.6, spread), ending) for x, spread in ((s.left, 0), (s.right, 37))]


# Name -> (recipe, average loudness in LUFS, highest peak in dB). Both together must stay below 0 dB.
ALL = {"mus_campaign_won": (campaign_won, -17, -3.5), "sfx_ceremony_fireworks": (fireworks, -26.5, -9)}
