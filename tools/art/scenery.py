"""Terrain, base, bullet and environment meshes. Terrain shaders are in game/assets/materials/."""
import math
import random

from mesh_kit import Mesh, _cross, _norm, circle, mix, rect, rot, rounded

COURSES = 3
COURSE_HEIGHT = 0.18
CREAM = "#FFF3D6"


def brick():
    """One cell, 0.25 m: half of a brick in each of three courses.

    brick.gdshader closes the joint on the left or right side of every course, so two neighboring
    cells make one 0.5 m brick. UV.x is the course number.
    """
    m = Mesh()
    size = 0.25 - 0.014
    for course in range(COURSES):
        first = len(m.points)
        m.prism(rect(size, size, 0.02), course * COURSE_HEIGHT + 0.004, (course + 1) * COURSE_HEIGHT - 0.004, 0.02,
                "#FFFFFF", caps=(False, True), uv=(float(course), 0.0))
        for i in range(first, len(m.points)):
            shade = 0.72 + 0.28 * min(1.0, m.points[i][1] / 0.4)
            m.colors[i] = (shade,) * 3
    return {"Brick": m}


def steel():
    """Half a tile: armored crate with a raised frame, a sunken panel and four bolts."""
    m = Mesh()
    body, light, dark = "#8C9CAB", "#C3CFD9", "#6F7F8E"
    m.box((0.486, 0.46, 0.486), (0, 0, 0), body, bevel=0.03, caps=(False, True))
    # Frame on the roof.
    outer, inner, top = 0.215, 0.135, 0.5
    m.prism(rect(outer * 2, outer * 2, 0.03), 0.45, top, 0.02, light, caps=(False, False))
    points, normals, triangles = [], [], []
    ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for k, (x, z) in enumerate(ring):
        x2, z2 = ring[(k + 1) % 4]
        base = len(points)
        for px, pz, r, y in ((x, z, outer - 0.02, top), (x2, z2, outer - 0.02, top), (x2, z2, inner, top), (x, z, inner, top)):
            points.append((px * r, y, pz * r))
            normals.append((0, 1, 0))
        triangles += [(base, base + 1, base + 2), (base, base + 2, base + 3)]
        base = len(points)
        side = (-(x + x2) / 2, 0.6, -(z + z2) / 2)
        for px, pz, r, y in ((x, z, inner, top), (x2, z2, inner, top), (x2, z2, inner - 0.025, top - 0.03), (x, z, inner - 0.025, top - 0.03)):
            points.append((px * r, y, pz * r))
            normals.append(side)
        triangles += [(base, base + 1, base + 2), (base, base + 2, base + 3)]
    base = len(points)
    points += [(x * (inner - 0.025), top - 0.03, z * (inner - 0.025)) for x, z in ring]
    normals += [(0, 1, 0)] * 4
    m.add(points, normals, triangles, light, solid=False)
    m.add(points[base:], normals[base:], [(0, 1, 2), (0, 2, 3)], dark, solid=False)
    for x, z in ring:
        m.prism(circle(0.02, 6), 0, 0.014, 0.007, "#EEF3F7", at=(x * 0.165, top, z * 0.165), caps=(False, True), solid=False)
    for i, p in enumerate(m.points):
        shade = 0.7 + 0.3 * min(1.0, p[1] / 0.3)
        m.colors[i] = tuple(c * shade for c in m.colors[i])
    return {"Steel": m}


def _pool(height, rim):
    """Flat half tile with a sloping rim. Next to the same terrain the rim is below the neighbor's surface,
    so it is visible only along the outer edge. UV.x is 0 on the surface and 1 on the rim."""
    m = Mesh()
    h = 0.25
    m.add([(-h, height, -h), (h, height, -h), (h, height, h), (-h, height, h)], [(0, 1, 0)] * 4, [(0, 1, 2), (0, 2, 3)], "#FFFFFF")
    low = height - 0.002
    for turn in range(4):
        r = rot(0, 90 * turn)
        n = _norm((0.25, 1, 0))
        m.add([(h - 0.004, low, -h), (h - 0.004, low, h), (h + rim, 0.0, h), (h + rim, 0.0, -h)], [n] * 4,
              [(0, 1, 2), (0, 2, 3)], "#FFFFFF", turn=r, uv=(1.0, 0.0), solid=False)
        fan = [(h - 0.004, low, h - 0.004)] + [(h + rim * math.cos(a), 0.0, h + rim * math.sin(a)) for a in (0, math.pi / 6, math.pi / 3, math.pi / 2)]
        m.add(fan, [n] * 5, [(0, 1, 2), (0, 2, 3), (0, 3, 4)], "#FFFFFF", turn=r, uv=(1.0, 0.0), solid=False)
    return m


def water():
    return {"Water": _pool(0.02, 0.045)}


