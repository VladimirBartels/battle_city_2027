"""Effects and the parts of bonuses that glow. burst.gdshader moves the pieces, the scenes come from build.py.

Every effect stands on the ground at the origin and is one mesh. Pieces grow and shrink instead of fading,
so nothing is transparent. Colors are given as they should look on the screen.
"""
import functools
import math
import random

from mesh_kit import Mesh, _cross, _linear, _norm, circle, mix, rot
from scenery import GOLD, NAVY, STONE, _ball

WHITE, LEMON, AMBER, FIRE, EMBER = "#FFFFFF", "#FFE45C", "#FFB41F", "#FF7A14", "#E8420F"
SMOKE, SOOT, DUST = "#8B7C72", "#4B413D", "#F1E2C6"
SKY, BLUE = "#7FD3FF", "#1677E6"
# The color of everything about bonuses: stands, outlines, picking one up. enemy_flash.tres is for their carriers.
BONUS, BONUS_LIGHT, BONUS_RING, BONUS_CENTER = "#0D4F5E", "#7FC0C8", "#EDEBE3", "#EDEBE3"
VIOLET = "#4B2A86"  # rim of the sign of a stopped tank
# The ring of protection. The helmet in bonuses.py has the same hue, the bubble gets it from protection.tres.
PROTECTION = "#1FB84A"
EXPOSURE = 0.68  # game/assets/environment/diorama.tscn


def _solve(rows, v):
    """Cramer's rule for three equations."""
    det = lambda m: _cross(m[0], m[1])[0] * m[2][0] + _cross(m[0], m[1])[1] * m[2][1] + _cross(m[0], m[1])[2] * m[2][2]
    whole = det(rows)
    return [det([[v[r] if c == k else rows[r][c] for c in range(3)] for r in range(3)]) / whole for k in range(3)]


@functools.lru_cache(maxsize=None)
def screen(color):
    """Vertex color that looks like `color` after exposure and Godot's ACES tone mapping. The shader doubles it."""
    a, b, c, d, e = 0.0245786, 0.000090537, 0.983729, 0.432951, 0.238081
    curve = lambda x: (x * (x + a) - b) / (x * (c * x + d) + e)
    shown = [min(_linear(v), 0.86) * curve(6.0 * 1.8) for v in color]
    film = _solve(((1.60475, -0.53108, -0.07367), (-0.10208, 1.10813, -0.00605), (-0.00327, -0.07276, 1.07602)), shown)
    light = []
    for y in film:
        y = min(max(y, 0.0), 0.95)
        p, q, r = 1 - c * y, a - d * y, -b - e * y
        light.append((-q + math.sqrt(q * q - 4 * p * r)) / (2 * p))
    scene = _solve(((0.59719, 0.35458, 0.04823), (0.076, 0.90834, 0.01566), (0.0284, 0.13383, 0.83777)), light)
    half = [min(max(v / 1.8 / EXPOSURE / 2, 0.0), 1.0) for v in scene]
    return tuple(12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055 for v in half)


