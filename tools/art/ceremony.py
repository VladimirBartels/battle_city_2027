"""The ceremony after the last stage: a toy theater in the evening, with a podium, a lit arch and fireworks.

Geometry, motion and the scene text. build.py writes the files. The front is +Z, toward the camera.
Everything that moves is moved by one AnimationPlayer. Nothing uses the clock of a shader, so that a skip moves all of it.
"""
import math
import random

from effects import AMBER, EMBER, EXPOSURE, FIRE, LEMON, SKY, WHITE, Burst, _around
from mesh_kit import Mesh, _cross, _norm, circle, mix, rgb, rot
from scenery import GOLD, NAVY, NAVY_DARK, _ball, _cloth

# ---------- camera ----------
# Half of the frame at a distance of 1 m, as in game/view/field_camera.gd, which the camera of the ceremony uses. The frame
# is visible in every window: a wider one adds space at the sides, a higher one above and below.
HALF_HEIGHT, HALF_WIDTH = 0.36, 0.45
CAMERA = (0.0, 3.0, 9.6)
PITCH = -7.5
# The view starts above, among the stars, and comes down to the podium.
START = (0.0, 3.9, 11.4)
START_PITCH = 9.0
CAMERA_SECONDS = 1.9


def to_frame(x, y, z):
    """Point of the scene -> part of the frame, 0 to 1 from the left and from the top."""
    c, s = math.cos(math.radians(PITCH)), math.sin(math.radians(PITCH))
    dy, dz = y - CAMERA[1], z - CAMERA[2]
    depth, up = dy * s - dz * c, dy * c + dz * s
    return 0.5 + x / depth / HALF_WIDTH / 2, 0.5 - up / depth / HALF_HEIGHT / 2


def from_frame(u, v, z):
    """Point at the depth `z` that is seen at this part of the frame."""
    c, s = math.cos(math.radians(PITCH)), math.sin(math.radians(PITCH))
    up = (0.5 - v) * 2 * HALF_HEIGHT
    dy = (z - CAMERA[2]) * (s + up * c) / (up * s - c)
    depth = dy * s - (z - CAMERA[2]) * c
    return (u - 0.5) * 2 * HALF_WIDTH * depth, CAMERA[1] + dy, z


# ---------- places ----------
FLOOR = 0.85  # upper side of the stage
STAGE = (6.9, 3.5)
STAGE_Z = 0.1
BLOCK = (2.76, 1.9)
SIDE = 1.46  # from the middle to the center of a place
# Heights of the places over the stage.
FIRST, SECOND, SHARED, ALONE = 1.05, 0.5, 0.75, 0.85
TANK_SCALE = 1.75
YAW = 33  # the tanks turn a little toward the middle

WOOD_TOP, CREAM = "#E8BE85", "#F6E9D2"
CORAL = "#EE5340"
LIT, UNLIT = "#FFD24A", "#A8701F"


