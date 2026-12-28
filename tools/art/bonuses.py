"""Bonus models. All share a stand and a thick outline, the figure above it swings gently.

Figures are built upright, facing +Z, then lean back toward the camera and stand above the treetops.
"""
import math

import tanks
from effects import BONUS, BONUS_CENTER, BONUS_RING, Burst
from mesh_kit import Mesh, _cross, _norm, circle, rot, rounded

YELLOW, CREAM, DARK = "#FFC21F", "#FFF6E0", "#2F3440"
FRONT = rot(90)  # turns the axis of a disc toward the viewer
BACK = (0, 0.866, 0.5)  # toward the camera
LEAN, CENTER = rot(-42), (0, 0.78, 0.02)


def star():
    """Thick faceted star."""
    m = Mesh()
    rim = []
    for i in range(10):
        a, r = math.pi / 2 + i * math.pi / 5, 0.4 if i % 2 == 0 else 0.19
        rim.append((r * math.cos(a), r * math.sin(a) - 0.02))
    for i in range(10):
        (x1, y1), (x2, y2) = rim[i], rim[(i + 1) % 10]
        for z in (1, -1):
            spots = [(x1, y1, 0.05 * z), (x2, y2, 0.05 * z), (0, -0.02, 0.15 * z)]
            n = _norm(_cross(tuple(spots[1][k] - spots[0][k] for k in range(3)), tuple(spots[2][k] - spots[0][k] for k in range(3))))
            n = n if n[2] * z > 0 else tuple(-c for c in n)
            m.add(spots, [n] * 3, [(0, 1, 2)], "#FFAE00" if i % 2 else "#FFC61F", solid=False)
        side = _norm((y2 - y1, x1 - x2, 0))
        m.add([(x1, y1, 0.05), (x2, y2, 0.05), (x2, y2, -0.05), (x1, y1, -0.05)], [side] * 4, [(0, 1, 2), (0, 2, 3)], "#D97F00", solid=False)
    return m


def grenade():
    """Round body with a band, a lever along the side and a big pull ring."""
    m = Mesh()
    body, band = "#4B5268", YELLOW
    m.lathe([(0.0, -0.36), (0.13, -0.34), (0.215, -0.25), (0.25, -0.12), (0.235, 0.02), (0.17, 0.11), (0.09, 0.15)], body, sides=18)
    m.lathe([(0.245, -0.17), (0.268, -0.155), (0.268, -0.075), (0.245, -0.06)], band, sides=18)
    m.disc(0.095, 0.12, (0, 0.13, 0), "#D5DCE3", sides=12, bevel=0.02)
    m.box((0.2, 0.05, 0.12), (-0.06, 0.25, 0), "#D5DCE3", bevel=0.015)
    m.box((0.05, 0.36, 0.1), (-0.17, -0.07, 0), "#AEB9C4", bevel=0.015, turn=rot(0, 0, -22))
    m.arc(0.075, 0.12, -0.02, 0.02, 0, 360, "#E8432E", steps=14, at=(0.2, 0.25, 0.03), turn=FRONT)
    return m


def clock():
    """Alarm clock with two bells, on two feet."""
    m = Mesh()
    case = "#2C86E8"
    m.prism(circle(0.29, 24), -0.07, 0.07, 0.025, case, at=(0, -0.05, 0), turn=FRONT)
    m.prism(circle(0.23, 24), 0.0, 0.03, 0.008, CREAM, at=(0, -0.05, 0.055), turn=FRONT)
    for k in range(4):
        a = k * math.pi / 2
        m.box((0.03, 0.05, 0.014), (0.185 * math.sin(a), -0.05 + 0.185 * math.cos(a) - 0.025, 0.088), DARK, bevel=0.0, solid=False)
    for turn, length, wide in ((0, 0.17, 0.04), (-115, 0.13, 0.045)):
        m.box((wide, length, 0.02), (0, -0.05, 0.095), DARK, bevel=0.006, turn=rot(0, 0, turn))
    m.disc(0.035, 0.03, (0, -0.05, 0.09), "#E8432E", sides=10, bevel=0.008, turn=FRONT)
    for s in (-1, 1):
        lean = rot(0, 0, -38 * s)
        m.lathe([(0.135, 0.0), (0.13, 0.05), (0.09, 0.1), (0.0, 0.12)], YELLOW, sides=14, at=(0.2 * s, 0.21, 0), turn=lean)
        m.box((0.06, 0.14, 0.07), (0.2 * s, -0.4, 0), YELLOW, bevel=0.015, turn=rot(0, 0, 24 * s))
    m.box((0.045, 0.15, 0.045), (0, 0.2, 0), DARK, bevel=0.01)
    return m


