"""Sound effects: toy tanks on a wooden table. Struck wood, metal and air carry the sound, simple waves color it.

A recipe takes a seeded generator and returns a signal. The levels in ALL set the balance of the whole game,
so every sound is meant to be played at 0 dB.
"""
from synth import (add, add_around, around, bar, drive, fade, filtered, held_noise, mix, noise, room, shape, silence, strike,
                   tone)

# Notes used by the bonus sounds. They share F major with the music, so they fit when they overlap.
F4, A4, C5, F5, G5, A5, C6, D6, E6, F6, G6 = (
    349.23, 440.0, 523.25, 698.46, 783.99, 880.0, 1046.5, 1174.66, 1318.51, 1396.91, 1567.98)


def grains(rng, count, start, end, low, high, seconds):
    """Small wooden pieces falling down, fewer and quieter toward the end."""
    out = silence(seconds)
    for _ in range(count):
        place = rng.random() ** 1.5
        modes = bar(low * (high / low) ** rng.random(), 1, rng.uniform(0.007, 0.018))
        add(out, strike(modes, 0.12), start + (end - start) * place, rng.uniform(0.4, 1.0) * (1 - 0.75 * place))
    return out


def bell(freq, decay=0.25):
    """Music box: a clean note with a short metallic edge."""
    return strike([(freq, 1, decay), (freq * 2, 0.22, decay * 0.5), (freq * 5.4, 0.12, 0.03)], decay * 5)


def chip(freq, seconds, decay=0.1):
    """Soft pulse wave, the hint of 8-bit."""
    return fade(tone("pulse", freq, seconds, 8), decay, 0.003)


# --- Shots -----------------------------------------------------------------------------------------------------------

def shot_player(rng, pitch=1.0, length=1.0):
    p = pitch * rng.uniform(0.96, 1.04)
    sweep = tone("pulse", [(0, 880 * p), (0.045, 340 * p), (0.2, 150 * p)], 0.26, 10)
    sweep = fade(filtered(sweep, "low", [(0, 5000), (0.12, 900)]), 0.05 * length)
    thump = drive(fade(tone("sine", [(0, 270 * p), (0.05, 125 * p), (0.25, 75 * p)], 0.26), 0.065 * length), 1.8)
    pop = fade(filtered(noise(rng, 0.08), "band", 1500 * p, 1.0), 0.009)
    wood = strike([(410 * p, 0.35, 0.03), (980 * p, 0.2, 0.015)], 0.2)
    return mix(0.26, (sweep, 0, 1.0), (thump, 0, 0.7), (pop, 0, 0.9), (wood, 0, 1))


def shot_player_fast(rng):
    return shot_player(rng, 1.38, 0.72)


def shot_enemy(rng):
    p = rng.uniform(0.94, 1.06)
    thump = drive(fade(tone("sine", [(0, 200 * p), (0.06, 100 * p)], 0.2), 0.045), 2)
    tube = strike([(265 * p, 0.6, 0.05), (545 * p, 0.45, 0.032), (1150 * p, 0.14, 0.012)], 0.2)
    air = fade(filtered(noise(rng, 0.2), "low", 1100, 1.0), 0.022)
    return mix(0.2, (thump, 0, 0.7), (tube, 0, 1), (air, 0, 0.5))


# --- Hits ------------------------------------------------------------------------------------------------------------

def hit_brick(rng):
    p = rng.uniform(0.92, 1.08)
    knock = strike([(215 * p, 0.7, 0.035), (470 * p, 0.5, 0.025), (890 * p, 0.2, 0.012)], 0.3)
    dust = fade(filtered(filtered(noise(rng, 0.3), "band", 1700 * p, 0.8), "low", 4500), 0.035)
    return mix(0.32, (knock, 0, 1), (dust, 0, 0.55), (grains(rng, 10, 0.012, 0.2, 650, 2100, 0.32), 0, 0.4))


