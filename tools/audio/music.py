"""Music: a toy orchestra of marimba, music box, soft pulse wave and wooden percussion, in 6/8.

All five pieces grow from one motif of our own: a long note, a fall by a fifth, a step up (C, F, G), then a leap to
the raised fourth B. Notes are written as "C5:3": pitch and length in eighths, "-" is a rest.
"""
import functools

from synth import (add, bar, drive, fade, filtered, gain, noise, room, samples, shape, silence, strike, tone, wrap)

STEPS = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}


def pitch(name):
    step = STEPS[name[0]] + (name[1] == "b" and -1 or 0) + 12 * (int(name[-1]) - 4)
    return 440 * 2 ** (step / 12)


# --- Instruments. Cached: many notes repeat. -------------------------------------------------------------------------

@functools.lru_cache(maxsize=None)
def marimba(name, seconds):
    f = pitch(name)
    decay = min(0.5, 0.22 * (440 / f) ** 0.6)
    return strike([(f, 1, decay), (f * 3.93, 0.22, 0.05), (f * 9.2, 0.06, 0.015)], decay * 6)


@functools.lru_cache(maxsize=None)
def box(name, seconds):
    f = pitch(name)
    return strike([(f, 0.8, 0.45), (f * 2, 0.25, 0.25), (f * 5.4, 0.1, 0.05)], 2.2)


@functools.lru_cache(maxsize=None)
def lead(name, seconds):
    x = filtered(tone("pulse", pitch(name), seconds + 0.08, 9, 0.006), "low", 3200)
    return shape(x, [(0, 0), (0.012, 1), (0.15, 0.7), (seconds, 0.5), (seconds + 0.08, 0)])


@functools.lru_cache(maxsize=None)
def bass(name, seconds):
    x = drive(gain(tone("triangle", pitch(name), seconds + 0.06, 9), 0.8), 1.5)
    return shape(x, [(0, 0), (0.008, 1), (0.12, 0.7), (seconds * 0.8, 0.5), (seconds + 0.06, 0)])


@functools.lru_cache(maxsize=None)
def pad(name, seconds):
    f = pitch(name)
    x = [a + b for a, b in zip(tone("triangle", f * 0.998, seconds + 0.3, 7), tone("triangle", f * 1.002, seconds + 0.3, 7))]
    return shape(x, [(0, 0), (0.12, 0.6), (seconds, 0.5), (seconds + 0.3, 0)])


class Score:
    """Two channels and a tempo. `beat` is the length of an eighth in seconds."""

    def __init__(self, rng, seconds, beat):
        self.left, self.right = silence(seconds), silence(seconds)
        self.beat, self.rng = beat, rng

    def put(self, x, at, level, side=0.0):
        """`at` is in eighths, `side` goes from -1 (left) to 1 (right)."""
        add(self.left, x, at * self.beat, level * ((1 - side) / 2) ** 0.5)
        add(self.right, x, at * self.beat, level * ((1 + side) / 2) ** 0.5)

    def play(self, instrument, text, at, level, side=0.0):
        for word in text.split():
            name, length = word.split(":")
            if name != "-":
                self.put(instrument(name, round(int(length) * self.beat, 6)), at, level, side)
            at += int(length)
        return at

    def chord(self, instrument, names, at, length, level, side=0.0):
        for i, name in enumerate(names.split()):
            self.put(instrument(name, round(length * self.beat, 6)), at, level, side + (i - 1) * 0.25)

    def drum(self, at, level=1.0):
        x = fade(tone("sine", [(0, 150), (0.05, 82), (0.2, 62)], 0.25), 0.07)
        self.put(drive(x, 2), at, 0.35 * level)

    def block(self, at, level=1.0, freq=760):
        self.put(strike(bar(freq, 1, 0.025), 0.15), at, 0.16 * level, 0.35)

    def shaker(self, at, level=1.0):
        self.put(fade(filtered(noise(self.rng, 0.08), "band", 5200, 0.9), 0.018, 0.004), at, 0.12 * level, -0.35)

    def cymbal(self, at, level=1.0):
        x = filtered(noise(self.rng, 1.2), "high", 4200)
        self.put(fade(x, 0.28, 0.003), at, 0.09 * level, 0.15)

    def mixed(self, wet=0.13):
        return [room(self.left, 0.7, wet, 0.4), room(self.right, 0.7, wet, 0.4, 37)]