class Burst(Mesh):
    """Pieces are built around the origin, `piece` gives them a life."""

    def piece(self, birth, death, at=(0, 0, 0), way=(0, 0, 0), drop=0.0, turns=0.0, peak=0.25, keep=0):
        """Applies to everything added since the last call. `way` may be a function of the vertex."""
        for p in self.points[len(self.motion):]:
            move = way(p) if callable(way) else way
            self.motion.append((peak, keep, *at, turns, *move, drop))
            self.uvs[len(self.motion) - 1] = (birth, death)

    def still(self):
        self.piece(-1, 2, keep=1)

    def finish(self, name="Burst"):
        assert len(self.motion) == len(self.points)
        self.colors = [screen(tuple(c)) for c in self.colors]
        return {name: self}

    def ring(self, birth, death, color, start, end, width, y=0.1, steps=32):
        """Flat ring that runs from one radius to another and gets thinner on the way. It passes over the frame of the board."""
        points = [(r * math.cos(i * math.tau / steps), y, r * math.sin(i * math.tau / steps)) for i in range(steps) for r in (start, start + width)]
        triangles = []
        for i in range(0, 2 * steps, 2):
            n = (i + 2) % (2 * steps)
            triangles += [(i, i + 1, n + 1), (i, n + 1, n)]
        self.add(points, [(0, 1, 0)] * len(points), triangles, color, solid=False)

        def way(p):
            r = math.hypot(p[0], p[2])
            return (p[0] / r * (end - r), 0, p[2] / r * (end - r))
        self.piece(birth, death, way=way, keep=1)

    def spikes(self, radius, color, tip, core=0.5, squash=0.8):
        """Comic flash: a ball with twelve spikes."""
        g = (1 + math.sqrt(5)) / 2
        tips = [_norm(v) for v in ((-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1))]
        near = lambda a, b: sum((x - y) ** 2 for x, y in zip(a, b)) < 1.2
        for a in range(12):
            for b in range(a + 1, 12):
                if not near(tips[a], tips[b]):
                    continue
                pits = [_norm(tuple(tips[a][i] + tips[b][i] + tips[c][i] for i in range(3))) for c in range(12)
                        if c not in (a, b) and near(tips[a], tips[c]) and near(tips[b], tips[c])]
                for v in (a, b):
                    spots = [tuple(radius * k * p[i] * (squash if i == 1 else 1) for i in range(3)) for p, k in ((tips[v], 1.0), (pits[0], core), (pits[1], core))]
                    face = _norm(_cross(tuple(spots[1][i] - spots[0][i] for i in range(3)), tuple(spots[2][i] - spots[0][i] for i in range(3))))
                    if sum(f * s for f, s in zip(face, spots[0])) < 0:
                        face = tuple(-f for f in face)
                    self.add(spots, [face] * 3, [(0, 1, 2)], [tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)) for h in (tip, color, color)], solid=False)

    def flash(self, birth, death, at, radius):
        """Two layers, the bright one nearer to the camera."""
        self.spikes(radius, AMBER, FIRE, core=0.45)
        self.piece(birth, death, at, peak=0.4)
        self.spikes(radius * 0.62, WHITE, LEMON)
        self.piece(birth, birth + (death - birth) * 0.8, (at[0], at[1] + radius * 0.42, at[2] + radius * 0.24), peak=0.4)

    def puff(self, radius, low, high, seed):
        _ball(self, radius, (0, 0, 0), 0.9, low, high, (0.0, 0.0), seed)

    def gem(self, size, color):
        self.add([(size, 0, 0), (0, 0, size), (-size, 0, 0), (0, 0, -size), (0, 1.5 * size, 0), (0, -1.5 * size, 0)],
                 [(1, 0, 0), (0, 0, 1), (-1, 0, 0), (0, 0, -1), (0, 1, 0), (0, -1, 0)],
                 [(i, (i + 1) % 4, k) for i in range(4) for k in (4, 5)], color, solid=False)


def _around(count, r, spread=0.5):
    """Uneven directions around the center."""
    return [(math.cos(a), math.sin(a)) for a in ((i + r.uniform(-spread, spread) * 0.5) * math.tau / count for i in range(count))]


def _debris(b, r, count, birth, death, colors, size, reach, height, y=0.3):
    for i, (x, z) in enumerate(_around(count, r)):
        s, far = size * r.uniform(0.75, 1.25), reach * r.uniform(0.7, 1.1)
        b.box((s, s * 0.6, s * 0.8), (0, -s * 0.3, 0), colors[i % len(colors)], bevel=s * 0.12)
        up = height * r.uniform(0.7, 1.2)
        b.piece(birth, death * r.uniform(0.88, 1.0), (x * 0.12, y, z * 0.12), (x * far, 2 * up, z * far), drop=2 * up + y - 0.05, turns=r.uniform(0.8, 1.6), peak=0.12)


def explosion():
    """A tank falls apart like a toy: flash, fireballs, smoke, and its wheels roll away."""
    b, r = Burst(), random.Random(41)
    b.ring(0.0, 0.42, WHITE, 0.25, 1.05, 0.3)
    b.flash(-0.03, 0.34, (0, 0.42, 0), 0.95)
    for i, (x, z) in enumerate(_around(6, r)):
        b.puff(r.uniform(0.25, 0.32), FIRE if i % 2 else EMBER, AMBER if i % 2 else FIRE, 60 + i)
        b.piece(0.08 + 0.02 * i, 0.62 + 0.03 * i, (x * 0.15, 0.36, z * 0.15), (x * 0.42, 0.22, z * 0.42), peak=0.3)
    b.puff(0.34, AMBER, LEMON, 70)
    b.piece(0.12, 0.6, (0, 0.45, 0), (0, 0.3, 0), peak=0.25)
    for i, (x, z) in enumerate(_around(7, r)):
        b.puff(r.uniform(0.2, 0.28), SOOT, SMOKE, 80 + i)
        b.piece(0.26 + 0.03 * (i % 4), 0.84 + 0.02 * i, (x * 0.28, 0.42, z * 0.28), (x * 0.2, 0.55, z * 0.2), peak=0.35)
    b.puff(0.32, SOOT, SMOKE, 90)
    b.piece(0.3, 0.98, (0, 0.5, 0), (0, 0.75, 0), peak=0.35)
    _debris(b, r, 6, 0.02, 0.9, ["#3A3438", "#6B6F78", AMBER], 0.13, 0.95, 0.75)
    for i, (x, z) in enumerate(_around(4, r)):
        b.disc(0.1, 0.06, (0, -0.03, 0), "#2F2B30", sides=10, bevel=0.012)
        b.disc(0.055, 0.075, (0, -0.0375, 0), "#D9DEE4", sides=8, bevel=0.0)
        b.piece(0.02, 0.97, (x * 0.2, 0.2, z * 0.2), (x * 0.8, 1.5, z * 0.8), drop=1.62, turns=1.5, peak=0.12)
    return b.finish()