def hit_steel(rng):
    p = rng.uniform(0.95, 1.05)
    ring = strike([(1240 * p, 0.5, 0.11), (1872 * p, 0.34, 0.08), (2641 * p, 0.2, 0.05), (3560 * p, 0.09, 0.03),
                   (335 * p, 0.6, 0.03)], 0.5)
    away = fade(tone("sine", [(0, 2050 * p), (0.3, 1180 * p)], 0.4), 0.07, 0.004)
    click = fade(filtered(noise(rng, 0.04), "band", 3000, 0.8), 0.004)
    return filtered(mix(0.5, (ring, 0, 1), (away, 0.01, 0.25), (click, 0, 0.6)), "low", 6500)


def hit_border(rng):
    dust = fade(filtered(noise(rng, 0.1), "low", 1500), 0.012)
    return mix(0.22, (strike(bar(295, 1, 0.04), 0.22), 0, 1), (strike([(148, 0.7, 0.04)], 0.22), 0, 1), (dust, 0, 0.5))


def hit_armor(rng):
    p = rng.uniform(0.94, 1.06)
    clank = strike([(385 * p, 0.7, 0.12), (611 * p, 0.5, 0.1), (1043 * p, 0.4, 0.07), (1590 * p, 0.22, 0.04),
                    (2380 * p, 0.1, 0.02)], 0.45)
    thump = drive(fade(tone("sine", [(0, 190), (0.08, 95)], 0.3), 0.05), 2)
    bounce = fade(tone("pulse", [(0, 330), (0.09, 494)], 0.2, 7), 0.05, 0.003)
    click = fade(filtered(noise(rng, 0.05), "band", 2200, 0.8), 0.006)
    return mix(0.45, (clank, 0, 0.8), (thump, 0, 0.7), (bounce, 0.02, 0.3), (click, 0, 0.6))


def hit_protection(rng):
    glide = [(0, 430), (0.08, 930), (0.35, 700)]
    body = mix(0.36, (tone("sine", glide, 0.36), 0, 0.7), (tone("triangle", [(t, f * 1.5) for t, f in glide], 0.36), 0, 0.3))
    wobble = tone("sine", 23, 0.36)
    body = fade([v * (1 - 0.35 * (1 + w) / 2) for v, w in zip(body, wobble)], 0.085, 0.002)
    return mix(0.36, (body, 0, 1), (fade(filtered(noise(rng, 0.1), "band", 2600, 1), 0.012), 0, 0.3))


def hit_bullets(rng):
    zap = fade(tone("pulse", [(0, 1500), (0.1, 520)], 0.2, 8), 0.028)
    spark = fade(filtered(noise(rng, 0.1), "band", 2500, 1), 0.012)
    return mix(0.24, (strike([(1560, 0.5, 0.035), (2085, 0.4, 0.03)], 0.24), 0, 1), (zap, 0, 0.5), (spark, 0, 0.7),
               (strike([(240, 0.6, 0.03), (520, 0.4, 0.02)], 0.2), 0, 1))


# --- Explosions ------------------------------------------------------------------------------------------------------

def explosion(rng, seconds, size, pieces):
    """`size` is 1 for an enemy tank. Bigger is lower and longer."""
    decay = 0.13 * size
    blast = filtered(noise(rng, seconds), "low", [(0, 5200), (0.07 * size, 1700), (seconds, 200)], 0.8)
    blast = drive(fade(blast, decay), 2.2)
    chip_noise = filtered(held_noise(rng, seconds, [(0, 7500), (seconds * 0.6, 900)]), "low", 2600)
    boom = tone("sine", [(0, 185 / size ** 0.4), (0.1 * size, 74 / size ** 0.3), (seconds, 45)], seconds)
    knock = tone("triangle", [(0, 430), (0.12, 130)], 0.4)
    out = mix(seconds, (blast, 0, 0.75), (fade(chip_noise, decay * 0.8), 0, 0.35), (drive(fade(boom, decay * 1.2), 3), 0, 0.7),
              (fade(knock, 0.06), 0, 0.5), (grains(rng, pieces, 0.07, seconds * 0.75, 330, 1150, seconds), 0, 0.22))
    return out


def explosion_enemy(rng):
    return room(explosion(rng, 0.65, rng.uniform(0.92, 1.08), 9), 0.3, 0.07, 0.15)