def stage_start(rng):
    """The motif as a question: it ends open, with a leap up, and leaves the answer to the battle."""
    s = Score(rng, 3.5, 0.185)
    for instrument, level in ((marimba, 0.5), (lead, 0.2)):
        s.play(instrument, "C5:3 F4:2 G4:1 B4:2 A4:1 D5:3 C5:1 A4:1 G4:1 F5:4", 0, level, -0.1)
    s.play(bass, "F2:3 C3:3 G2:3 Bb2:3 C3:3 F2:4", 0, 0.32)
    for names, at in (("F4 A4 C5", 0), ("F4 G4 B4", 6), ("F4 Bb4 D5", 9), ("E4 G4 Bb4", 12), ("F4 A4 C5", 15)):
        s.chord(marimba, names, at + 1, 1, 0.12, 0.3)
        s.chord(marimba, names, at + 2, 1, 0.12, 0.3)
    for at in (0, 6, 12, 15):
        s.drum(at)
    for at in (3, 9, 14):
        s.block(at)
    for at in range(16):
        s.shaker(at, 1.0 if at % 3 == 2 else 0.5)
    return s.mixed()


def victory(rng):
    """The motif turned upward: it climbs to a wide final chord."""
    s = Score(rng, 5.3, 0.17)
    melody = "C5:3 F5:2 E5:1 D5:3 F5:2 D5:1 G5:2 E5:1 C5:2 E5:1 A5:7"
    for instrument, level in ((marimba, 0.45), (lead, 0.22), (box, 0.16)):
        s.play(instrument, melody, 0, level, -0.1)
    s.play(lead, "A4:3 A4:2 C5:1 Bb4:3 Bb4:2 Bb4:1 B4:2 G4:1 G4:2 Bb4:1 F5:7", 0, 0.12, 0.35)
    s.play(bass, "F2:3 C3:3 Bb2:3 F2:3 G2:3 C3:3 F2:7", 0, 0.32)
    for names, at in (("F4 A4 C5", 0), ("F4 A4 C5", 3), ("F4 Bb4 D5", 6), ("F4 Bb4 D5", 9), ("F4 G4 B4", 12), ("E4 G4 Bb4", 15)):
        s.chord(marimba, names, at + 1, 1, 0.1, 0.3)
        s.chord(marimba, names, at + 2, 1, 0.1, 0.3)
        s.drum(at, 0.8)
        s.block(at + 2, 0.8)
    s.chord(pad, "F3 A3 C4 F4", 18, 7, 0.1)
    s.play(box, "C5:1 F5:1 A5:1 C6:1 A5:1 F6:4", 19, 0.16, 0.4)
    s.drum(18, 1.3)
    for at in range(19):
        s.shaker(at, 1.0 if at % 3 == 2 else 0.5)
    return s.mixed(0.16)


CAMPAIGN_MELODY = """
C5:3 F4:2 G4:1     B4:3 A4:2 C5:1        D5:3 F5:2 D5:1     C5:2 E5:1 G5:3
D5:2 Bb4:1 F5:3    E5:2 C5:1 G5:3        Gb5:2 D5:1 A5:3    A5:1 Gb5:1 A5:1 C6:2 A5:1
D6:3 G5:2 A5:1     Db6:3 B5:2 A5:1       E6:3 G5:2 C6:1
"""
# The melody without its peaks: a second voice, and in the last part the same melody an octave lower.
CAMPAIGN_SECOND = """
A4:3 C4:2 E4:1     G4:3 F4:2 A4:1        Bb4:3 D5:2 Bb4:1   G4:2 C5:1 E5:3
Bb4:2 F4:1 D5:3    C5:2 G4:1 E5:3        D5:2 A4:1 Gb5:3    Gb5:1 D5:1 Gb5:1 A5:2 Gb5:1
D5:3 G4:2 A4:1     Db5:3 B4:2 A4:1       E5:3 G4:2 C5:1
"""
# Two bass notes and a chord for every bar.
CAMPAIGN_CHORDS = (
    ("F2", "C3", "F4 A4 C5"), ("G2", "D3", "F4 G4 B4"), ("Bb2", "F2", "F4 Bb4 D5"), ("C3", "G2", "E4 G4 C5"),
    ("Bb2", "D3", "F4 Bb4 D5"), ("C3", "E3", "E4 G4 C5"), ("D3", "Gb3", "D4 Gb4 A4"), ("D3", "D2", "Gb4 A4 C5"),
    ("G2", "D3", "G4 B4 D5"), ("A2", "E3", "G4 A4 Db5"), ("C3", "G2", "G4 C5 E5"),
)