def base_explosion():
    """Three blasts one after another and a tall column of smoke."""
    b, r = Burst(), random.Random(57)
    b.ring(0.0, 0.3, WHITE, 0.4, 1.45, 0.45)
    b.ring(0.12, 0.48, AMBER, 0.3, 1.2, 0.4, y=0.11)
    for birth, x, y, z, size in ((-0.02, 0, 0.5, 0, 1.55), (0.12, -0.6, 0.45, 0.25, 0.95), (0.2, 0.62, 0.5, -0.1, 1.0)):
        b.flash(birth, birth + 0.22, (x, y, z), size)
        for i, (dx, dz) in enumerate(_around(6, r)):
            b.puff(size * r.uniform(0.24, 0.32), FIRE if i % 2 else EMBER, AMBER if i % 2 else FIRE, 100 + i)
            b.piece(birth + 0.05 + 0.012 * i, birth + 0.36 + 0.02 * i, (x + dx * 0.2, y, z + dz * 0.2),
                    (dx * size * 0.5, 0.35, dz * size * 0.5), peak=0.3)
    for i, (x, z) in enumerate(_around(14, r)):
        far, ring = (0.75, 0) if i % 2 else (0.3, 1)
        b.puff(r.uniform(0.28, 0.4), SOOT, SMOKE, 130 + i)
        b.piece(0.2 + 0.018 * i, 0.74 + 0.018 * i, (x * far, 0.45, z * far), (x * 0.35, 0.7 + 0.6 * ring, z * 0.35), peak=0.35)
    _debris(b, r, 14, 0.0, 0.8, [STONE, NAVY, GOLD, "#5B4A44"], 0.2, 1.75, 1.3)
    return b.finish()


def bullet_impact():
    """Fits the height of a bullet. The dust rises over the wall, so a hit from behind is visible too."""
    b, r = Burst(), random.Random(5)
    b.spikes(0.36, WHITE, LEMON)
    b.piece(-0.08, 0.45, (0, 0.48, 0), peak=0.4)
    for i, (x, z) in enumerate(_around(5, r)):
        b.puff(r.uniform(0.1, 0.14), "#C9A98A", DUST, 30 + i)
        b.piece(0.12, 0.88 + 0.03 * i, (x * 0.08, 0.46, z * 0.08), (x * 0.28, 0.28, z * 0.28), peak=0.3)
    for i, (x, z) in enumerate(_around(7, r)):
        b.gem(0.045, AMBER if i % 2 else FIRE)
        b.piece(0.0, r.uniform(0.7, 0.95), (x * 0.1, 0.5, z * 0.1), (x * r.uniform(0.4, 0.55), 0.6, z * r.uniform(0.4, 0.55)), drop=0.7, turns=0.5, peak=0.15)
    return b.finish()


def spawn_effect():
    """A tank is put on the board: rays rise around it, dust flies from under the tracks."""
    b, r = Burst(), random.Random(19)
    b.ring(0.0, 0.5, BLUE, 1.15, 0.55, 0.2)
    b.ring(0.38, 1.0, BLUE, 0.5, 1.0, 0.24)
    b.ring(0.44, 1.0, WHITE, 0.5, 0.86, 0.12, y=0.11)
    for i in range(8):
        a = (i + 0.5) * math.tau / 8
        x, z = math.cos(a), math.sin(a)
        tall = 0.95 if i % 2 else 0.7
        b.prism(circle(0.08, 6), -tall / 2, tall / 2, 0.0, SKY if i % 2 else WHITE, top=(0.4, 0.4))
        b.piece(-0.05 + 0.03 * (i % 2), 0.62 + 0.08 * (i % 2), (x * 0.62, tall / 2, z * 0.62), (0, 0.35, 0), peak=0.3)
        b.gem(0.085, WHITE if i % 2 else BLUE)
        b.piece(0.2 + 0.04 * (i % 3), 0.85 + 0.05 * (i % 3), (x * 0.5, 0.2, z * 0.5), (x * 0.1, 1.0, z * 0.1), turns=0.5, peak=0.4)
    for i, (x, z) in enumerate(_around(8, r)):
        b.puff(r.uniform(0.11, 0.15), "#CDB08A", DUST, 40 + i)
        b.piece(0.3, 0.92 + 0.01 * i, (x * 0.5, 0.08, z * 0.5), (x * 0.36, 0.1, z * 0.36), peak=0.3)
    return b.finish()