def explosion_player(rng):
    """The blast is followed by a slowly sinking voice."""
    out = add(silence(1.35), explosion(rng, 1.1, 1.5, 14))
    fall = tone("pulse", [(0, 392), (0.22, 370), (0.5, 294), (0.95, 147)], 1.05, 7, 0.02, 6.5)
    fall = shape(filtered(fall, "low", [(0, 2400), (1.0, 700)]), [(0, 0), (0.06, 1), (0.5, 0.7), (1.05, 0)])
    return room(add(out, fall, 0.14, 0.4), 0.4, 0.08, 0.15)


def explosion_base(rng):
    out = silence(2.3)
    add(out, explosion(rng, 2.1, 2.3, 30))
    add(out, explosion(rng, 1.4, 1.5, 12), 0.17, 0.75)
    add(out, explosion(rng, 1.2, 1.9, 8), 0.42, 0.5)
    fall = tone("triangle", [(0, 520), (0.4, 330), (1.5, 82)], 1.6, 9)
    add(out, shape(fall, [(0, 0), (0.05, 1), (1.6, 0)]), 0.05, 0.3)
    # The brass ball of the flagpole drops on the table.
    for at, level in ((0.95, 0.3), (1.2, 0.17), (1.34, 0.09)):
        add(out, strike([(742, 1, 0.12), (1410, 0.6, 0.09), (2230, 0.3, 0.05)] + bar(260, 0.8, 0.03), 0.6), at, level)
    return room(out, 0.6, 0.1, 0.4)


# --- Arrivals and warnings -------------------------------------------------------------------------------------------

def ticks(times, low, high, seconds):
    """Clockwork being wound up."""
    out = silence(seconds)
    for i, at in enumerate(times):
        freq = low * (high / low) ** (i / (len(times) - 1))
        add(out, strike(bar(freq, 1, 0.014) + [(freq * 0.5, 0.6, 0.02)], 0.12), at, 0.6 + 0.4 * i / len(times))
    return out


def enemy_spawn(rng):
    times = [0, 0.1, 0.185, 0.255, 0.315, 0.365, 0.405]
    growl = tone("pulse", [(0, 98), (0.4, 147), (0.6, 139)], 0.6, 9)
    growl = shape(filtered(growl, "low", 1300), [(0, 0.2), (0.4, 1), (0.6, 0)])
    return mix(0.62, (ticks(times, 480, 900, 0.62), 0, 1), (growl, 0, 0.45),
               (strike([(330, 0.8, 0.05), (690, 0.4, 0.03)], 0.2), 0.42, 1))


def player_spawn(rng):
    puff = shape(filtered(noise(rng, 0.4), "band", [(0, 450), (0.3, 1700)], 1.2), [(0, 0.3), (0.12, 1), (0.4, 0)])
    out = mix(0.75, (puff, 0, 0.4))
    for note, at in ((F4, 0), (C5, 0.11), (F5, 0.22)):
        add(out, bell(note, 0.12), at, 0.7)
        add(out, chip(note, 0.3, 0.08), at, 0.3)
    return out


def freeze_end(rng):
    """One second long: starts one second before the enemies move again."""
    times, at, step = [], 0.0, 0.2
    while at < 0.97:
        times.append(at)
        at += step
        step = max(0.04, step * 0.84)
    whir = tone("triangle", [(0, 220), (1.0, 660)], 1.0, 9)
    whir = shape(whir, [(0, 0.1), (0.9, 1), (1.0, 0)])
    return mix(1.0, (ticks(times, 800, 1700, 1.0), 0, 1), (whir, 0, 0.4))


def wall_warning(rng):
    out = silence(0.45)
    for freq, at in ((1108.7, 0), (880.0, 0.13)):
        add(out, strike([(freq, 1, 0.07), (freq * 1.51, 0.3, 0.05), (freq * 2.41, 0.15, 0.03)], 0.3), at, 0.8)
        add(out, chip(freq / 2, 0.2, 0.05), at, 0.45)
    return out


# --- Bonuses ---------------------------------------------------------------------------------------------------------