def campaign_won(rng):
    """The menu theme comes home: the motif in F, a climb over four bars, the motif a tone higher with everybody, a broad end."""
    s = Score(rng, 14.5, 0.15)
    lines, seconds = CAMPAIGN_MELODY.split("\n"), CAMPAIGN_SECOND.split("\n")
    for part in range(3):
        at, full = part * 24, part == 2
        s.play(marimba, lines[part + 1], at, (0.45, 0.4, 0.5)[part], -0.1)
        s.play(lead, lines[part + 1], at, (0.16, 0.14, 0.17)[part], -0.1)
        s.play(lead, seconds[part + 1], at, (0.08, 0.08, 0.24)[part], 0.35)
        if part:
            s.play(box, lines[part + 1], at, 0.1 + 0.06 * full, 0.2)
        if full:
            s.play(marimba, seconds[part + 1], at, 0.3, 0.15)
    for number, (low, high, names) in enumerate(CAMPAIGN_CHORDS):
        at, grow = number * 6, 0.6 + 0.05 * number
        s.play(bass, "%s:3 %s:3" % (low, high), at, 0.32 if number >= 8 else 0.28)
        for offset in (1, 2, 4, 5):
            s.chord(marimba, names, at + offset, 1, 0.12 * grow, 0.3)
        if number >= 4:
            s.chord(pad, names, at, 6, 0.06 * grow)
        s.drum(at, grow)
        if number >= 4:
            s.drum(at + 3, 0.7 * grow)
        s.block(at + 2, 0.8 * grow)
        s.block(at + 5, 0.6 * grow, 640)
        for step in range(6):
            s.shaker(at + step, (1.0 if step % 3 == 2 else 0.5) * grow)
    for step in range(5):  # a roll into the last part
        s.drum(43 + step, 0.25 + 0.1 * step)
    s.cymbal(48, 0.8)

    # The last bars are broader. Places are counted in the new, longer eighths from here on.
    at = 66 * s.beat / 0.18
    s.beat = 0.18
    ending = "B5:2 C6:1 D6:2 Gb6:1 G6:3"
    for instrument, level in ((marimba, 0.5), (lead, 0.17), (box, 0.18)):
        s.play(instrument, ending, at, level, -0.1)
    s.play(lead, "G5:2 A5:1 B5:2 C6:1 B5:3", at, 0.12, 0.35)
    s.play(lead, "B4:2 C5:1 D5:2 Gb5:1 G5:3", at, 0.24, 0.1)
    s.play(bass, "D3:3 D2:3 G2:3 D3:3", at, 0.32)
    s.chord(pad, "G4 B4 D5", at, 3, 0.07)
    s.chord(pad, "Gb4 A4 C5", at + 3, 3, 0.08)
    s.chord(pad, "G3 B3 D4 G4", at + 6, 6, 0.12)
    for offset, level in ((0, 1.1), (3, 0.8), (4, 0.6), (5, 0.8), (6, 1.3), (9, 0.5), (10, 0.6), (11, 0.8)):
        s.drum(at + offset, level)
    s.cymbal(at + 6, 0.7)
    # The first notes of the motif once more, as an echo. The raised fourth is gone: the last leap ends in the home chord.
    s.play(box, "D6:1 G5:1 A5:1 B5:1", at + 8, 0.17, 0.35)
    s.play(marimba, "D5:1 G4:1 A4:1 B4:1", at + 8, 0.3, -0.2)
    at += 12
    s.put(bass("G2", 1.6), at, 0.42)
    s.chord(marimba, "G4 B4 D5 G5", at, 1, 0.36)
    s.play(box, "D5:1 G5:1 B5:1 D6:1 G6:4", at, 0.2, 0.35)
    s.chord(lead, "B4 D5 G5", at, 8, 0.2)
    s.chord(pad, "G3 B3 D4 G4", at, 8, 0.14)
    s.drum(at, 1.5)
    s.block(at, 1.0)
    s.cymbal(at, 1.0)
    return s.mixed(0.16)