def shovel():
    """Digging spade, held at a slant."""
    m = Mesh()
    metal, wood, grip = "#C9D6E2", "#B8743A", "#E8432E"
    # The blade: a pointed plate, wide at the shoulders.
    blade = [(-0.17, 0.2), (0.17, 0.2), (0.185, 0.0), (0.1, -0.16), (0.0, -0.23), (-0.1, -0.16), (-0.185, 0.0)]
    m.prism(rounded([(x, -y) for x, y in blade], 0.03, 1), -0.035, 0.035, 0.018, metal, at=(0, -0.2, 0), turn=FRONT)
    m.box((0.05, 0.2, 0.05), (0, -0.2, 0.02), "#8FA0B0", bevel=0.015)
    m.box((0.075, 0.42, 0.075), (0, -0.03, 0), wood, bevel=0.02)
    for s in (-1, 1):
        m.box((0.05, 0.15, 0.06), (0.085 * s, 0.33, 0), grip, bevel=0.015, turn=rot(0, 0, 0))
    m.box((0.22, 0.055, 0.06), (0, 0.32, 0), grip, bevel=0.018)
    m.box((0.27, 0.065, 0.075), (0, 0.45, 0), grip, bevel=0.022)
    m.place(rot(0, 0, -32), (-0.035, -0.055, 0), 0.92)
    return m


def tank():
    """The player's own tank, small, with a plus: one more of these."""
    m = tanks.player(0)["Body"]
    # Its tracks do not run.
    m.motion = []
    m.place(rot(28, 58), (-0.05, -0.17, 0), 0.72)
    green = "#39B54A"
    for size in ((0.27, 0.095, 0.1), (0.095, 0.27, 0.1)):
        m.box(size, (0.24, 0.25 - size[1] / 2, 0.12), green, bevel=0.02)
    return m


# The color of protection, see PROTECTION in effects.py.
HELMET = ("#2FA850", "#1C7A38")


def helmet():
    """Steel helmet with a flared rim, a diamond badge and a chin strap."""
    m = Mesh()
    main, rim = HELMET
    m.lathe([(0.3, 0.0), (0.305, 0.08), (0.28, 0.19), (0.21, 0.29), (0.11, 0.345), (0.0, 0.36)], main, sides=20, at=(0, -0.08, 0))
    m.lathe([(0.29, -0.02), (0.4, -0.075), (0.41, -0.05), (0.3, 0.05)], rim, sides=20, at=(0, -0.08, 0))
    m.arc(0.2, 0.25, -0.03, 0.03, 0, 180, "#8A5A33", steps=10, at=(0, -0.1, 0.05), turn=FRONT)
    m.box((0.1, 0.055, 0.075), (0, -0.355, 0.05), YELLOW, bevel=0.012)
    m.box((0.13, 0.13, 0.03), (0, 0.0, 0.29), CREAM, bevel=0.01, turn=rot(-10, 0, 45))
    return m


def _outline(mesh, width):
    """The same shape, larger and inside out: only its far side is drawn, as a line around the figure.

    It stands a little behind the figure, seen from the camera, so small details do not get lines of their own.
    """
    sums = {}
    for p, n in zip(mesh.points, mesh.normals):
        key = tuple(round(c, 4) for c in p)
        total = sums.setdefault(key, [0.0, 0.0, 0.0])
        for i in range(3):
            total[i] += n[i]
    b = Burst()
    points, normals = [], []
    for p in mesh.points:
        n = _norm(sums[tuple(round(c, 4) for c in p)])
        points.append(tuple(p[i] + n[i] * width - BACK[i] * 0.07 for i in range(3)))
        normals.append(n)
    b.points, b.colors = points, [tuple(int(BONUS[i:i + 2], 16) / 255 for i in (1, 3, 5))] * len(points)
    b.normals, b.uvs = [(0.0, 1.0, 0.0)] * len(points), [(0.0, 0.0)] * len(points)
    b.triangles = [(a, c, d) for a, d, c in mesh.triangles]
    b.still()
    return b.finish("Outline")


def bonus(figure):
    body = figure()
    body.place(LEAN, CENTER)
    stand = Burst()
    stand.disc(0.44, 0.07, (0, 0, 0), BONUS, sides=28, bevel=0.02)
    stand.disc(0.33, 0.012, (0, 0.07, 0), BONUS_RING, sides=28, bevel=0.0)
    stand.disc(0.23, 0.012, (0, 0.082, 0), BONUS_CENTER, sides=28, bevel=0.0)
    stand.still()
    return {"Body": body, **_outline(body, 0.042), **stand.finish("Stand")}


ALL = {"bonus_" + make.__name__: (lambda make=make: bonus(make)) for make in (star, grenade, clock, shovel, tank, helmet)}