def ice():
    return {"Ice": _pool(0.026, 0.03)}


def _ball(m, radius, center, squash, color_low, color_high, uv, seed):
    """Faceted ball: an icosahedron split once, slightly uneven."""
    g = (1 + math.sqrt(5)) / 2
    corners = [_norm(v) for v in ((-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1))]
    faces = ((0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
             (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1))
    noise = random.Random(seed)
    bumps = {}

    def place(v):
        v = tuple(round(c, 6) for c in v)
        if v not in bumps:
            bumps[v] = radius * noise.uniform(0.92, 1.06)
        k = bumps[v]
        return (center[0] + v[0] * k, center[1] + v[1] * k * squash, center[2] + v[2] * k)

    for a, b, c in faces:
        a, b, c = corners[a], corners[b], corners[c]
        ab, bc, ca = (_norm(tuple((p[i] + q[i]) / 2 for i in range(3))) for p, q in ((a, b), (b, c), (c, a)))
        for triangle in ((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)):
            points = [place(v) for v in triangle]
            middle = sum(v[1] for v in triangle) / 3
            # The underside is never seen from the camera.
            if middle < -0.75:
                continue
            face = _norm(_cross(tuple(points[1][i] - points[0][i] for i in range(3)), tuple(points[2][i] - points[0][i] for i in range(3))))
            m.add(points, [face] * 3, [(0, 1, 2)], mix(color_low, color_high, (middle + 1) / 2), uv=uv, solid=False)


def forest():
    """One tree. forest.gdshader varies size, turn, place and tint. UV.x: 0 trunk, 1 crown."""
    m = Mesh()
    m.prism(circle(0.042, 7), 0, 0.3, 0.0, "#7A5233", top=(0.75, 0.75), caps=(False, False))
    _ball(m, 0.235, (0, 0.39, 0), 0.9, "#7C7C7C", "#F0F0F0", (1.0, 0.0), 5)
    _ball(m, 0.165, (0.015, 0.62, 0.01), 0.95, "#A0A0A0", "#FFFFFF", (1.0, 0.0), 9)
    return {"Tree": m}


def bullet():
    """Bright shell with a dark case and a tracer: one of the contrasts works on any ground.

    The nose is at the origin, where the simulation counts the hit.
    """
    shell, glow = Mesh(), Mesh()
    glow.barrel(0.086, 0.17, 0.07, "#FFC928", sides=12, bevel=0.0)
    glow.barrel(0.086, 0.07, -0.01, "#FFE98A", sides=12, bevel=0.0, top=0.25)
    shell.barrel(0.1, 0.25, 0.165, "#33231F", sides=12, bevel=0.012)
    glow.barrel(0.012, 0.43, 0.24, "#FF6A10", sides=10, bevel=0.0, top=6.2)
    for i, p in enumerate(glow.points):
        if p[2] > 0.42:
            glow.colors[i] = (1.0, 0.85, 0.35)
    return {"Shell": shell, "Glow": glow}


# ---------- base ----------
STONE = "#EFE3CC"
NAVY, NAVY_DARK, GOLD = "#2F5FC4", "#234A9C", "#F6C343"


def _cloth(m, width, height, at, color, back, columns=14, rows=4, wave=0.03, turn=None):
    """Swallow-tailed flag, two-sided, with a diamond emblem: our own sign."""
    def point(u, v, lift=0.0):
        notch = 0.22 * width * max(0.0, (u - 0.55) / 0.45) * (1 - abs(2 * v - 1))
        x = u * width - notch
        return (x, v * height, wave * u ** 0.5 * math.sin(u * 7.5) + lift)

    def normal(u, v, side):
        slope = (point(u + 0.01, v)[2] - point(max(u - 0.01, 0.0), v)[2]) / (0.02 * width)
        return (-slope * side, 0, side)

    for side, tint in ((1, color), (-1, back)):
        points, normals, triangles = [], [], []
        for i in range(columns + 1):
            for j in range(rows + 1):
                u, v = i / columns, j / rows
                points.append(point(u, v, side * 0.004))
                normals.append(normal(u, v, side))
        for i in range(columns):
            for j in range(rows):
                a = i * (rows + 1) + j
                triangles += [(a, a + 1, a + rows + 2), (a, a + rows + 2, a + rows + 1)]
        m.add(points, normals, triangles, tint, at=at, turn=turn, solid=False)
        # Each diamond is cut along the columns of the cloth, so it bends together with it.
        for size, tone, lift in ((0.36, GOLD, 0.008), (0.24, CREAM, 0.012), (0.1, NAVY, 0.016)):
            middle, reach = 0.4, size * height / width
            cuts = {middle - reach, middle, middle + reach}
            cuts |= {i / columns for i in range(columns + 1) if abs(i / columns - middle) < reach}
            spots = [(u, 0.5 + k * size * (1 - abs(u - middle) / reach)) for u in sorted(cuts) for k in (-1, 0, 1)]
            triangles = []
            for a in range(0, len(spots) - 3, 3):
                triangles += [(a, a + 1, a + 4), (a, a + 4, a + 3), (a + 1, a + 2, a + 5), (a + 1, a + 5, a + 4)]
            m.add([point(u, v, side * lift) for u, v in spots], [normal(u, v, side) for u, v in spots],
                  triangles, tone, at=at, turn=turn, solid=False)


def _octagon(radius, bevel_radius=0.02):
    points = [(radius * math.cos((k + 0.5) * math.pi / 4), radius * math.sin((k + 0.5) * math.pi / 4)) for k in range(8)]
    return rounded(points, bevel_radius, 1)


def base_intact():
    m = Mesh()
    m.prism(_octagon(0.48), 0, 0.1, 0.02, mix(STONE, "#A08A6A", 0.35))
    m.prism(_octagon(0.4), 0.1, 0.2, 0.02, STONE)
    m.prism(_octagon(0.31, 0.01), 0.2, 0.212, 0.005, NAVY, solid=False)
    m.prism(_octagon(0.24, 0.01), 0.212, 0.224, 0.005, STONE, solid=False)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        x, z = 0.4 * math.cos(a), 0.4 * math.sin(a)
        m.disc(0.05, 0.13, (x, 0.09, z), STONE, sides=10, bevel=0.015)
        m.disc(0.04, 0.05, (x, 0.22, z), GOLD, sides=10, bevel=0.02)
    pole = (-0.17, 0.0)
    m.disc(0.06, 0.05, (pole[0], 0.21, pole[1]), GOLD, sides=10, bevel=0.015)
    # The pole leans back, which turns the flag toward the camera above.
    lean = rot(-28)
    foot = (pole[0], 0.23, pole[1])
    m.unshaded.add(len(m.parts))
    m.disc(0.024, 0.84, foot, "#FFFFFF", sides=8, bevel=0.0, turn=lean)
    m.prism(circle(0.05, 10), 0.82, 0.92, 0.034, GOLD, at=foot, turn=lean)
    m.bake_occlusion()
    up = 0.4
    _cloth(m, 0.62, 0.42, (foot[0] + 0.02, foot[1] + up * lean[1][1], foot[2] + up * lean[2][1]), NAVY, NAVY_DARK, turn=lean)
    return {"Body": m}


def base_destroyed():
    m, glow = Mesh(), Mesh()
    r = random.Random(11)
    char, ash = "#2E2625", "#6E625A"
    m.prism(_octagon(0.48), 0, 0.07, 0.02, mix(STONE, char, 0.78))
    # Broken halves of the pedestal lean away from the crater.
    half = rounded([(0.03, -0.3), (0.2, -0.36), (0.36, -0.15), (0.36, 0.16), (0.17, 0.34), (0.07, 0.12), (0.12, -0.05)][:5], 0.02, 1)
    m.prism(half, 0, 0.1, 0.015, mix(STONE, char, 0.38), at=(0.05, 0.05, 0.0), turn=rot(4, 6, 14))
    m.prism(half, 0, 0.1, 0.015, mix(STONE, char, 0.5), at=(-0.05, 0.05, 0.03), turn=rot(-6, 172, -12))
    m.disc(0.24, 0.012, (0.0, 0.068, 0.02), "#1B1514", sides=9, bevel=0, solid=False)
    for _ in range(16):
        a, d, s = r.uniform(0, math.tau), r.uniform(0.12, 0.43), r.uniform(0.045, 0.11)
        m.box((s, s * 0.7, s * 0.85), (d * math.cos(a), 0.06, d * math.sin(a)), r.choice([mix(STONE, char, 0.25), mix(STONE, char, 0.5), ash, char, NAVY_DARK]),
              bevel=s * 0.14, turn=rot(r.uniform(-30, 30), r.uniform(0, 90), r.uniform(-30, 30)))
    # Snapped pole and the scorched flag lying over the rubble.
    m.disc(0.024, 0.2, (-0.17, 0.07, 0.0), "#D8D2CC", sides=8, bevel=0.0, turn=rot(8, 0, 10))
    m.barrel(0.022, 0.3, -0.28, "#D8D2CC", sides=8, x=0.0, y=0.0, bevel=0.0)
    first = m.parts[-1][0]
    turn = rot(8, 62)
    for i in range(first, len(m.points)):
        x, y, z = m.points[i]
        m.points[i] = tuple(sum(turn[k][j] * (x, y, z)[j] for j in range(3)) + (0.04, 0.23, 0.13)[k] for k in range(3))
        m.normals[i] = tuple(sum(turn[k][j] * m.normals[i][j] for j in range(3)) for k in range(3))
    m.bake_occlusion(strength=0.65)
    _cloth(m, 0.46, 0.3, (-0.2, 0.2, 0.36), mix(NAVY, char, 0.45), mix(NAVY_DARK, char, 0.5), wave=0.015, turn=rot(-78, 14))
    for x, z, w, a in ((0.02, -0.1, 0.16, 20), (-0.03, 0.08, 0.13, 75), (0.08, 0.12, 0.1, -40), (-0.02, -0.2, 0.1, -15), (0.0, 0.2, 0.09, 10)):
        glow.box((w, 0.02, 0.04), (x, 0.078, z), "#FF8A24", bevel=0, turn=rot(0, a))
    return {"Body": m, "Glow": glow}


# ---------- environment ----------
def ground():
    """13 x 13 m field, surface at y = 0, origin in the top left corner. Grooves mark the tiles."""
    m = Mesh()
    r = random.Random(3)
    gap, depth = 0.012, 0.012
    for row in range(13):
        for column in range(13):
            tone = mix("#D3A978" if (row + column) % 2 else "#DDB88C", r.choice(["#C89A66", "#E8C69C"]), r.uniform(0, 0.16))
            x, z = column, row
            top = [(x + gap, 0, z + gap), (x + 1 - gap, 0, z + gap), (x + 1 - gap, 0, z + 1 - gap), (x + gap, 0, z + 1 - gap)]
            low = [(x, -depth, z), (x + 1, -depth, z), (x + 1, -depth, z + 1), (x, -depth, z + 1)]
            m.add(top, [(0, 1, 0)] * 4, [(0, 1, 2), (0, 2, 3)], tone, solid=False)
            groove = mix(tone, "#8A6A40", 0.35)
            for k in range(4):
                n = (k + 1) % 4
                side = ((0, 1, -0.7), (0.7, 1, 0), (0, 1, 0.7), (-0.7, 1, 0))[k]
                m.add([top[k], top[n], low[n], low[k]], [side] * 4, [(0, 1, 2), (0, 2, 3)], groove, solid=False)
    # Sand strip between the tiles and the frame.
    for turn in range(4):
        q = rot(0, 90 * turn)
        m.add([(-6.62, -0.012, 6.5), (6.62, -0.012, 6.5), (6.62, -0.012, 6.62), (-6.62, -0.012, 6.62)], [(0, 1, 0)] * 4,
              [(0, 1, 2), (0, 2, 3)], "#C2935F", at=(6.5, 0, 6.5), turn=q, solid=False)
    return {"Ground": m}


def stand():
    """Wooden tray, 14.6 x 14.6 m: four boards with mitered corners. UV follows the grain."""
    wood, brass = Mesh(), Mesh()
    inner, outer, top, bottom = 6.62, 7.3, 0.07, -0.62
    b = 0.05
    # Cross-section of a board from the inner edge to the bottom of the outer side: distance, height, normal.
    section = [(inner, -0.1, (-1, 0)), (inner, top - b, (-1, 0)), (inner + b, top, (0, 1)), (outer - 2 * b, top, (0, 1)),
               (outer, top - 2 * b, (1, 0)), (outer, bottom + b, (1, 0)), (outer - b, bottom, (0.7, -0.7))]
    for turn in range(4):
        points, normals, uvs, triangles = [], [], [], []
        run = 0.0
        for i, (d, y, n) in enumerate(section):
            if i:
                run += math.hypot(d - section[i - 1][0], y - section[i - 1][1])
            for s in (-1, 1):
                points.append((s * d, y, d))
                normals.append((0, n[1], n[0]))
                uvs.append((s * d / 4 + turn * 0.37, run / 2 + turn * 0.29))
        for i in range(len(section) - 1):
            triangles += [(2 * i, 2 * i + 1, 2 * i + 3), (2 * i, 2 * i + 3, 2 * i + 2)]
        tone = ("#FFFFFF", "#F0F0F0", "#FAFAFA", "#EAEAEA")[turn]
        wood.add(points, normals, triangles, tone, at=(6.5, 0, 6.5), turn=rot(0, 90 * turn), uv=uvs, solid=False)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = 6.5 + sx * 6.94, 6.5 + sz * 6.94
            brass.disc(0.13, 0.022, (x, top - 0.004, z), "#D9A441", sides=20, bevel=0.012)
            brass.box((0.15, 0.004, 0.026), (x, top + 0.017, z), "#7A5520", bevel=0, turn=rot(0, 35 * sx * sz))
    return {"Wood": wood, "Brass": brass}


ALL = {
    "brick": brick, "steel": steel, "water": water, "ice": ice, "forest": forest, "bullet": bullet,
    "base_intact": base_intact, "base_destroyed": base_destroyed, "ground": ground, "stand": stand,
}