def defeat(rng):
    """The motif in minor, a music box that runs down."""
    s = Score(rng, 4.3, 0.24)
    s.play(marimba, "C5:3 Ab4:2 G4:1 F4:3 Db4:2 E4:1", 0, 0.45, -0.1)
    s.play(lead, "C5:3 Ab4:2 G4:1 F4:3 Db4:2 E4:1", 0, 0.13, -0.1)
    s.play(bass, "F2:6 Db3:3 C3:3", 0, 0.3)
    s.chord(pad, "F3 Ab3 C4", 0, 6, 0.09)
    s.chord(pad, "F3 Ab3 Db4", 6, 3, 0.09)
    s.chord(pad, "E3 G3 Bb3", 9, 3, 0.09)
    # The last bar slows down: steps in eighths grow.
    s.put(marimba("F4", 1.0), 12.3, 0.45, -0.1)
    s.put(bass("F2", 0.96), 12.3, 0.3)
    s.chord(pad, "F3 Ab3 C4", 12.3, 4, 0.09)
    s.put(box("C5", 1.0), 13.5, 0.16, 0.3)
    s.put(box("Ab4", 1.0), 14.9, 0.13, 0.3)
    s.drum(0, 0.8)
    s.drum(6, 0.6)
    s.drum(12.3, 0.8)
    return s.mixed(0.18)


MENU_BARS = 24
MENU_MELODY = """
C5:3 F4:2 G4:1   B4:3 A4:2 G4:1    D5:4 C5:2            A4:3 -:3
A4:2 D5:1 F5:3   E5:2 D5:1 B4:3    D5:2 Bb4:1 F4:3      G4:5 -:1
F5:3 D5:2 E5:1   C5:3 A4:3         Bb4:2 C5:1 D5:2 F5:1  C5:4 -:2
Bb4:3 G4:2 A4:1  A4:2 F4:1 D4:3    G4:2 Bb4:1 Eb5:3     E5:2 D5:1 C5:2 -:1
C5:3 F4:2 G4:1   B4:3 D5:2 B4:1    D5:2 F5:1 D5:2 C5:1  E5:3 C5:3
F5:3 A4:2 D5:1   Bb4:2 A4:1 G4:2 E4:1  F4:5 -:1         -:6
"""
MENU_CHORDS = """F G Bb F Dm G Bb C  Dm Am Bb F Gm Dm Eb C  F G Bb Am Dm GmC F C""".split()
VOICES = {
    "F": ("F2", "C3", "F4 A4 C5"), "G": ("G2", "D3", "F4 G4 B4"), "Bb": ("Bb2", "F2", "F4 Bb4 D5"), "Dm": ("D3", "A2", "F4 A4 D5"),
    "C": ("C3", "G2", "E4 G4 Bb4"), "Am": ("A2", "E3", "E4 A4 C5"), "Gm": ("G2", "D3", "G4 Bb4 D5"), "Eb": ("Eb3", "Bb2", "G4 Bb4 Eb5"),
    "GmC": ("G2", "C3", "E4 G4 Bb4"),
}


def menu(rng):
    """24 bars, 32 seconds. The tail of the last bar is folded onto the first one."""
    beat = 2 / 9
    s = Score(rng, MENU_BARS * 6 * beat + 2.6, beat)
    if s.play(marimba, MENU_MELODY, 0, 0.42, -0.12) != MENU_BARS * 6:
        raise ValueError("the melody does not fill its bars")
    # The pulse wave takes over in the middle part, the music box joins at the end.
    words = MENU_MELODY.split("\n")
    s.play(lead, " ".join(words[3:5]), 48, 0.15, -0.12)
    s.play(box, " ".join(words[5:7]), 96, 0.12, 0.3)
    for number, name in enumerate(MENU_CHORDS):
        at, (low, high, names) = number * 6, VOICES[name]
        s.play(bass, "%s:3 %s:3" % (low, high), at, 0.26)
        for offset, level in ((1, 0.09), (2, 0.11), (4, 0.09), (5, 0.11)):
            s.chord(marimba, names, at + offset, 1, level, 0.3)
        if 8 <= number < 16:
            s.chord(pad, names, at, 6, 0.045)
        s.drum(at, 0.6)
        s.block(at + 3, 0.6, 760 if number % 2 else 640)
        for step in range(6):
            s.shaker(at + step, 0.8 if step % 3 == 2 else 0.35)
    s.play(box, "C6:1 A5:1 G5:1 E5:2 G5:1", 138, 0.13, 0.3)
    return [wrap(x, samples(MENU_BARS * 6 * beat)) for x in s.mixed()]


# Name -> (recipe, average loudness in LUFS, loop)
ALL = {
    "stage_start": (stage_start, -18, False), "victory": (victory, -17.5, False), "defeat": (defeat, -19, False),
    "campaign_won": (campaign_won, -17.5, False), "menu": (menu, -21, True),
}