def bonus_pickup():
    """Confetti in the colors of a toy box."""
    b, r = Burst(), random.Random(77)
    b.ring(0.0, 0.55, BONUS, 0.25, 1.05, 0.3)
    b.ring(0.1, 0.7, WHITE, 0.2, 0.85, 0.2, y=0.11)
    b.spikes(0.62, WHITE, BONUS_LIGHT)
    b.piece(-0.05, 0.36, (0, 0.65, 0), peak=0.35)
    colors = [BONUS, LEMON, "#35C4F0", WHITE, "#7AD151"]
    for layer, (count, reach, height) in enumerate(((10, 0.95, 0.75), (8, 0.5, 1.15))):
        for i, (x, z) in enumerate(_around(count, r)):
            b.box((0.17, 0.035, 0.12), (0, -0.015, 0), colors[(i + layer) % 5], bevel=0.0)
            b.piece(0.04 * layer, r.uniform(0.86, 1.0), (x * 0.15, 0.55, z * 0.15), (x * reach, 2 * height, z * reach), drop=2 * height * 0.9, turns=r.uniform(1.0, 2.0), peak=0.15)
    return b.finish()


def protection():
    """Four guard plates that circle the tank, and a bubble that is visible only at its edge.

    Four, because the scene turns with the tank by quarter turns.
    """
    plates, bubble = Burst(), Mesh()
    for k in range(4):
        a = 90 * k
        plates.arc(0.62, 0.73, 0.05, 0.24, a - 29, a + 29, PROTECTION, solid=False)
        plates.arc(0.655, 0.695, 0.24, 0.25, a - 25, a + 25, WHITE, solid=False)
    plates.still()
    bubble.lathe([(0.68 * math.cos(a), 0.3 + 0.5 * math.sin(a)) for a in (math.radians(v) for v in range(-36, 91, 9))], WHITE, sides=32)
    return {**plates.finish("Plates"), "Bubble": bubble}


def frozen():
    """Ice around the tracks of a stopped tank."""
    m, r = Mesh(), random.Random(23)
    for i in range(12):
        a = (i + r.uniform(-0.2, 0.2)) * math.tau / 12
        # Along the sides of a square.
        k = 0.5 / max(abs(math.cos(a)), abs(math.sin(a)))
        tall = r.uniform(0.16, 0.3)
        lean = rot(r.uniform(14, 26) * math.sin(a), 0, -r.uniform(14, 26) * math.cos(a))
        m.prism(circle(r.uniform(0.07, 0.1), 5), 0.0, tall, 0.0, "#1391EA", top=(0.12, 0.12), at=(k * math.cos(a), 0.0, k * math.sin(a)), turn=lean, solid=False)
    for i, p in enumerate(m.points):
        t = min(p[1] / 0.4, 1.0)
        m.colors[i] = tuple(c + (1.0 - c) * t * 0.8 for c in m.colors[i])
    return {"Frost": m}


def stopped():
    """A dizzy swirl over the turret of a tank stopped by its partner: white with a violet rim, both used by no other sign.

    It turns around its middle once per loop of the animation. The turret and the gun stay visible between its arms.
    """
    b = Burst()
    steps, turns = 30, 1.6

    def swirl(width, y, color, extra):
        points = []
        for i in range(steps + 1):
            t = -extra + (1 + 2 * extra) * i / steps
            a, r = t * turns * math.tau, 0.05 + 0.29 * t
            # Pointed at the outer end.
            w = width / 2 * min(1.0, 0.35 + 3 * (1 - i / steps))
            points += [((r + s * w) * math.cos(a), y, (r + s * w) * math.sin(a)) for s in (-1, 1)]
        triangles = [t for i in range(0, 2 * steps, 2) for t in ((i, i + 1, i + 3), (i, i + 3, i + 2))]
        b.add(points, [(0, 1, 0)] * len(points), triangles, color, solid=False)

    swirl(0.135, 0.0, VIOLET, 0.03)
    swirl(0.07, 0.012, WHITE, 0.0)
    # Never reaches the end of its life, so that it does not blink when the loop starts anew.
    b.piece(0, 1.0001, (0, 0.62, 0), turns=1, keep=1)
    return b.finish()


# Name -> how to make it, seconds, half size of the space it takes, height.
ALL = {
    "spawn_effect": (spawn_effect, 0.8, 1.2, 1.7),
    "explosion": (explosion, 0.8, 1.4, 1.8),
    "base_explosion": (base_explosion, 1.6, 2.4, 3.2),
    "bullet_impact": (bullet_impact, 0.3, 0.8, 1.2),
    "bonus_pickup": (bonus_pickup, 0.7, 1.3, 2.2),
}