def bonus_spawn(rng):
    out = silence(0.85)
    for note, at in ((E6, 0), (A5, 0.08), (G6, 0.16), (D6, 0.27)):
        add(out, bell(note, 0.14), at, 0.8)
        add(out, chip(note, 0.2, 0.05), at, 0.18)
    return room(out, 0.4, 0.09, 0.15)


def bonus_taken(rng):
    up = fade(tone("sine", [(0, 420), (0.07, 1046)], 0.2), 0.045, 0.002)
    return mix(0.35, (up, 0, 0.9), (bell(C6, 0.07), 0.05, 0.5), (strike(bar(520, 0.6, 0.02), 0.1), 0, 1))


def bonus_star(rng):
    out = silence(0.8)
    for note, at in ((F5, 0), (C6, 0.08), (A5, 0.16), (F6, 0.24)):
        add(out, bell(note, 0.15), at, 0.7)
        add(out, chip(note, 0.35, 0.09), at, 0.4)
    return out


def bonus_grenade(rng):
    wave = filtered(noise(rng, 0.8), "band", [(0, 260), (0.45, 2600), (0.8, 3200)], 1.1)
    wave = shape(wave, [(0, 0.5), (0.05, 1), (0.8, 0)])
    boom = drive(fade(tone("sine", [(0, 230), (0.2, 88), (0.6, 60)], 0.7), 0.14), 3)
    return mix(0.8, (wave, 0, 0.6), (boom, 0, 0.8), (chip([(0, 700), (0.4, 175)], 0.5, 0.14), 0, 0.3))


def bonus_clock(rng):
    out = silence(1.0)
    for i, at in enumerate((0, 0.13, 0.3, 0.52, 0.8)):
        freq = (1750 if i % 2 == 0 else 1310) * 0.94 ** i
        add(out, strike(bar(freq, 1, 0.022) + [(freq / 2, 0.5, 0.03)], 0.15), at, 1 - 0.12 * i)
    frost = shape(tone("triangle", [(0, 1046.5), (0.8, 523.25)], 0.9, 7, 0.012, 9), [(0, 0.8), (0.9, 0)])
    return add(out, frost, 0, 0.22)


def bonus_shovel(rng):
    scrape = shape(filtered(noise(rng, 0.17), "band", [(0, 1300), (0.15, 2700)], 1.4), [(0, 0.5), (0.1, 1), (0.17, 0)])
    out = mix(0.85, (scrape, 0, 0.8))
    for freq, at in ((523.25, 0.15), (698.46, 0.29)):
        add(out, strike([(freq, 1, 0.13), (freq * 1.59, 0.5, 0.1), (freq * 2.71, 0.35, 0.06), (freq * 4.1, 0.12, 0.03),
                         (freq * 0.4, 0.6, 0.04)], 0.55), at, 0.7)
    return out


def bonus_tank(rng):
    """Two toots of a toy horn."""
    out = silence(0.55)
    for root, at, length in ((F4, 0, 0.09), (F4, 0.14, 0.32)):
        for note, level in ((root, 0.5), (root * 1.5, 0.4)):
            x = filtered(tone("pulse", note, length, 9), "low", 2600)
            add(out, shape(x, [(0, 0), (0.006, 1), (length * 0.6, 0.8), (length, 0)]), at, level)
    return out


def bonus_helmet(rng):
    out = silence(0.9)
    rise = tone("sine", [(0, 349.23), (0.3, 698.46)], 0.85)
    fifth = tone("triangle", [(0, 523.25), (0.3, 1046.5)], 0.85, 5)
    wobble = tone("sine", 13, 0.85)
    body = [(0.6 * a + 0.4 * b) * (1 - 0.3 * (1 + w) / 2) for a, b, w in zip(rise, fifth, wobble)]
    add(out, shape(body, [(0, 0.35), (0.03, 0.6), (0.3, 1), (0.85, 0)]), 0, 0.7)
    return add(out, bell(F6, 0.1), 0.3, 0.25)


