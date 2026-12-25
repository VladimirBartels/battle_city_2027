"""Small synthesizer in plain Python. A signal is a list of floats at 44.1 kHz, a stereo signal a pair of them.

Frequencies and cutoffs are a number or a glide: a list of (seconds, hertz) points joined exponentially.
"""
import array
import functools
import math
import sys
import wave

RATE = 44100
TAU = 2 * math.pi


def samples(seconds):
    return int(round(seconds * RATE))


def db(value):
    return 10 ** (value / 20)


# --- Sources ---------------------------------------------------------------------------------------------------------

@functools.lru_cache(maxsize=None)
def _table(kind, harmonics):
    """One period made of a limited number of harmonics, so nothing aliases and nothing is shrill."""
    size, parts = 2048, []
    for n in range(1, harmonics + 1):
        if kind == "triangle":
            a = 0 if n % 2 == 0 else (-1) ** (n // 2) * 0.81 / n ** 2
        elif kind == "square":
            a = 0 if n % 2 == 0 else 1.0 / n
        elif kind == "pulse":
            a = 0.9 * math.sin(math.pi * n / 4) / n
        else:
            a = 0.6 / n
        x = math.pi * n / (harmonics + 1)
        if a:
            parts.append((n, a * math.sin(x) / x))
    table = [sum(a * math.sin(TAU * n * i / size) for n, a in parts) for i in range(size)]
    return table + table[:1]


def curve(points, count, step=1):
    """Values of a glide at every `step`-th sample."""
    if not isinstance(points, (list, tuple)):
        return [points] * (count // step + 1)
    out, value = [], points[0][1]
    for (t1, v1), (t2, v2) in zip(points, points[1:]):
        length = max(1, samples(t2 - t1) // step)
        ratio, value = (v2 / v1) ** (1.0 / length), v1
        for _ in range(length):
            out.append(value)
            value *= ratio
    out += [points[-1][1]] * max(0, count // step + 1 - len(out))
    return out


def tone(kind, freq, seconds, harmonics=10, vibrato=0.0, rate=5.5):
    """Oscillator: sine, triangle, square, pulse (a quarter wide) or saw. `vibrato` is a share of the frequency."""
    count = samples(seconds)
    freqs = curve(freq, count)
    if vibrato:
        w = TAU * rate / RATE
        freqs = [f * (1 + vibrato * min(1.0, i / 9000) * math.sin(w * i)) for i, f in enumerate(freqs)]
    if kind == "sine":
        harmonics = 1
        kind = "saw"
        scale = 1 / 0.6 * math.pi / 2  # undoes the weight of the first harmonic in the table
    else:
        scale = 1.0
    table = _table(kind, max(1, min(harmonics, int(15000 / max(freqs[:count])))))
    size = 2048.0
    step, position, out = size / RATE, 0.0, []
    push = out.append
    for f in freqs[:count]:
        i = int(position)
        a = table[i]
        push(scale * (a + (table[i + 1] - a) * (position - i)))
        position += f * step
        if position >= size:
            position -= size
    return out


def noise(rng, seconds):
    r = rng.random
    return [2 * r() - 1 for _ in range(samples(seconds))]


def held_noise(rng, seconds, rate):
    """Noise that keeps each value for a while, the coarse hiss of an old sound chip."""
    count = samples(seconds)
    out, phase, value = [], 1.0, 0.0
    for f in curve(rate, count)[:count]:
        phase += f / RATE
        if phase >= 1:
            phase -= 1
            value = 2 * rng.random() - 1
        out.append(value)
    return out


def strike(modes, seconds):
    """A struck object: decaying sines. A mode is (hertz, level, seconds until 1/e)."""
    count = samples(seconds)
    out = [0.0] * count
    for freq, level, decay in modes:
        if freq > 16000:
            continue
        r, w = math.exp(-1 / (decay * RATE)), TAU * freq / RATE
        a, b = 2 * r * math.cos(w), -r * r
        y1, y2 = 0.0, -level * math.sin(w) / r
        for i in range(min(count, int(decay * RATE * 9))):
            y = a * y1 + b * y2
            y2, y1 = y1, y
            out[i] += y
    return out


def bar(freq, level, decay):
    """Modes of a loose wooden bar."""
    return [(freq, level, decay), (freq * 2.76, level * 0.45, decay * 0.45), (freq * 5.4, level * 0.18, decay * 0.2)]


# --- Processing ------------------------------------------------------------------------------------------------------

def gain(x, level):
    return [v * level for v in x]


def fade(x, decay, attack=0.001):
    """Percussive envelope: a short attack, then an exponential decay."""
    r, level, rise = math.exp(-1 / (decay * RATE)), 1.0, max(1, samples(attack))
    out = []
    for i, v in enumerate(x):
        if i < rise:
            out.append(v * i / rise)
        else:
            out.append(v * level)
            level *= r
    return out


def shape(x, points):
    """Envelope from (seconds, level) points joined by lines."""
    out = []
    for (t1, v1), (t2, v2) in zip(points, points[1:]):
        a, b = samples(t1), samples(t2)
        for i in range(a, min(b, len(x))):
            out.append(x[i] * (v1 + (v2 - v1) * (i - a) / (b - a)))
    return out + [v * points[-1][1] for v in x[len(out):]]


def drive(x, amount):
    """Soft saturation. It adds overtones, so that low sounds are heard on small speakers too."""
    t, scale = math.tanh, 1 / math.tanh(amount)
    return [t(amount * v) * scale for v in x]


def filtered(x, kind, cutoff, q=0.707):
    """State variable filter: low, high or band."""
    step = 16
    cutoffs = curve(cutoff, len(x), step)
    s1 = s2 = 0.0
    k = 1 / q
    out, last = [], None
    push = out.append
    for block in range(0, len(x), step):
        f = cutoffs[block // step]
        if f != last:
            g = math.tan(math.pi * min(f, 18000) / RATE)
            a1 = 1 / (1 + g * (g + k))
            a2, a3, last = g * a1, g * g * a1, f
        for v in x[block:block + step]:
            v3 = v - s2
            v1 = a1 * s1 + a2 * v3
            v2 = s2 + a2 * s1 + a3 * v3
            s1, s2 = 2 * v1 - s1, 2 * v2 - s2
            push(v2 if kind == "low" else k * v1 if kind == "band" else v - k * v1 - v2)
    return out


def room(x, seconds=0.35, wet=0.12, tail=0.25, spread=0):
    """Short reflections of a wooden box. The result is longer by `tail`."""
    dry = x + [0.0] * samples(tail)
    total = [0.0] * len(dry)
    for delay in (1031, 1327, 1523, 1801):
        delay += spread
        feedback = 10 ** (-3 * delay / RATE / seconds)
        line, i, soft = [0.0] * delay, 0, 0.0
        for n, v in enumerate(dry):
            y = line[i]
            soft += 0.45 * (y - soft)
            line[i] = v + soft * feedback
            i = i + 1 if i + 1 < delay else 0
            total[n] += y
    for delay in (347 + spread, 113):
        line, i = [0.0] * delay, 0
        for n, v in enumerate(total):
            y = line[i]
            w = v + 0.6 * y
            line[i] = w
            i = i + 1 if i + 1 < delay else 0
            total[n] = y - 0.6 * w
    return [a + wet * b for a, b in zip(dry, total)]


# --- Assembly --------------------------------------------------------------------------------------------------------

def silence(seconds):
    return [0.0] * samples(seconds)


def add(target, x, at=0.0, level=1.0):
    """Mixes `x` into `target` in place. What does not fit is cut off."""
    start = samples(at)
    end = min(len(target), start + len(x))
    target[start:end] = [a + level * b for a, b in zip(target[start:end], x)]
    return target


def add_around(target, x, at=0.0, level=1.0):
    """Mixes into a loop: what runs past the end continues at the beginning."""
    size, start = len(target), samples(at)
    for i, v in enumerate(x):
        target[(start + i) % size] += level * v
    return target


def wrap(x, count):
    """Folds the tail back onto the beginning, which makes a seamless loop of `count` samples."""
    out = x[:count]
    for i in range(count, len(x)):
        out[i % count] += x[i]
    return out


def around(x, process):
    """Runs a filter over a loop in its steady state, so that the joint stays seamless."""
    return process(x + x)[len(x):]


def mix(seconds, *layers):
    """Layers are (signal, start in seconds, level)."""
    out = silence(seconds)
    for x, at, level in layers:
        add(out, x, at, level)
    return out


# --- Levels ----------------------------------------------------------------------------------------------------------

def _biquad(x, b0, b1, b2, a1, a2):
    s1 = s2 = 0.0
    out = []
    push = out.append
    for v in x:
        y = b0 * v + s1
        s1 = b1 * v - a1 * y + s2
        s2 = b2 * v - a2 * y
        push(y)
    return out


def k_weighted(x):
    """The two filters of ITU-R BS.1770, calculated for 44.1 kHz."""
    k, q, vh = math.tan(math.pi * 1681.974450955533 / RATE), 0.7071752369554196, db(3.999843853973347)
    vb, a0 = vh ** 0.4996667741545416, 1 + k / q + k * k
    x = _biquad(x, (vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0,
                2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0)
    k, q = math.tan(math.pi * 38.13547087602444 / RATE), 0.5003270373238773
    a0 = 1 + k / q + k * k
    return _biquad(x, 1, -2, 1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0)


def powers(x, window, hop):
    """Mean power in windows given in seconds. A shorter signal counts as one window padded with silence."""
    size, step = samples(window), samples(hop)
    total, sums = 0.0, [0.0]
    for v in x:
        total += v * v
        sums.append(total)
    return [(sums[min(i + size, len(x))] - sums[i]) / size for i in range(0, max(1, len(x) - size + 1), step)]


def to_db(power):
    return 10 * math.log10(max(power, 1e-12))


def loudness(channels, window=0.1):
    """Loudest `window` of a sound, or the average over all of it for None, on the LUFS scale."""
    parts = [k_weighted(c) for c in channels]
    if window is None:
        return -0.691 + to_db(sum(sum(v * v for v in c) / len(c) for c in parts))
    return -0.691 + to_db(max(map(sum, zip(*(powers(c, window, window / 4) for c in parts)))))


def _limit(x, ceiling):
    """Rounds off what exceeds 70 % of the ceiling."""
    knee = 0.7 * ceiling
    rest = ceiling - knee
    t = math.tanh
    return [v if -knee <= v <= knee else math.copysign(knee + rest * t((abs(v) - knee) / rest), v) for v in x]


def finish(channels, level, loop=False, average=False, ceiling=-1.5):
    """Removes rumble and offset, sets the loudness, keeps peaks under the ceiling and closes the ends."""
    out = []
    for x in channels:
        cut = lambda v: filtered(v, "high", 35)
        x = around(x, cut) if loop else cut(x)
        if not loop:
            rise, fall = samples(0.0005), min(len(x) // 4, samples(0.02))
            x = [v * min(1.0, i / rise, (len(x) - 1 - i) / fall) for i, v in enumerate(x)]
        out.append(x)
    # Twice, because limiting takes away a little loudness.
    for _ in range(2):
        change = db(level - loudness(out, None if loop or average else 0.1))
        out = [_limit(gain(x, change), db(ceiling)) for x in out]
    return out


# --- Files -----------------------------------------------------------------------------------------------------------

def write_wav(path, channels):
    data = array.array("h", [int(round(max(-1.0, min(1.0, v)) * 32767)) for frame in zip(*channels) for v in frame])
    if sys.byteorder == "big":
        data.byteswap()
    with wave.open(str(path), "wb") as f:
        f.setnchannels(len(channels))
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())


def read_wav(path):
    with wave.open(str(path), "rb") as f:
        if f.getframerate() != RATE or f.getsampwidth() != 2:
            raise ValueError("%s is not 44.1 kHz, 16 bit" % path)
        count, data = f.getnchannels(), array.array("h", f.readframes(f.getnframes()))
    if sys.byteorder == "big":
        data.byteswap()
    return [[v / 32767 for v in data[c::count]] for c in range(count)]