def _strokes(m, line, at, size, width, depth, color):
    """Rounded lettering from a line of points, on a front."""
    spots = [(at[0] + x * size, at[1] + y * size) for x, y in line]
    for a, b in zip(spots, spots[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        length, angle = math.hypot(dx, dy), math.degrees(math.atan2(dy, dx))
        m.box((length, depth, width), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, at[2]), color, bevel=0, turn=_facing(angle), caps=(False, True), solid=False)
    for x, y in spots:
        m.disc(width / 2, depth, (x, y, at[2]), color, sides=12, bevel=0, turn=_facing(0), caps=(False, True), solid=False)


def _facing(angle):
    """Turns something that lies on the ground so that its upper side shows to the camera, then by an angle on the front."""
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    return ((c, 0, s), (s, 0, -c), (0, 1, 0))


ONE = [(-0.24, 0.72), (0.04, 0.98), (0.04, 0.0)]
TWO = [(0.3 * math.cos(math.radians(a)), 0.69 + 0.3 * math.sin(math.radians(a))) for a in range(165, -46, -30)] + [(-0.3, 0.0), (0.33, 0.0)]


def _star(m, radius, at, depth, tones, turn=0.0, inner=0.48, both=True):
    """Upright star with a ridge from its middle to every point."""
    x0, y0, z0 = at
    rim = []
    for i in range(10):
        a, r = i * math.pi / 5 + math.radians(turn), radius if i % 2 == 0 else radius * inner
        rim.append((x0 + r * math.sin(a), y0 + r * math.cos(a), z0))
    for side in (1, -1) if both else (1,):
        top = (x0, y0, z0 + side * depth)
        for i in range(10):
            p, q = rim[i], rim[(i + 1) % 10]
            n = _norm(_cross(tuple(q[k] - p[k] for k in range(3)), tuple(top[k] - p[k] for k in range(3))))
            n = n if n[2] * side > 0 else tuple(-c for c in n)
            m.add([p, q, top], [n] * 3, [(0, 1, 2)], tones[i % 2], solid=False)


# ---------- what always stands there ----------
ARCH_WIDTH, ARCH_HEIGHT, ARCH_Z, ARCH_RIM = 3.98, 2.78, -1.35, 0.3
BULBS = 26


def _arch_point(a, extra=0.0):
    return (ARCH_WIDTH + extra) * math.cos(a), FLOOR + (ARCH_HEIGHT + extra) * math.sin(a)


def sky():
    """Painted board behind everything. It is large enough for a narrow window and for a wide one."""
    b = Burst()
    rows = [(-3, "#4F82BC"), (2.6, "#4F82BC"), (4.6, "#2F5C9C"), (7.2, "#1B3D76"), (11, "#12295A"), (20, "#0D1D43"), (46, "#0B1836")]
    points = [(x, y, -13) for y, _c in rows for x in (-46, 46)]
    triangles = [t for i in range(0, 2 * len(rows) - 2, 2) for t in ((i, i + 1, i + 3), (i, i + 3, i + 2))]
    b.add(points, [(0, 1, 0)] * len(points), triangles, [rgb(c) for _y, c in rows for _x in (0, 1)], solid=False)
    # Painted stars, small and uneven.
    r = random.Random(12)
    for _ in range(90):
        x, y, s = r.uniform(-24, 24), 6.5 + 17 * r.random() ** 1.2, r.uniform(0.03, 0.075)
        spots = [(x, y + 1.5 * s, -12.9), (x - s, y, -12.9), (x, y - 1.5 * s, -12.9), (x + s, y, -12.9)]
        b.add(spots, [(0, 1, 0)] * 4, [(0, 1, 2), (0, 2, 3)], r.choice(["#8FB4DC", "#C9DDF2", "#6F97C6"]), solid=False)
    b.still()
    return b.finish("Sky")


def planks():
    """Floor of the theater, its boards run away from the camera."""
    m, r = Mesh(), random.Random(8)
    width = 0.92
    for i in range(-26, 26):
        x, tone = i * width, mix("#B08A66", "#8E6A4A", r.random())
        shift = r.random()
        points = [(x + 0.015, 0, -9), (x + width - 0.015, 0, -9), (x + width - 0.015, 0, 13), (x + 0.015, 0, 13)]
        m.add(points, [(0, 1, 0)] * 4, [(0, 1, 2), (0, 2, 3)], tone, uv=[(p[2] / 4 + shift, p[0] / 2 + shift) for p in points], solid=False)
        gap = [(x - 0.015, -0.002, -9), (x + 0.015, -0.002, -9), (x + 0.015, -0.002, 13), (x - 0.015, -0.002, 13)]
        m.add(gap, [(0, 1, 0)] * 4, [(0, 1, 2), (0, 2, 3)], "#4A3626", solid=False)
    return m


def _hill(m, z, base, waves, color, edge, step=0.7, reach=30):
    """Cutout of a row of hills with a lighter edge."""
    height = lambda x: base + sum(a * math.sin(x * f + p) for a, f, p in waves)
    count = int(2 * reach / step)
    spots = [-reach + i * step for i in range(count + 1)]
    for low, high, near, tone in ((None, 0.0, 0.0, color), (-0.12, 0.0, 0.02, edge)):
        points = [p for x in spots for p in ((x, 0.0 if low is None else height(x) + low, z + near), (x, height(x) + high, z + near))]
        triangles = [t for i in range(0, 2 * count, 2) for t in ((i, i + 2, i + 3), (i, i + 3, i + 1))]
        m.add(points, [(0, 0.35, 1)] * len(points), triangles, tone, solid=False)
    return height


def scenery():
    """Hills with toy trees, and the poppers on the corners of the stage."""
    m, r = Mesh(), random.Random(33)
    _hill(m, -9.0, 2.7, ((0.55, 0.42, 0.6), (0.3, 0.9, 2.0)), "#34608A", "#4A7BA6")
    near = _hill(m, -6.4, 1.55, ((0.42, 0.5, 2.4), (0.2, 1.15, 0.2)), "#4F7F3C", "#73A24C")
    for x in (-10.8, -9.2, -7.9, -6.5, -5.2, -4.3, 4.4, 5.6, 6.6, 8.3, 9.4, 11.1):
        s = r.uniform(0.85, 1.2)
        y = near(x) - 0.12
        dark, light = r.choice([("#3B6330", "#7BA64C"), ("#365A2C", "#6B9D45")])
        m.prism(circle(0.09 * s, 6), 0, 0.5 * s, 0.0, "#7A5233", at=(x, y, -6.3), caps=(False, False), solid=False)
        _ball(m, 0.5 * s, (x, y + 0.75 * s, -6.3), 0.95, dark, light, (0.0, 0.0), r.randint(0, 99))
        _ball(m, 0.34 * s, (x + 0.03, y + 1.25 * s, -6.28), 0.95, dark, light, (0.0, 0.0), r.randint(0, 99))
    for side in (-1, 1):
        turn = rot(0, 0, side * 24)
        for k in range(5):
            m.prism(circle(0.08 + 0.028 * k, 12), 0.1 * k, 0.1 * (k + 1), 0.0, (CORAL, CREAM)[k % 2], top=(1.0 + 0.028 / (0.08 + 0.028 * k),) * 2,
                    at=(side * 3.08, FLOOR + 0.04, 1.35), turn=turn, solid=False)
    return m


def stage():
    """Rounded stage: a painted front between two wooden boards."""
    m = Mesh()
    w, d = STAGE
    m.box((w + 0.3, 0.16, d + 0.3), (0, 0, STAGE_Z), "#9A6A42", bevel=0.05, radius=0.5, segments=6)
    m.box((w, FLOOR - 0.3, d), (0, 0.16, STAGE_Z), "#C0733F", bevel=0.02, radius=0.4, segments=6, caps=(False, False))
    # A row of small pennants under the edge.
    front, count = STAGE_Z + d / 2 + 0.012, 21
    for i in range(count):
        x, half = (i - (count - 1) / 2) * 0.28, 0.13
        m.add([(x - half, FLOOR - 0.13, front), (x + half, FLOOR - 0.13, front), (x, FLOOR - 0.45, front + 0.02)], [(0, 0.3, 1)] * 3, [(0, 1, 2)],
              (NAVY, CREAM, CORAL)[i % 3], solid=False)
    m.box((w + 0.16, 0.14, d + 0.16), (0, FLOOR - 0.14, STAGE_Z), WOOD_TOP, bevel=0.045, radius=0.45, segments=6)
    return m


def arch():
    """The board behind the winners: rays in two light colors, on which both tanks stand out, in a frame for bulbs."""
    m = Mesh()
    steps, rays = 60, 15
    front, y0 = ARCH_Z, FLOOR
    for i in range(steps):
        a, b = math.pi * i / steps, math.pi * (i + 1) / steps
        tone = ("#FBF1DC", "#A9CFEA")[int(i * rays / steps) % 2]
        (x1, y1), (x2, y2) = _arch_point(a), _arch_point(b)
        # Darker toward the floor, as if the podium kept the light away.
        m.add([(0, y0, front), (x1, y1, front), (x2, y2, front)], [(0, 0.2, 1)] * 3, [(0, 1, 2)], [rgb(mix(tone, "#8A6A4A", 0.25)), rgb(tone), rgb(tone)], solid=False)
        ring = []
        for extra, z, n in ((-0.02, front, -1), (-0.02, front + 0.2, -1), (0.0, front + 0.22, 0), (ARCH_RIM - 0.03, front + 0.22, 0), (ARCH_RIM, front + 0.19, 1), (ARCH_RIM, front - 0.2, 1)):
            for angle in (a, b):
                x, y = _arch_point(angle, extra)
                ring.append(((x, y, z), (n * math.cos(angle), n * math.sin(angle), 1.0 if n == 0 else 0.25)))
        points, normals = zip(*ring)
        triangles = [t for k in range(0, len(ring) - 2, 2) for t in ((k, k + 1, k + 3), (k, k + 3, k + 2))]
        m.add(list(points), list(normals), triangles, NAVY, solid=False)
    for x, y, z in bulb_places():
        m.prism(circle(0.105, 10), 0, 0.03, 0.0, GOLD, at=(x, y, z - 0.01), turn=_facing(0), caps=(False, True), solid=False)
        m.prism(circle(0.06, 8), 0, 0.015, 0.0, UNLIT, at=(x, y, z + 0.02), turn=_facing(0), caps=(False, True), solid=False)
    for side in (-1, 1):
        m.box((ARCH_RIM + 0.16, 0.34, 0.5), (side * (ARCH_WIDTH + ARCH_RIM / 2), FLOOR - 0.62, front + 0.02), "#9A6A42", bevel=0.03)
        m.box((ARCH_RIM + 0.06, 0.6, 0.4), (side * (ARCH_WIDTH + ARCH_RIM / 2), FLOOR - 0.5, front + 0.02), NAVY, bevel=0.02)
    return m


def bulb_places():
    for i in range(BULBS):
        x, y = _arch_point(math.pi * (i + 0.5) / BULBS, ARCH_RIM / 2)
        yield x, y, ARCH_Z + 0.22


def _bulb(m, at, radius):
    """Half a ball that is white in the middle."""
    rings = ((1.0, 0.0, LIT), (0.86, 0.55, LIT), (0.45, 0.95, WHITE), (0.0, 1.05, WHITE))
    m.lathe([(radius * r, radius * y) for r, y, _c in rings], [rgb(c) for _r, _y, c in rings for _side in range(10)], sides=10, at=at, turn=_facing(0), solid=False)


def bulbs():
    """The light that runs along the arch, one round per loop. Every bulb glows up and dies down, nothing blinks."""
    b = Burst()
    for i, at in enumerate(bulb_places()):
        for start in ((i % 13) / 13, (i % 13) / 13 - 1, (i % 13 + 6.5) / 13, (i % 13 + 6.5) / 13 - 1):
            if start + 0.36 > 0 and start < 1:
                _bulb(b, (0, 0, 0), 0.125)
                b.piece(start, start + 0.36, (at[0], at[1], at[2] + 0.04), peak=0.45)
    return b.finish()


def hanging(group):
    """Wooden stars and a moon on long strings. The origin is where the strings are fixed, high above the frame."""
    m = Mesh()
    stars = ([(0.04, 0.2, 0.24, -3.2), (0.88, 0.27, 0.17, -3.8), (-0.3, 0.3, 0.25, -3.4), (1.22, 0.12, 0.27, -3.5), (0.3, -0.42, 0.26, -3.4), (0.78, -0.24, 0.22, -3.6), (-0.02, -0.75, 0.2, -3.6)],
             [(0.955, 0.16, 0.25, -3.3), (0.125, 0.1, 0.16, -3.9), (1.4, 0.32, 0.2, -3.3), (0.62, -0.5, 0.2, -3.5), (0.12, -0.3, 0.27, -3.3), (-0.14, 0.02, 0.17, -3.6), (0.93, -0.62, 0.25, -3.4)])[group]
    for index, (u, v, size, z) in enumerate(stars):
        x, y, _z = from_frame(u, v, z)
        _string(m, x, y + size * 0.9, z)
        _star(m, size, (x, y - HANG, z), 0.075, ("#FFD566", "#F0AE2C"), turn=(-7, 5, 9)[index % 3])
    if group == 1:
        x, y, z = from_frame(-0.07, 0.235, -3.8)
        _string(m, x, y + 0.47, z)
        _moon(m, (x, y - HANG, z), 0.52)
    return m


HANG = 17.0


def _string(m, x, y, z):
    m.add([(x - 0.008, y - HANG, z), (x + 0.008, y - HANG, z), (x + 0.008, 6, z), (x - 0.008, 6, z)], [(0, 0, 1)] * 4, [(0, 1, 2), (0, 2, 3)], "#A9A08C", solid=False)


def _moon(m, at, radius):
    steps, outer, inner = 18, [], []
    for i in range(steps + 1):
        a = math.radians(-125 + 250 * i / steps)
        outer.append((-math.cos(a) * radius, math.sin(a) * radius))
        # The inner arc runs between the same two points.
        a *= 90 / 125
        inner.append(((0.574 - 0.98 * math.cos(a)) * radius, 0.819 * math.sin(a) * radius))
    for front, tone in ((0.05, "#FFF1C4"), (-0.05, "#E3C98C")):
        points = [(at[0] + x, at[1] + y, at[2] + front) for pair in zip(outer, inner) for x, y in pair]
        triangles = [t for i in range(0, 2 * steps, 2) for t in ((i, i + 1, i + 3), (i, i + 3, i + 2))]
        m.add(points, [(0, 0, 1 if front > 0 else -1)] * len(points), triangles, tone, solid=False)
    edge = outer + inner[::-1]
    for (x1, y1), (x2, y2) in zip(edge, edge[1:]):
        n = (y1 - y2, x2 - x1, 0)
        if n[0] * (x1 + 0.35 * radius) + n[1] * y1 < 0:
            n = (-n[0], -n[1], 0)
        m.add([(at[0] + x, at[1] + y, at[2] + z) for x, y, z in ((x1, y1, 0.05), (x2, y2, 0.05), (x2, y2, -0.05), (x1, y1, -0.05))], [n] * 4, [(0, 1, 2), (0, 2, 3)], "#E3C98C", solid=False)


def flag(side):
    """Our swallowtail flag. The origin is the foot of the pole, the cloth points outward."""
    m = Mesh()
    m.disc(0.16, 0.07, (0, 0, 0), GOLD, sides=14, bevel=0.02)
    m.disc(0.04, 2.55, (0, 0.05, 0), "#FFF8EA", sides=8, bevel=0)
    m.prism(circle(0.085, 10), 2.58, 2.74, 0.05, GOLD)
    if side > 0:
        _cloth(m, 1.35, 0.85, (0.03, 1.68, 0), NAVY, NAVY_DARK, wave=0.07)
    else:
        _cloth(m, 1.35, 0.85, (-0.03, 1.68, 0), NAVY_DARK, NAVY, wave=0.07, turn=rot(0, 180))
    return m


# ---------- podiums ----------
def _place(m, x, height, width=BLOCK[0], depth=BLOCK[1], tone=NAVY):
    m.box((width - 0.12, height - 0.1, depth - 0.12), (x, FLOOR, 0), tone, bevel=0.02, radius=0.12, segments=3, caps=(False, False))
    m.box((width, 0.13, depth), (x, FLOOR + height - 0.13, 0), CREAM, bevel=0.04, radius=0.16, segments=3)
    m.box((width - 0.06, 0.07, depth - 0.06), (x, FLOOR, 0), GOLD, bevel=0.02, radius=0.14, segments=3)


def _front(height):
    """Lower end and size of a sign on the front of a place."""
    return FLOOR + 0.07 + (height - 0.2) * 0.14, (height - 0.2) * 0.72


def podium(case):
    m = Mesh()
    z = BLOCK[1] / 2 - 0.06
    if case == "ranked":
        _place(m, SIDE, SECOND, tone="#6F87A8")
        _place(m, -SIDE, FIRST)
        for line, x, height, color in ((ONE, -SIDE, FIRST, "#FFC93C"), (TWO, SIDE, SECOND, "#F4F1EA")):
            y, size = _front(height)
            _strokes(m, line, (x, y + size * 0.08, z), size, size * 0.24, 0.05, color)
        for side in (-1, 1):
            _star(m, 0.17, (-SIDE + side * 0.82, FLOOR + 0.48, z), 0.07, ("#FFD566", "#F0AE2C"), both=False)
    elif case == "draw":
        _place(m, 0, SHARED, width=2 * SIDE + BLOCK[0])
        y, size = _front(SHARED)
        for x in (-SIDE, SIDE):
            _strokes(m, ONE, (x, y + size * 0.08, z), size, size * 0.24, 0.05, "#FFC93C")
        for x in (-2.2, -0.42, 0, 0.42, 2.2):
            _star(m, 0.18 if x == 0 else 0.12, (x, FLOOR + SHARED * 0.46, z), 0.06, ("#FFD566", "#F0AE2C"), both=False)
    else:
        _place(m, 0, ALONE * 0.45, width=4.7, depth=2.0, tone="#6F87A8")
        _place(m, 0, ALONE, width=2.9)
        _star(m, 0.17, (0, FLOOR + 0.55, z), 0.08, ("#FFD566", "#F0AE2C"), both=False)
        for side in (-1, 1):
            _star(m, 0.13, (side * 0.5, FLOOR + 0.55, z), 0.06, ("#FFD566", "#F0AE2C"), both=False)
            _star(m, 0.1, (side * 0.9, FLOOR + 0.55, z), 0.05, ("#FFD566", "#F0AE2C"), both=False)
            _laurel(m, side)
    return m


def _laurel(m, side):
    """A small round tree in a pot on the lower step, so that the sides are not empty."""
    x, y = side * 1.88, FLOOR + ALONE * 0.45
    m.prism(circle(0.15, 12), 0, 0.26, 0.02, CORAL, top=(1.35, 1.35), at=(x, y, 0.1))
    m.prism(circle(0.045, 6), 0.2, 0.55, 0.0, "#7A5233", at=(x, y, 0.1), caps=(False, False), solid=False)
    _ball(m, 0.3, (x, y + 0.75, 0.1), 1.0, "#4E7A30", "#93BD58", (0.0, 0.0), 7)
    _ball(m, 0.2, (x, y + 1.13, 0.1), 1.0, "#4E7A30", "#93BD58", (0.0, 0.0), 8)


def set_meshes():
    wood = planks()
    result = {
        "Sky": sky()["Sky"], "Planks": wood, "Scenery": scenery(), "Stage": stage(), "Arch": arch(), "HangingA": hanging(0), "HangingB": hanging(1),
        "FlagLeft": flag(-1), "FlagRight": flag(1), "Ranked": podium("ranked"), "Draw": podium("draw"), "Solo": podium("solo"),
    }
    for name in ("Stage", "Ranked", "Draw", "Solo"):
        result[name].bake_occlusion(strength=0.6)
    return result


FLAG_X, FLAG_Z = 4.68, -0.9


def set_places():
    move = lambda x, y, z: "Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %g, %g, %g)" % (x, y, z)
    return [("HangingA", move(0, HANG, 0)), ("HangingB", move(0, HANG, 0)), ("FlagLeft", move(-FLAG_X, 0, FLAG_Z)), ("FlagRight", move(FLAG_X, 0, FLAG_Z))]


# ---------- fireworks ----------
RISE, BURST_AT = 6.0, 0.3  # height of a burst over the origin, and when it happens as a part of the whole


def _ball_of_directions(count, r):
    result = []
    for i in range(count):
        y = 1 - 2 * (i + 0.5) / count
        a, s = i * math.pi * (3 - math.sqrt(5)) + r.uniform(-0.15, 0.15), math.sqrt(1 - y * y)
        result.append((s * math.cos(a), y, s * math.sin(a)))
    return result


def _spark(b, way, length, width, head, tail):
    """Long gem that points where it flies."""
    d = _norm(way)
    side = _norm(_cross(d, (0.0, 0.0, 1.0) if abs(d[2]) < 0.9 else (1.0, 0.0, 0.0)))
    other = _cross(d, side)
    spot = lambda k, s, o: tuple(d[i] * k + side[i] * s + other[i] * o for i in range(3))
    points = [spot(length * 0.35, 0, 0), spot(-length * 0.65, 0, 0), spot(0, width, 0), spot(0, 0, width), spot(0, -width, 0), spot(0, 0, -width)]
    b.add(points, [(0, 1, 0)] * 2 + [_norm(tuple(p[i] + d[i] * 0.01 + (0, 0.6 * width, 0)[i] for i in range(3))) for p in points[2:]],
          [t for k in range(4) for t in ((0, 2 + k, 2 + (k + 1) % 4), (1, 2 + k, 2 + (k + 1) % 4))], [rgb(head), rgb(tail)] + [rgb(mix(head, tail, 0.25))] * 4, solid=False)


def firework(kind):
    """A rocket rises from the origin, bursts at RISE and is gone at the end. `progress` BURST_AT is the moment of the burst."""
    b, r = Burst(), random.Random(kind)
    ease = lambda t: 1 - (1 - t) ** 2
    _spark(b, (0, 1, 0), 0.9, 0.14, WHITE, AMBER)
    b.piece(0.0, BURST_AT + 0.01, (0, 0, 0), (0, RISE, 0), peak=0.05)
    for i in range(14):
        birth = 0.02 + 0.019 * i
        b.gem(0.085, (LEMON, AMBER, FIRE)[i % 3])
        b.piece(birth, birth + 0.13, (r.uniform(-0.05, 0.05), RISE * ease(birth / BURST_AT) - 0.3, 0), drop=0.25, peak=0.2)
    b.spikes(1.0, WHITE, LEMON, core=0.35, squash=1.0)
    b.piece(BURST_AT - 0.012, BURST_AT + 0.14, (0, RISE, 0), peak=0.3)

    def cloud(ways, colors, length, width, drop, late=0.0, ends=(0.82, 1.0), peak=0.3):
        for i, way in enumerate(ways):
            head, tail = colors[i % len(colors)]
            _spark(b, way, length, width, head, tail)
            b.piece(BURST_AT + late, r.uniform(*ends), (0, RISE, 0), way, drop=drop * r.uniform(0.85, 1.15), peak=peak)

    scaled = lambda ways, size: [tuple(c * size * k for c in w) for w in ways for k in (r.uniform(0.93, 1.05),)]
    sphere = lambda count, size: scaled(_ball_of_directions(count, r), size)
    if kind == "red":
        cloud(sphere(64, 2.5), [("#FFD9B0", CORAL), ("#FF9A5C", EMBER)], 0.62, 0.085, 0.7)
        cloud(sphere(26, 1.35), [(WHITE, AMBER)], 0.42, 0.08, 0.5, ends=(0.66, 0.85))
    elif kind == "blue":
        cloud(sphere(64, 2.5), [(WHITE, SKY), (SKY, "#2F8CE8")], 0.62, 0.085, 0.7)
        cloud(sphere(26, 1.35), [(WHITE, LEMON)], 0.42, 0.08, 0.5, ends=(0.66, 0.85))
    elif kind == "gold":
        # A willow: three waves of sparks on the same ways, so that long arms hang down.
        ways = sphere(44, 2.7)
        for wave in range(4):
            cloud([tuple(c * (1 - 0.16 * wave) for c in w) for w in ways], [((WHITE, LEMON, AMBER, FIRE)[wave], (LEMON, AMBER, FIRE, EMBER)[wave])],
                  0.5 - 0.06 * wave, 0.085 - 0.012 * wave, 1.7 - 0.4 * wave, late=0.012 * wave)
    elif kind == "star":
        rim = [((1.0 if i % 2 == 0 else 0.45) * math.sin(i * math.pi / 5), (1.0 if i % 2 == 0 else 0.45) * math.cos(i * math.pi / 5)) for i in range(10)]
        line = [(p[0] + (q[0] - p[0]) * k / 5, p[1] + (q[1] - p[1]) * k / 5) for p, q in zip(rim, rim[1:] + rim[:1]) for k in range(5)]
        for size, colors in ((2.7, [(WHITE, AMBER)]), (1.75, [(LEMON, FIRE)])):
            cloud([(x * size, y * size, 0.0) for x, y in line], colors, 0.4, 0.095, 0.35, ends=(0.84, 0.98))
    else:
        # A planet: a white ball in a tilted ring.
        tilt = rot(24, 0, 22)
        ring = [tuple(sum(row[k] * v[k] for k in range(3)) for row in tilt) for v in ((math.cos(a) * 2.9, 0.0, math.sin(a) * 2.9) for a in (i * math.tau / 44 for i in range(44)))]
        cloud(ring, [("#FFD9B0", CORAL)], 0.5, 0.09, 0.5)
        cloud(sphere(40, 1.45), [(WHITE, SKY), (WHITE, LEMON)], 0.42, 0.085, 0.45, ends=(0.72, 0.92))
    return b.finish()


# ---------- confetti ----------
PAPER = [LEMON, CORAL, SKY, WHITE, AMBER, "#3E7BE0"]
RAIN_SECONDS = 10.0  # one loop
RAIN_FROM = 0.4  # it starts together with the first fireworks, at 4.0 s


def _paper(b, r, size=0.15):
    b.box((size, 0.018, size * r.uniform(0.55, 0.75)), (0, -0.009, 0), r.choice(PAPER), bevel=0.0, solid=False)


def popper():
    """Paper shot from the corners of the stage across the podium."""
    b, r = Burst(), random.Random(64)
    for side in (-1, 1):
        for i in range(46):
            _paper(b, r, r.uniform(0.13, 0.19))
            up, across = r.uniform(3.0, 5.4), r.uniform(-1.2, 3.6)
            b.piece(r.uniform(0.0, 0.07), r.uniform(0.75, 1.0), (side * 3.25, FLOOR + 0.5, 1.35), (-side * across, 2 * up * 0.8, r.uniform(-0.9, 1.1)),
                    drop=2 * up * 0.8 + r.uniform(-1.2, 0.8), turns=r.uniform(1.5, 3.5), peak=0.1)
        b.spikes(0.5, WHITE, LEMON)
        b.piece(-0.02, 0.09, (side * 3.3, FLOOR + 0.62, 1.4), peak=0.4)
    return b.finish()


def rain(part):
    """Paper that falls for ever. `late` are the pieces of the second part of the loop, `wrap` the same ones a loop earlier,
    `early` all others. The ceremony plays only `late`, and the calm state goes on with all three without a jump."""
    b, r = Burst(), random.Random(90)
    count = 110
    for i in range(count):
        birth, life = (i + r.random()) / count, r.uniform(0.34, 0.4)
        x, y, z = r.uniform(-8.5, 8.5), r.uniform(5.6, 7.4), r.uniform(-1.0, 3.4)
        fall, drift, turns, size = y - r.uniform(-0.1, 0.5), r.uniform(-0.8, 0.8), r.uniform(2, 5), r.uniform(0.11, 0.16)
        # The same pieces in every part.
        state = r.getstate()
        if (part == "early") == (birth < RAIN_FROM):
            _paper(b, r, size)
            start = birth - 1 if part == "wrap" else birth
            # Half of the way is eased out and half accelerated: together an even fall.
            b.piece(start, start + life, (x, y, z), (drift, -fall, 0), drop=-fall, turns=turns, peak=0.12)
        r.setstate(state)
        r.random(), r.random()
    return b.finish()


def settled():
    """Paper that stays on the floor and on the stage. It appears piece by piece where the falling paper has come down."""
    b, r = Burst(), random.Random(15)
    for _ in range(150):
        x, z = r.uniform(-9, 9), r.uniform(-3.5, 5.5)
        if abs(x) < 2.7 and z > 2:
            continue  # the buttons lie over it
        inside = abs(x) < STAGE[0] / 2 + 0.2 and abs(z - STAGE_Z) < STAGE[1] / 2 + 0.2
        on_top = abs(x) < STAGE[0] / 2 - 0.25 and 1.15 < z < STAGE_Z + STAGE[1] / 2 - 0.12
        if inside and not on_top:
            continue
        turn = rot(0, r.uniform(0, 180))
        size = r.uniform(0.12, 0.18)
        b.box((size, 0.018, size * 0.65), (0, 0, 0), r.choice(PAPER), bevel=0.0, turn=turn, solid=False)
        # Larger than it needs to be in time: it never comes to the part of its life in which it shrinks.
        birth = r.uniform(0.52, 0.97)
        b.piece(birth, birth + 4, (x, (FLOOR if on_top else 0.0) + 0.012, z), peak=0.008 if birth > 0.9 else 0.01)
    return b.finish()


def landing():
    """Where a tank comes down on its place: dust and small stars around it."""
    b, r = Burst(), random.Random(21)
    for i, (x, z) in enumerate(_around(12, r)):
        b.puff(r.uniform(0.15, 0.22), "#D9BE98", "#FFF3DC", 40 + i)
        b.piece(0.0, r.uniform(0.6, 0.85), (x * 0.75, 0.1, z * 0.6), (x * 0.55, 0.2, z * 0.4), peak=0.25)
    for i, (x, z) in enumerate(_around(8, r)):
        _star(b, 0.13, (0, 0, 0), 0.05, (LEMON, AMBER))
        b.piece(0.0, r.uniform(0.75, 1.0), (x * 0.7, 0.15, z * 0.5), (x * 0.8, 1.7, z * 0.5), drop=1.2, peak=0.2)
    return b.finish()


# Name -> how to make it, half size of the space it takes, height.
EFFECTS = {
    **{"firework_" + kind: ((lambda kind=kind: firework(kind)), 3.2, RISE + 3.2) for kind in ("red", "blue", "gold", "star", "planet")},
    "ceremony_bulbs": (bulbs, 4.4, 4.6),
    "ceremony_popper": (popper, 7.5, 7.5),
    "ceremony_rain_late": ((lambda: rain("late")), 9.5, 7.6),
    "ceremony_rain_wrap": ((lambda: rain("wrap")), 9.5, 7.6),
    "ceremony_rain_early": ((lambda: rain("early")), 9.5, 7.6),
    "ceremony_settled": (settled, 9.5, 1.2),
    "ceremony_landing": (landing, 2.0, 1.6),
}


# ---------- motion ----------
LENGTH = 10.0
STEP = 1 / 30
CASES = ("ranked", "draw", "solo")
SECOND_LANDS, FIRST_LANDS = 2.0, 4.0
number = lambda v: "%.5g" % (0.0 if abs(v) < 5e-6 else v)
vector = lambda v: "Vector%d(%s)" % (len(v), ", ".join(number(c) for c in v))
smooth = lambda t: (lambda k: k * k * (3 - 2 * k))(min(max(t, 0.0), 1.0))

# Every rocket: kind, moment of the burst, seconds of the rise before it, moment of its end, place in the frame, depth, size.
# The moments and the sides are those of the sounds in tools/audio/ceremony.py. A place outside of the frame is seen only in a
# wide or a high window.
ROCKETS = [
    ("star", 4.0, 1.0, 5.9, 0.09, 0.17, -7.6, 1.3), ("red", 4.0, 0.85, 5.8, 0.92, 0.15, -7.8, 1.2), ("gold", 4.0, 0.9, 5.9, 0.5, -0.45, -7.9, 1.2),
    ("blue", 5.2, 0.85, 7.0, 0.88, 0.1, -7.6, 1.4), ("planet", 5.2, 0.7, 7.0, -0.2, 0.18, -7.8, 1.2),
    ("gold", 6.4, 0.9, 8.3, 0.1, 0.1, -7.6, 1.4), ("red", 6.4, 0.8, 8.2, 1.25, 0.2, -7.8, 1.2), ("star", 6.4, 0.8, 8.2, 0.72, -0.5, -7.9, 1.2),
    ("planet", 7.4, 0.8, 9.1, 0.87, 0.1, -7.6, 1.35), ("blue", 7.4, 0.8, 9.1, 0.2, -0.38, -7.9, 1.2),
    ("star", 8.5, 0.9, 9.96, 0.5, 0.03, -7.4, 1.7), ("red", 8.5, 0.72, 9.9, 0.07, 0.16, -7.6, 1.45), ("blue", 8.5, 0.6, 9.9, 0.94, 0.16, -7.6, 1.45),
    ("gold", 8.5, 0.8, 9.96, -0.3, 0.14, -7.8, 1.4), ("gold", 8.5, 0.8, 9.96, 1.3, 0.14, -7.8, 1.4), ("planet", 8.5, 0.8, 9.9, 0.5, -0.6, -7.9, 1.5),
    # The last four are small and in four places.
    ("gold", 8.7, 0.45, 9.9, 0.04, 0.3, -7.3, 0.6), ("star", 8.9, 0.45, 9.97, 0.96, 0.29, -7.3, 0.6),
    ("blue", 9.1, 0.45, 9.98, 0.25, 0.07, -7.3, 0.6), ("red", 9.3, 0.45, 9.98, 0.76, 0.07, -7.3, 0.65),
]
# Small ones far behind the hills, in the calm state only.
FAR = [("gold", 1.6, 0.1, 0.24), ("blue", 4.4, 0.88, 0.22), ("red", 7.2, 0.22, 0.2)]
FAR_SIZE, FAR_SECONDS, FAR_RISE = 0.42, 1.9, 0.65


def rocket_place(u, v, z, size):
    x, y, z = from_frame(u, v, z)
    return x, y - RISE * size, z


def _homes(case):
    """Name of a place -> where its tank stands, from which side it comes and when it lands. None: not in this case."""
    top = lambda height: FLOOR + height
    return {
        "First": {"ranked": ((-SIDE, top(FIRST), 0.0), -1, FIRST_LANDS), "solo": ((0.0, top(ALONE), 0.0), -1, FIRST_LANDS)}.get(case),
        "FirstLeft": ((-SIDE, top(SHARED), 0.0), -1, FIRST_LANDS) if case == "draw" else None,
        "FirstRight": ((SIDE, top(SHARED), 0.0), 1, FIRST_LANDS) if case == "draw" else None,
        "Second": ((SIDE, top(SECOND), 0.0), 1, SECOND_LANDS) if case == "ranked" else None,
    }


DRIVE_SECONDS, JUMP_SECONDS = 1.05, 0.62
OUTSIDE, TAKE_OFF = 10.5, 5.1


def tank_motion(name, home, side, lands):
    """Position, rotation and scale at a time: it drives in from outside, jumps onto its place and hops for joy with the fireworks."""
    leaves, starts = lands - JUMP_SECONDS, lands - JUMP_SECONDS - DRIVE_SECONDS
    # Start, length, height, turns.
    hops = {
        "First": [(5.2, 0.36, 0.26, 0), (6.4, 0.62, 0.62, 1), (7.4, 0.36, 0.26, 0), (8.5, 0.44, 0.42, 0), (9.0, 0.36, 0.26, 0)],
        "FirstLeft": [(5.2, 0.36, 0.26, 0), (6.4, 0.62, 0.6, 1), (8.5, 0.44, 0.42, 0), (9.0, 0.36, 0.26, 0)],
        "FirstRight": [(5.56, 0.36, 0.26, 0), (7.4, 0.62, 0.6, -1), (8.5, 0.44, 0.42, 0), (9.0, 0.36, 0.26, 0)],
        "Second": [(4.25, 0.32, 0.16, 0), (8.6, 0.34, 0.18, 0)],
    }[name]
    facing = side * (180 - YAW)
    if home[0] == 0:
        facing = -(180 - 24)

    def at(t):
        position, yaw, pitch, squash = list(home), facing, 0.0, 1.0
        if t < leaves:
            k = min(max((t - starts) / DRIVE_SECONDS, 0.0), 1.0)
            # Fast from outside, slower before the jump.
            position = [side * (OUTSIDE + (TAKE_OFF - OUTSIDE) * (1 - (1 - k) ** 1.5)), 0.012 * abs(math.sin(k * 28)), home[2]]
            yaw = side * 90
            squash = 1.0 - 0.2 * smooth((k - 0.86) / 0.14)
        elif t < lands:
            k = (t - leaves) / JUMP_SECONDS
            for i in (0, 1):
                start = (side * TAKE_OFF, 0.0)[i]
                position[i] = start + (home[i] - start) * k
            position[1] += 4 * 1.25 * k * (1 - k)
            yaw = side * 90 + (facing - side * 90) * smooth(k)
            pitch = 24 * math.sin(math.pi * k) * (1 - 1.3 * k)
            squash = 0.8 + 0.32 * smooth(k / 0.18) - 0.06 * smooth((k - 0.6) / 0.4)
        else:
            moments = [(lands, 0.27)]
            for start, length, height, turns in hops:
                if start <= t < start + length:
                    k = (t - start) / length
                    position[1] += 4 * height * k * (1 - k)
                    yaw += 360 * turns * smooth(k)
                    pitch = 7 * math.sin(math.pi * k)
                    squash = 1.0 + 0.08 * math.sin(math.pi * k)
                    moments = []
                    break
                if start - 0.12 <= t < start:
                    squash = 1.0 - 0.14 * smooth((t - start + 0.12) / 0.12)
                    moments = []
                    break
                if t >= start + length:
                    moments.append((start + length, 0.06 + 0.3 * height))
            if moments:
                start, size = moments[-1]
                squash = 1.0 - size * math.exp(-(t - start) / 0.13) * math.cos((t - start) * 21)
        wide = TANK_SCALE / math.sqrt(squash)
        return tuple(position), (math.radians(pitch), math.radians(yaw), 0.0), (wide, TANK_SCALE * squash, wide)
    times = [starts, leaves, lands] + [t for start, length, _h, _t in hops for t in (start, start + length)]
    return at, starts, times


def _samples(times, end=LENGTH):
    """Even steps plus a pair of keys around every moment at which a motion turns."""
    result = {round(i * STEP, 4) for i in range(int(round(end / STEP)) + 1)}
    return sorted(result | {round(t, 4) for t in times} | {round(t - 0.004, 4) for t in times if t > 0.01})


def _slim(keys):
    """Drops the keys between two equal ones."""
    items = list(keys.items())
    return dict(item for i, item in enumerate(items) if i in (0, len(items) - 1) or not items[i - 1][1] == item[1] == items[i + 1][1])


def _step(value):
    return "true" if value else "false"


def _swing(size, period, phase=0.0, end=LENGTH, count=8):
    """A pendulum. Whole periods fit into the length, so the calm state goes on where the ceremony ends."""
    steps = int(round(end / period)) * count
    return {round(end * i / steps, 4): size * math.sin(math.tau * i / count + phase) for i in range(steps + 1)}


def _alive():
    """What moves all the time, the same in every animation."""
    tracks = {}
    for path, size, period, phase, axis in (
            ("Set/HangingA:rotation", 0.016, 5.0, 0.0, 2), ("Set/HangingB:rotation", 0.019, 10 / 3, 2.0, 2),
            ("Set/FlagLeft:rotation", 0.2, 2.5, 0.5, 1), ("Set/FlagRight:rotation", 0.2, 2.5, 2.4, 1)):
        tracks[path] = {t: vector(tuple(v if k == axis else 0.0 for k in range(3))) for t, v in _swing(size, period, phase, count=12).items()}
    loops = 4
    tracks["Bulbs/Burst:instance_shader_parameters/progress"] = {
        round(LENGTH * i / loops - gap, 4): value for i in range(loops) for gap, value in ((0.0, "0.0"), (-LENGTH / loops + 0.0002, "1.0"))}
    return tracks


PROGRESS = "/Burst:instance_shader_parameters/progress"


def timeline(case):
    """Property path -> {time: value}. Every case sets the same properties, so that nothing of another one is left."""
    tracks = _alive()
    spots = [CAMERA_SECONDS * i / 40 for i in range(41)]
    blend = lambda a, b, t: a + (b - a) * (lambda k: k ** 3 * (k * (6 * k - 15) + 10))(t / CAMERA_SECONDS)
    tracks["Camera:position"] = {round(t, 4): vector(tuple(blend(a, b, t) for a, b in zip(START, CAMERA))) for t in spots}
    tracks["Camera:rotation"] = {round(t, 4): vector((math.radians(blend(START_PITCH, PITCH, t)), 0.0, 0.0)) for t in spots}
    for other in CASES:
        tracks["Set/%s:visible" % other.capitalize()] = {0: _step(other == case)}

    for name, home in _homes(case).items():
        if home is None:
            tracks[name + ":visible"] = {0: "false"}
            tracks[name + ":position"], tracks[name + ":rotation"] = {0: vector((0.0, 0.0, 0.0))}, {0: vector((0.0, 0.0, 0.0))}
            tracks[name + ":scale"] = {0: vector((TANK_SCALE,) * 3)}
            continue
        at, starts, times = tank_motion(name, *home)
        moments = _samples(times)
        tracks[name + ":visible"] = {0: "false", round(starts, 4): "true"}
        for k, kind in enumerate(("position", "rotation", "scale")):
            tracks["%s:%s" % (name, kind)] = _slim({t: vector(at(t)[k]) for t in moments})
    # Two clouds of dust are enough: nobody lands at the same time as two others.
    lands = {"ranked": ((SIDE, SECOND, SECOND_LANDS), (-SIDE, FIRST, FIRST_LANDS)), "draw": ((SIDE, SHARED, FIRST_LANDS), (-SIDE, SHARED, FIRST_LANDS)),
             "solo": ((0.0, ALONE, FIRST_LANDS), None)}[case]
    for index, landed in enumerate(lands):
        name = "Landing%d" % (index + 1)
        x, height, moment = landed or (0.0, 0.0, 0.0)
        tracks[name + ":position"] = {0: vector((x, FLOOR + height, 0.0))}
        tracks[name + PROGRESS] = {0: "0.0", moment: "0.0", moment + 0.8: "1.0"} if landed else {0: "0.0"}

    for index, (_kind, burst, rise, end, *_place) in enumerate(ROCKETS):
        name, start = "Rocket%02d" % (index + 1), round(burst - rise, 4)
        tracks[name + ":visible"] = {0: "false", start: "true", end: "false"}
        tracks[name + PROGRESS] = {0: "0.0", start: "0.0", burst: "%g" % BURST_AT, end: "1.0"}
    for index in range(len(FAR)):
        tracks["Far%d:visible" % (index + 1)] = {0: "false"}
        tracks["Far%d%s" % (index + 1, PROGRESS)] = {0: "0.0"}
    for name, moment in (("Popper1", 4.0), ("Popper2", 8.5)):
        end = min(moment + 2.6, 9.98)
        tracks[name + ":visible"] = {0: "false", moment: "true", end: "false"}
        tracks[name + PROGRESS] = {0: "0.0", moment: "0.0", end: "1.0"}
    tracks["RainLate" + PROGRESS] = {0: "0.0", LENGTH: "1.0"}
    tracks["Settled" + PROGRESS] = {0: "0.0", LENGTH: "1.0"}
    for name in ("RainWrap", "RainEarly"):
        tracks[name + ":visible"] = {0: "false"}
        tracks[name + PROGRESS] = {0: "0.0"}
    tracks.update(_interface(case))
    return tracks


def calm():
    """Goes on after any of the cases and touches nothing that belongs to only one of them."""
    tracks = _alive()
    tracks["Camera:position"] = {0: vector(CAMERA)}
    tracks["Camera:rotation"] = {0: vector((math.radians(PITCH), 0.0, 0.0))}
    for name in ("RainLate", "RainWrap", "RainEarly"):
        tracks[name + PROGRESS] = {0: "0.0", LENGTH: "1.0"}
        if name != "RainLate":
            tracks[name + ":visible"] = {0: "true"}
    tracks["Settled" + PROGRESS] = {0: "1.0"}
    for index in range(len(ROCKETS)):
        tracks["Rocket%02d:visible" % (index + 1)] = {0: "false"}
    for name in ("Popper1", "Popper2"):
        tracks[name + ":visible"] = {0: "false"}
    for index, (_kind, burst, _u, _v) in enumerate(FAR):
        start, end = round(burst - FAR_RISE, 4), burst + FAR_SECONDS
        tracks["Far%d:visible" % (index + 1)] = {0: "false", start: "true", end: "false"}
        tracks["Far%d%s" % (index + 1, PROGRESS)] = {0: "0.0", start: "0.0", burst: "%g" % BURST_AT, end: "1.0"}
    tracks["Interface/Frame/Area/Buttons:visible"] = {0: "true"}
    return tracks


# ---------- interface ----------
SIGN_V = 0.118
TAG_Y, TAG_Z = 0.47, STAGE_Z + STAGE[1] / 2
# The tags lie in front of the places, so they are nearer to the camera: moved inward a little, they look centered under them.
TAG_INWARD = 0.985
TAGS = {"First": 0, "FirstLeft": -SIDE, "FirstRight": SIDE, "Second": SIDE}
AREA = "Interface/Frame/Area/"


def _pop(moment):
    """Grows a little too large and comes back."""
    return {0: "Vector2(0.01, 0.01)", moment: "Vector2(0.01, 0.01)", moment + 0.14: "Vector2(1.12, 1.12)", moment + 0.24: "Vector2(0.97, 0.97)", moment + 0.32: "Vector2(1, 1)"}


def _interface(case):
    tracks = {}
    for name, home in _homes(case).items():
        path = AREA + name + "Tag"
        x = home[0][0] if home else TAGS[name]
        moment = home[2] + 0.1 if home else 0
        tracks[path + ":visible"] = {0: "false", moment: "true"} if home else {0: "false"}
        for side in ("left", "right"):
            tracks["%s:anchor_%s" % (path, side)] = {0: "%.5g" % to_frame(x * TAG_INWARD, TAG_Y, TAG_Z)[0]}
        tracks[path + "/Card:offset_transform_scale"] = _pop(moment) if home else {0: "Vector2(1, 1)"}
    # The sign comes down on its ropes, the board goes a little too far and swings back.
    drop = {0.0: -300, 0.16: 14, 0.27: -7, 0.38: 3, 0.48: 0}
    tracks[AREA + "Sign:visible"] = {0: "false", 4.0: "true"}
    tracks[AREA + "Sign/Caption:offset_transform_position"] = {0: "Vector2(0, -300)", **{round(4.0 + t, 4): "Vector2(0, %d)" % y for t, y in drop.items()}}
    tracks[AREA + "Buttons:visible"] = {0: "false", LENGTH: "true"}
    return tracks


def library():
    """All animations as sub-resources."""
    lines, names = [], [*CASES, "calm"]
    made = {name: timeline(name) for name in CASES}
    assert len({frozenset(tracks) for tracks in made.values()}) == 1
    made["calm"] = calm()
    assert set(made["calm"]) <= set(made["solo"])
    for name in names:
        lines += ['\n[sub_resource type="Animation" id="%s"]' % name, 'resource_name = "%s"' % name, "length = %s" % LENGTH, "step = 0.1"]
        if name == "calm":
            lines.append("loop_mode = 1")
        for i, (path, keys) in enumerate(made[name].items()):
            head = "tracks/%d/" % i
            lines += [head + 'type = "value"', head + "imported = false", head + "enabled = true", head + 'path = NodePath("%s")' % path,
                      head + "interp = 1", head + "loop_wrap = false", head + "keys = {",
                      '"times": PackedFloat32Array(%s),' % ", ".join("%g" % t for t in keys),
                      '"transitions": PackedFloat32Array(%s),' % ", ".join("1" for _ in keys),
                      '"update": %d,' % path.endswith(":visible"), '"values": [%s]' % ", ".join(keys.values()), "}"]
    return lines + ['\n[sub_resource type="AnimationLibrary" id="library"]', "_data = {", ",\n".join('&"%s": SubResource("%s")' % (n, n) for n in names), "}"]


FULL = "layout_mode = %d\nanchors_preset = 15\nanchor_right = 1.0\nanchor_bottom = 1.0\ngrow_horizontal = 2\ngrow_vertical = 2\nmouse_filter = 2"
CENTERED = "layout_mode = 1\nanchors_preset = 8\nanchor_left = 0.5\nanchor_top = 0.5\nanchor_right = 0.5\nanchor_bottom = 0.5\ngrow_horizontal = 2\ngrow_vertical = 2\nmouse_filter = 2"


def _interface_nodes():
    # The area keeps the shape of the frame of the camera, so a point in it always lies over the same place of the scene.
    lines = ['\n[node name="Interface" type="Control" parent="."]\n' + FULL % 3 + '\ntheme = ExtResource("theme")',
             '\n[node name="Frame" type="AspectRatioContainer" parent="Interface"]\n' + FULL % 1 + "\nratio = %g" % (HALF_WIDTH / HALF_HEIGHT),
             '\n[node name="Area" type="Control" parent="Interface/Frame"]\nlayout_mode = 2\nmouse_filter = 2']
    spot = lambda u, v: "layout_mode = 1\nanchors_preset = -1\nanchor_left = %.5g\nanchor_top = %.5g\nanchor_right = %.5g\nanchor_bottom = %.5g\nmouse_filter = 2" % (u, v, u, v)
    texts = {"First": ("You", "123456"), "FirstLeft": ("You", "123456"), "FirstRight": ("Computer", "123456"), "Second": ("Computer", "98765")}
    for name, x in TAGS.items():
        lines.append('\n[node name="%sTag" type="Control" parent="Interface/Frame/Area"]\nvisible = false\n' % name + spot(*to_frame(x * TAG_INWARD, TAG_Y, TAG_Z)))
        lines.append('\n[node name="Card" type="PanelContainer" parent="%s%sTag"]\n' % (AREA, name) + CENTERED
                     + '\noffset_transform_enabled = true\noffset_transform_pivot_ratio = Vector2(0.5, 0.5)\ntheme_override_styles/panel = SubResource("tag")')
        lines.append('\n[node name="Lines" type="VBoxContainer" parent="%s%sTag/Card"]\nlayout_mode = 2\nmouse_filter = 2\ntheme_override_constants/separation = -8' % (AREA, name))
        for kind, text, more in (("Name", texts[name][0], ""), ("Score", texts[name][1], '\ntheme_type_variation = &"ScoreLabel"\ntheme_override_font_sizes/font_size = 46')):
            lines.append('\n[node name="%s%s" type="Label" parent="%s%sTag/Card/Lines"]\nunique_name_in_owner = true\nlayout_mode = 2%s\ntext = "%s"\nhorizontal_alignment = 1' % (
                name, kind, AREA, name, more, text))
    lines.append('\n[node name="Sign" type="Control" parent="Interface/Frame/Area"]\nvisible = false\n' + spot(0.5, SIGN_V))
    lines.append('\n[node name="Caption" type="Label" parent="Interface/Frame/Area/Sign"]\nunique_name_in_owner = true\n' + CENTERED
                 + '\noffset_transform_enabled = true\ntheme_type_variation = &"HeadingLabel"\ntheme_override_font_sizes/font_size = 62\ntheme_override_styles/normal = SubResource("sign")\ntext = "You win!"\nhorizontal_alignment = 1')
    for name, u in (("RopeLeft", 0.0), ("RopeRight", 1.0)):
        inward = 44 if u == 0 else -44
        lines.append('\n[node name="%s" type="Panel" parent="Interface/Frame/Area/Sign/Caption"]\nshow_behind_parent = true\nlayout_mode = 1\nanchors_preset = -1\nanchor_left = %g\nanchor_right = %g' % (name, u, u)
                     + '\noffset_left = %d\noffset_top = -3000\noffset_right = %d\noffset_bottom = 8\nmouse_filter = 2\ntheme_override_styles/panel = SubResource("rope")' % (inward - 4, inward + 4))
    lines.append('\n[node name="Buttons" type="HBoxContainer" parent="Interface/Frame/Area"]\nunique_name_in_owner = true\nvisible = false\nlayout_mode = 1\nanchors_preset = 7\nanchor_left = 0.5\nanchor_top = 1.0\nanchor_right = 0.5\nanchor_bottom = 1.0'
                 "\noffset_bottom = -10\ngrow_horizontal = 2\ngrow_vertical = 0\nmouse_filter = 2\ntheme_override_constants/separation = 100")
    near = lambda path: "".join('\nfocus_neighbor_%s = NodePath("%s")' % (side, path) for side in ("left", "top", "right", "bottom"))
    lines.append('\n[node name="PlayAgain" type="Button" parent="Interface/Frame/Area/Buttons"]\nunique_name_in_owner = true\nlayout_mode = 2\nsize_flags_vertical = 4\ntheme_type_variation = &"PlayButton"\ntext = "Play again"' + near("../MainMenu"))
    lines.append('\n[node name="MainMenu" type="Button" parent="Interface/Frame/Area/Buttons"]\nunique_name_in_owner = true\nlayout_mode = 2\nsize_flags_vertical = 4\ntext = "Main menu"' + near("../PlayAgain"))
    return lines


STYLES = """
[sub_resource type="StyleBoxFlat" id="tag"]
content_margin_left = 14.0
content_margin_top = 4.0
content_margin_right = 14.0
content_margin_bottom = 10.0
bg_color = Color(0.9647, 0.9137, 0.8235, 1)
border_width_left = 4
border_width_top = 4
border_width_right = 4
border_width_bottom = 9
border_color = Color(0.6039, 0.4157, 0.2588, 1)
corner_radius_top_left = 16
corner_radius_top_right = 16
corner_radius_bottom_right = 16
corner_radius_bottom_left = 16
corner_detail = 10

[sub_resource type="StyleBoxFlat" id="sign"]
content_margin_left = 40.0
content_margin_top = 10.0
content_margin_right = 40.0
content_margin_bottom = 20.0
bg_color = Color(0.9647, 0.9137, 0.8235, 1)
border_width_left = 8
border_width_top = 8
border_width_right = 8
border_width_bottom = 16
border_color = Color(0.6039, 0.4157, 0.2588, 1)
corner_radius_top_left = 26
corner_radius_top_right = 26
corner_radius_bottom_right = 26
corner_radius_bottom_left = 26
corner_detail = 10

[sub_resource type="StyleBoxFlat" id="rope"]
bg_color = Color(0.7882, 0.6627, 0.4863, 1)
border_width_right = 3
border_color = Color(0.4314, 0.2706, 0.1529, 1)

[sub_resource type="ProceduralSkyMaterial" id="sky_material"]
sky_top_color = Color(0.78, 0.89, 1, 1)
sky_horizon_color = Color(0.93, 0.9, 0.85, 1)
ground_bottom_color = Color(0.62, 0.47, 0.33, 1)
ground_horizon_color = Color(0.85, 0.74, 0.6, 1)
sun_angle_max = 0.0

[sub_resource type="Sky" id="sky"]
sky_material = SubResource("sky_material")
radiance_size = 1
process_mode = 1

[sub_resource type="Environment" id="environment"]
background_mode = 1
background_color = Color(0.03, 0.07, 0.19, 1)
sky = SubResource("sky")
ambient_light_source = 3
ambient_light_energy = 0.42
reflected_light_source = 2
tonemap_mode = 3
tonemap_exposure = %g
tonemap_white = 6.0
""" % EXPOSURE


def _basis(turn, at):
    return "Transform3D(%s, %s)" % (", ".join(number(v) for row in turn for v in row), ", ".join(number(v) for v in at))


def scene(folder):
    """Text of ceremony.tscn. `folder`: its resource path."""
    move = lambda x, y, z, s=1.0: "Transform3D(%g, 0, 0, 0, %g, 0, 0, 0, %g, %.5g, %.5g, %.5g)" % (s, s, s, x, y, z)
    lines = ["[gd_scene format=3]\n", '[ext_resource type="PackedScene" path="%s/ceremony_set.tscn" id="set"]' % folder]
    lines += ['[ext_resource type="PackedScene" path="%s/%s.tscn" id="%s"]' % (folder, name, name) for name in EFFECTS]
    lines += ['[ext_resource type="Script" path="res://game/view/field_camera.gd" id="camera"]', '[ext_resource type="Theme" path="res://game/assets/ui/diorama_ui.tres" id="theme"]']
    lines += [STYLES] + library()
    # Its own motion is smooth without the interpolation of physics, which would drag things through the picture after a skip.
    lines.append('\n[node name="Ceremony" type="Node3D"]\nphysics_interpolation_mode = 2')
    lines.append('\n[node name="Camera" type="Camera3D" parent="."]\ntransform = %s\nenvironment = SubResource("environment")\nfov = 39.6\nfar = 80.0\nscript = ExtResource("camera")' % _basis(rot(PITCH), CAMERA))
    # Light from the front left, so that the fronts are bright.
    lines.append('\n[node name="Sun" type="DirectionalLight3D" parent="."]\ntransform = %s\nlight_color = Color(1, 0.93, 0.82, 1)\nlight_energy = 1.75\nshadow_enabled = true\nshadow_blur = 1.2\n'
                 "directional_shadow_mode = 0\ndirectional_shadow_max_distance = 22.0" % _basis(rot(-40, -28), (0, 10, 0)))
    lines.append('\n[node name="Set" parent="." instance=ExtResource("set")]')
    effect = lambda name, scene_name, place, hidden=False: lines.append('\n[node name="%s" parent="." instance=ExtResource("%s")]%s%s' % (
        name, scene_name, "\ntransform = " + place if place else "", "\nvisible = false" if hidden else ""))
    effect("Bulbs", "ceremony_bulbs", "")
    for name in _homes("ranked"):
        lines.append('\n[node name="%s" type="Node3D" parent="."]\nunique_name_in_owner = true\ntransform = %s\nvisible = false' % (name, move(0, 0, 0, TANK_SCALE)))
    for index, (kind, _burst, _rise, _end, u, v, z, size) in enumerate(ROCKETS):
        effect("Rocket%02d" % (index + 1), "firework_" + kind, move(*rocket_place(u, v, z, size), size), True)
    for index, (kind, _burst, u, v) in enumerate(FAR):
        effect("Far%d" % (index + 1), "firework_" + kind, move(*rocket_place(u, v, -11.5, FAR_SIZE), FAR_SIZE), True)
    effect("Landing1", "ceremony_landing", "")
    effect("Landing2", "ceremony_landing", "")
    effect("Popper1", "ceremony_popper", "", True)
    effect("Popper2", "ceremony_popper", "", True)
    effect("RainLate", "ceremony_rain_late", "")
    effect("RainWrap", "ceremony_rain_wrap", "", True)
    effect("RainEarly", "ceremony_rain_early", "", True)
    effect("Settled", "ceremony_settled", "")
    lines += _interface_nodes()
    lines.append('\n[node name="Timeline" type="AnimationPlayer" parent="."]\nunique_name_in_owner = true\nlibraries = {\n&"": SubResource("library")\n}')
    return "\n".join(lines) + "\n"