def bonus_lost(rng):
    """An enemy has the bonus: the pickup turned around. Three quick notes tumble down in minor, a toy horn sags below them."""
    drop = fade(tone("sine", [(0, 1046.5), (0.09, 380)], 0.2), 0.05, 0.002)
    out = mix(0.75, (drop, 0, 0.45), (strike(bar(390, 0.6, 0.02), 0.1), 0, 0.8))
    for note, at in ((C6, 0), (A5 * 2 ** (-1 / 12), 0.075), (F5, 0.15)):
        add(out, bell(note, 0.07), at, 0.5)
        add(out, chip(note, 0.2, 0.05), at, 0.6)
    # The two voices are a tritone apart and stay it while they slide.
    for top, level in ((493.88, 0.75), (349.23, 0.5)):
        horn = tone("pulse", [(0, top), (0.16, top * 0.97), (0.5, top * 0.56)], 0.5, 10, 0.02, 11)
        horn = filtered(horn, "low", [(0, 3600), (0.5, 1100)])
        add(out, shape(horn, [(0, 0), (0.006, 1), (0.2, 0.85), (0.5, 0)]), 0.235, level)
    return out


def life_gained(rng):
    out = silence(1.25)
    for note, below, at in ((A5, F5, 0), (F5, C5, 0.12), (D6, A5, 0.24), (C6, G5, 0.42), (F6, A5, 0.54)):
        long = at > 0.5
        add(out, bell(note, 0.22 if long else 0.12), at, 0.7)
        add(out, chip(note, 0.6, 0.16 if long else 0.08), at, 0.35)
        add(out, chip(below, 0.6, 0.16 if long else 0.08), at, 0.25)
    return out


def life_taken(rng):
    """The last leap of `life_gained`, a fourth, passed from one player to the other: it falls away high up as a bell,
    slides down, and rises again an octave lower on a toy horn."""
    out = silence(0.92)
    for note, at in ((F6, 0), (C6, 0.09)):
        add(out, bell(note, 0.08), at, 0.75)
        add(out, chip(note, 0.25, 0.05), at, 0.35)
    slide = tone("triangle", [(0, C6), (0.2, C5)], 0.2, 5)
    add(out, shape(slide, [(0, 0), (0.03, 0.8), (0.15, 1), (0.2, 0)]), 0.17, 0.4)
    for note, at, length in ((C5, 0.37, 0.1), (F5, 0.49, 0.36)):
        for voice, level in ((note, 0.6), (note * 1.5 if note == C5 else note * 1.25, 0.35)):
            horn = filtered(tone("pulse", voice, length, 9), "low", 3000)
            add(out, shape(horn, [(0, 0), (0.006, 1), (length * 0.4, 0.75), (length, 0)]), at, level)
        add(out, strike(bar(note, 0.6, 0.04), 0.25), at, 0.7)
    return out


# --- Pause -----------------------------------------------------------------------------------------------------------

def _two_notes(first, second):
    out = silence(0.36)
    for note, at in ((first, 0), (second, 0.1)):
        add(out, strike(bar(note, 0.8, 0.04), 0.25), at)
        add(out, chip(note, 0.2, 0.05), at, 0.4)
    return out


def pause(rng):
    return _two_notes(C5, F4)


def resume(rng):
    return _two_notes(F4, C5)


# --- Tanks -----------------------------------------------------------------------------------------------------------

def ice_slide(rng):
    """As long as the slide over one tile."""
    air = filtered(noise(rng, 0.46), "band", [(0, 3300), (0.4, 1900)], 1.6)
    glass = tone("sine", [(0, 1480), (0.4, 1110)], 0.46, 1, 0.015, 17)
    return shape(mix(0.46, (air, 0, 0.7), (glass, 0, 0.12)), [(0, 0.3), (0.04, 1), (0.25, 0.7), (0.46, 0)])


def engine(rng, seconds, count, modes, puff, uneven, layers):
    """Loop of `count` strokes. `uneven` is the loudness of successive strokes, `layers` are (wave, hertz, level)."""
    out = silence(seconds)
    for i in range(count):
        at = seconds * i / count + rng.uniform(0, 0.0015)
        stroke = strike(modes, 0.35)
        add(stroke, fade(filtered(noise(rng, 0.08), "low", 1300), 0.012), 0, puff)
        add_around(out, stroke, at, uneven[i % len(uneven)] * rng.uniform(0.94, 1.06))
    for kind, freq, level in layers:
        whole = round(freq * seconds) / seconds  # full periods only, or the joint would click
        add(out, around(tone(kind, whole, seconds, 8), lambda x: filtered(x, "low", 900)), 0, level)
    return out


BODY = [(88, 0.6, 0.05), (178, 0.8, 0.035), (268, 0.75, 0.03), (415, 0.45, 0.02), (630, 0.2, 0.012)]


def scaled(modes, pitch, decay=1.0):
    return [(f * pitch, level, d * decay) for f, level, d in modes]


def engine_player_idle(rng):
    return engine(rng, 2.4, 24, BODY, 0.12, (1, 0.72, 0.88, 0.66), [("triangle", 110, 0.05)])


def engine_player_drive(rng):
    out = engine(rng, 2.0, 36, scaled(BODY, 1.22, 0.8), 0.15, (1, 0.82, 0.92, 0.78),
                 [("saw", 91, 0.1), ("triangle", 182.5, 0.08)])
    for i in range(24):  # wooden tracks
        freq = (860, 1010, 920)[i % 3]
        add_around(out, strike(bar(freq, 1, 0.008), 0.06), i / 12 + rng.uniform(0, 0.004), 0.1 * rng.uniform(0.7, 1))
    return out


PURR = [(205, 0.6, 0.03), (392, 0.6, 0.022), (735, 0.22, 0.012)]


def engine_enemy(rng):
    return engine(rng, 2.5, 35, PURR, 0.08, (1, 0.8), [("triangle", 146, 0.1)])


def engine_enemy_fast(rng):
    return engine(rng, 1.8, 41, scaled(PURR, 1.3, 0.75), 0.06, (1, 0.85, 0.9), [("triangle", 235, 0.14), ("saw", 117.5, 0.05)])


def engine_enemy_armored(rng):
    return engine(rng, 3.2, 29, scaled(PURR, 0.74, 1.4), 0.14, (1, 0.7, 0.85, 0.7), [("saw", 82, 0.1)])


# Name -> (recipe, loudness of the loudest 0.1 s in LUFS). A recipe with variants gets a number at the end.
ALL = {
    "shot_player": (shot_player, -16.5, 3), "shot_player_fast": (shot_player_fast, -17, 3), "shot_enemy": (shot_enemy, -22, 3),
    "hit_brick": (hit_brick, -21, 3), "hit_steel": (hit_steel, -21.5, 2), "hit_border": (hit_border, -24, 1),
    "hit_armor": (hit_armor, -17.5, 2), "hit_protection": (hit_protection, -21, 1), "hit_bullets": (hit_bullets, -20.5, 1),
    "explosion_enemy": (explosion_enemy, -14.5, 3), "explosion_player": (explosion_player, -12.5, 1),
    "explosion_base": (explosion_base, -10.5, 1),
    "enemy_spawn": (enemy_spawn, -18.5, 1), "player_spawn": (player_spawn, -18, 1),
    "freeze_end": (freeze_end, -18, 1), "wall_warning": (wall_warning, -17, 1),
    "bonus_spawn": (bonus_spawn, -16.5, 1), "bonus_taken": (bonus_taken, -18.5, 1), "bonus_star": (bonus_star, -17, 1),
    "bonus_grenade": (bonus_grenade, -16, 1), "bonus_clock": (bonus_clock, -17, 1), "bonus_shovel": (bonus_shovel, -17, 1),
    "bonus_tank": (bonus_tank, -17.5, 1), "bonus_helmet": (bonus_helmet, -17.5, 1), "life_gained": (life_gained, -15.5, 1),
    "bonus_lost": (bonus_lost, -15.5, 1), "life_taken": (life_taken, -16, 1),
    "pause": (pause, -20, 1), "resume": (resume, -20, 1), "ice_slide": (ice_slide, -25, 1),
}
# Loops, by average loudness.
LOOPS = {
    "engine_player_idle": (engine_player_idle, -33), "engine_player_drive": (engine_player_drive, -28.5),
    "engine_enemy": (engine_enemy, -34), "engine_enemy_fast": (engine_enemy_fast, -34.5),
    "engine_enemy_armored": (engine_enemy_armored, -33),
}
