"""Tank models. Front is -Z. The body fits into 0.92 m, barrels end at the tile edge (z = -0.5)."""
import math

from mesh_kit import Mesh, _linear, circle, rgb, rot, rounded

RUBBER = "#34343A"
CLEAT = "#5A5A64"
DARK = "#2C2C32"
CREAM = "#FFF3D6"
# Main and second paint of each player, by number. A new entry needs new names in ALL.
PLAYER_PAINT = {1: ("#F7A91C", "#D07F10"), 2: ("#3D45A0", "#303786")}
# Enemies are neutral grays, slightly cool, one tone per type: main and second paint, from the least to the most dangerous.
BASIC_PAINT = ("#F0F2F4", "#AEB5BB")
FAST_PAINT = ("#ABB1B8", "#7A8188")
RAPID_PAINT = ("#6A6F75", "#474B50")
ARMORED_PAINT = ("#3A3D42", "#282A2E")
# Marks and torn edges of the armored tank. Its tracks are lighter than its hull, so that they show when the plates are gone.
BARE_METAL = "#C3C9CE"
ARMORED_RUBBER, ARMORED_CLEAT = "#5B6067", "#A0A7AE"
# Distance driven after which every track looks the same again. It must stay clearly longer than two steps of the fastest
# tank, 0.0625 per frame, or the tracks seem to run backwards. GameView begins again at 0 after a whole tile, so a tile
# has to be a multiple of it.
TRACK_PERIOD = 0.2
# Cleat: length at its foot and at its top, height, and the lug that hangs over the outer side of the track.
CLEAT_FOOT, CLEAT_TOP, CLEAT_HEIGHT, LUG_DEPTH, LUG_THICK = 0.102, 0.076, 0.018, 0.036, 0.01


def on_track(s, n, run, r):
    """Point (y, z) and outward normal of a closed track around its middle. `s` is the way along it from the front end of
    the top backwards, `n` the height above it. tracks.gdshaderinc calculates the same."""
    lap = run + math.pi * r
    side = 1 if s % (2 * lap) < lap else -1
    s %= lap
    a = max(s - run, 0) / r
    up, back = side * math.cos(a), side * math.sin(a)
    return (up * (r + n), side * (min(s, run) - run / 2) + back * (r + n)), (up, back)


def cleats_around(m, x, z, width, run, r, side, color):
    """Cleats around the whole track, also under the tank, so that none appears or vanishes when they run."""
    lap = 2 * (run + math.pi * r)
    count = round(lap / TRACK_PERIOD)
    # The cleats have to fill the lap exactly, so they run up to a few percent faster or slower than the tank.
    speed = lap / (count * TRACK_PERIOD)
    foot, top, high, low = CLEAT_FOOT / 2, CLEAT_TOP / 2, CLEAT_HEIGHT, LUG_THICK - LUG_DEPTH
    # `edge` lies inside the beveled rim of the track, so that no gap shows there.
    inner, edge, outer = -0.44 * width, width / 2 - 0.02, width / 2 + LUG_THICK
    # Faces: corners (x, way along the track, height) and the normal of the face in the same order.
    faces = [([(inner, -foot, 0), (inner, -top, high), (inner, top, high), (inner, foot, 0)], (-1, 0, 0))]
    for end in (-1, 1):
        # Half of the top and of the lug: the fold in the middle lets the cleat bend around the ends of the track.
        faces += [([(inner, 0, high), (outer, 0, high), (outer, end * top, high), (inner, end * top, high)], (0, 0, 1)),
                  ([(outer, 0, high), (outer, 0, low), (outer, end * top, low), (outer, end * top, high)], (1, 0, 0)),
                  ([(outer, 0, low), (edge, 0, -LUG_DEPTH), (edge, end * top, -LUG_DEPTH), (outer, end * top, low)], (1, 0, -1)),
                  ([(inner, end * foot, 0), (edge, end * foot, 0), (outer, end * top, high), (inner, end * top, high)], (0, end * high, foot - top)),
                  ([(edge, end * foot, 0), (edge, end * top, -LUG_DEPTH), (outer, end * top, low), (outer, end * top, high)], (0.4, end, 0))]
    for i in range(count):
        points, normals, triangles, motion = [], [], [], []
        for corners, (nx, along, up) in faces:
            first = len(points)
            triangles += [(first, first + 1, first + 2), (first, first + 2, first + 3)]
            for cx, cs, n in corners:
                s = (run / 2 + i * lap / count + cs) % lap
                (y, cz), (oy, oz) = on_track(s, n, run, r)
                points.append((x + side * cx, r + y, z + cz))
                normals.append((side * nx, up * oy - along * oz, up * oz + along * oy))
                motion.append((s, n, run, r, speed, z))
        m.motion += [(0.0,) * 6] * (len(m.points) - len(m.motion))
        m.add(points, normals, triangles, color, solid=False)
        m.motion += motion


def tracks(m, wheel, x=0.35, width=0.2, length=0.88, height=0.24, wheels=4, z=0.0, sides=(-1, 1),
           rubber=RUBBER, cleat=CLEAT):
    r = height * 0.499
    half = length / 2
    side = [(-half, 0.0), (half, 0.0), (half, height), (-half, height)]
    for s in sides:
        # The outline lies in the ZY plane and is extruded along X.
        turn = ((0, 1, 0), (0, 0, 1), (1, 0, 0))
        m.prism(rounded(side, r, 4), -width / 2, width / 2, 0.022, rubber, at=(s * x, 0.0, z), turn=turn)
        cleats_around(m, s * x, z, width, length - 2 * r, r, s, cleat)
        for i in range(wheels):
            wz = (-half + r) + (length - 2 * r) * i / (wheels - 1)
            m.disc(height * 0.33, 0.016, (s * (x + width / 2 - 0.004), height / 2, wz + z), wheel, sides=10, bevel=0.008,
                   turn=rot(0, 0, -90 * s), caps=(False, True), solid=False)


def fenders(m, color, x=0.35, width=0.22, y=0.27, z0=-0.3, z1=0.4, thick=0.035):
    for s in (-1, 1):
        m.box((width, thick, z1 - z0), (s * x, y, (z0 + z1) / 2), color, bevel=0.014)


def gun(m, color, radius, start, end, y, x=0.0, brake=0.0, brake_length=0.08, tip=DARK):
    m.unshaded.add(len(m.parts))
    m.barrel(radius, start, end + 0.03, color, x=x, y=y)
    size = brake or radius * 1.28
    m.barrel(size, end + brake_length, end, tip, x=x, y=y, bevel=0.012)


def lamps(m, x, y, z, color=CREAM):
    for s in (-1, 1):
        m.barrel(0.032, z + 0.03, z - 0.012, color, sides=8, x=s * x, y=y)


def pips(m, count, y, z, color=CREAM):
    """Upgrade marks on the turret roof: one dash per star."""
    for i in range(count):
        m.box((0.05, 0.016, 0.085), ((i - (count - 1) / 2) * 0.08, y, z), color, bevel=0.008, solid=False)


def finish(m):
    m.motion += [(0.0,) * 6] * (len(m.points) - len(m.motion))
    m.bake_occlusion()
    return {"Body": m}


def finish_enemy(m, paint):
    """Marks what is painted for enemy_rank.gdshader, which colors only that: U is the brightness of the main paint."""
    painted = [rgb(color) for color in paint]
    red, green, blue = (_linear(c) for c in painted[0])
    level = 0.2126 * red + 0.7152 * green + 0.0722 * blue
    m.uvs = [(level, 0.0) if tuple(color) in painted else (0.0, 0.0) for color in m.colors]
    return finish(m)


def player(level, number=1):
    main, second = PLAYER_PAINT[number]
    m = Mesh()
    if level == 0:
        tracks(m, second, x=0.33, width=0.19, length=0.82)
        m.box((0.5, 0.2, 0.74), (0, 0.09, 0.01), main, bevel=0.035, radius=0.06, segments=2, top=(0.94, 0.9), shift=(0, 0.02))
        fenders(m, second, x=0.33, width=0.19, y=0.26, z0=-0.16, z1=0.24)
        m.box((0.35, 0.16, 0.36), (0, 0.29, 0.06), main, bevel=0.045, radius=0.1, segments=2, top=(0.88, 0.88))
        gun(m, second, 0.042, -0.08, -0.45, 0.37)
        m.disc(0.085, 0.035, (0.05, 0.445, 0.1), second, sides=12)
    elif level == 1:
        tracks(m, second)
        m.box((0.52, 0.2, 0.8), (0, 0.09, 0.02), main, bevel=0.035, radius=0.06, segments=2, top=(0.94, 0.9), shift=(0, 0.02))
        fenders(m, second, z0=-0.28, z1=0.36)
        m.box((0.42, 0.17, 0.4), (0, 0.29, 0.05), main, bevel=0.045, radius=0.11, segments=2, top=(0.88, 0.88))
        m.box((0.3, 0.12, 0.14), (0, 0.31, 0.3), second, bevel=0.025)
        gun(m, second, 0.048, -0.08, -0.5, 0.38, brake=0.075, brake_length=0.1)
        m.disc(0.085, 0.035, (0.08, 0.455, 0.0), second, sides=12)
        pips(m, 1, 0.455, 0.15)
    elif level == 2:
        tracks(m, second)
        m.box((0.52, 0.2, 0.84), (0, 0.09, 0.02), main, bevel=0.035, radius=0.06, segments=2, top=(0.94, 0.9), shift=(0, 0.02))
        fenders(m, second, z0=-0.36, z1=0.42, width=0.23)
        m.box((0.54, 0.18, 0.42), (0, 0.29, 0.06), main, bevel=0.045, radius=0.1, segments=2, top=(0.9, 0.88))
        m.box((0.42, 0.13, 0.14), (0, 0.31, 0.32), second, bevel=0.025)
        for s in (-1, 1):
            gun(m, second, 0.046, -0.1, -0.5, 0.385, x=s * 0.12, brake=0.066)
        m.disc(0.085, 0.035, (0.13, 0.465, 0.02), second, sides=12)
        pips(m, 2, 0.465, 0.17)
    else:
        tracks(m, second)
        m.box((0.54, 0.22, 0.86), (0, 0.09, 0.02), main, bevel=0.035, radius=0.06, segments=2, top=(0.96, 0.9), shift=(0, 0.02))
        fenders(m, main, z0=-0.4, z1=0.45, width=0.24, thick=0.05)
        for s in (-1, 1):
            m.box((0.035, 0.15, 0.7), (s * 0.455, 0.16, 0.05), second, bevel=0.012)
        # Ram plate: a wide straight front that no other tank has.
        m.box((0.92, 0.17, 0.05), (0, 0.06, -0.445), CREAM, bevel=0.016, turn=rot(-12))
        head = rounded([(-0.17, -0.24), (0.17, -0.24), (0.31, -0.06), (0.31, 0.2), (0.22, 0.3), (-0.22, 0.3), (-0.31, 0.2), (-0.31, -0.06)], 0.05, 1)
        m.prism(head, 0, 0.2, 0.04, main, top=(0.88, 0.88), at=(0, 0.31, 0.06))
        m.box((0.4, 0.14, 0.12), (0, 0.33, 0.38), second, bevel=0.025)
        m.box((0.26, 0.15, 0.1), (0, 0.335, -0.18), second, bevel=0.03)
        gun(m, second, 0.07, -0.18, -0.5, 0.41, brake=0.11, brake_length=0.13)
        m.disc(0.09, 0.04, (0.13, 0.505, 0.02), second, sides=12)
        pips(m, 3, 0.507, 0.2)
    if level < 3:
        lamps(m, 0.17, 0.2, -0.35 if level == 0 else -0.38)
    m.box((0.3, 0.05, 0.12), (0, 0.27 if level < 3 else 0.3, 0.33 if level else 0.3), DARK, bevel=0.012)
    return finish(m)


def enemy_basic():
    """Plain box: square hull, square turret, short gun, bare dark tracks."""
    main, second = BASIC_PAINT
    m = Mesh()
    tracks(m, second, x=0.345, width=0.2, length=0.84)
    m.box((0.48, 0.17, 0.76), (0, 0.1, 0.02), main, bevel=0.02, radius=0.025)
    m.box((0.4, 0.05, 0.2), (0, 0.255, 0.27), second, bevel=0.015)
    for x in (-0.1, 0.0, 0.1):
        m.box((0.05, 0.015, 0.14), (x, 0.3, 0.27), DARK, bevel=0, solid=False)
    m.box((0.34, 0.17, 0.32), (0, 0.27, 0.0), main, bevel=0.022, radius=0.03, top=(0.94, 0.94))
    m.box((0.14, 0.03, 0.14), (0.05, 0.435, 0.03), second, bevel=0.01)
    m.box((0.13, 0.1, 0.06), (0, 0.3, -0.18), second, bevel=0.015)
    gun(m, second, 0.036, -0.16, -0.4, 0.35)
    lamps(m, 0.17, 0.21, -0.36, DARK)
    return finish_enemy(m, BASIC_PAINT)


def enemy_fast():
    """Arrow: a long pointed nose with nothing beside it, short tracks at the rear, a wing as wide as the tracks."""
    main, second = FAST_PAINT
    m = Mesh()
    tracks(m, main, x=0.33, width=0.14, length=0.5, height=0.21, wheels=3, z=0.17)
    nose = rounded([(-0.04, -0.485), (0.04, -0.485), (0.27, 0.06), (0.27, 0.42), (-0.27, 0.42), (-0.27, 0.06)], 0.03, 1)
    m.prism(nose, 0, 0.17, 0.03, main, top=(0.8, 0.88), shift=(0, 0.03), at=(0, 0.08, 0))
    m.prism(rounded([(-0.02, -0.35), (0.02, -0.35), (0.075, -0.06), (-0.075, -0.06)], 0.012, 1), 0, 0.02, 0.006, DARK, at=(0, 0.243, 0.02), solid=False)
    m.prism(circle(0.14, 16), 0, 0.12, 0.035, main, top=(0.8, 0.8), at=(0, 0.24, 0.12))
    m.disc(0.07, 0.03, (0.0, 0.355, 0.12), second, sides=12)
    gun(m, second, 0.026, 0.0, -0.36, 0.3, brake=0.038, brake_length=0.05)
    # Tail wing and exhausts.
    for s in (-1, 1):
        m.box((0.03, 0.105, 0.1), (s * 0.17, 0.23, 0.36), second, bevel=0.01)
        m.box((0.03, 0.11, 0.2), (s * 0.385, 0.295, 0.36), second, bevel=0.01)
        m.barrel(0.045, 0.47, 0.3, DARK, sides=8, x=s * 0.1, y=0.21)
    m.box((0.76, 0.03, 0.16), (0, 0.33, 0.36), main, bevel=0.012)
    return finish_enemy(m, FAST_PAINT)


def enemy_rapid():
    """Fork: two long thick guns far apart, open ground between and beside them, everything else is a short wide rear."""
    main, second = RAPID_PAINT
    m = Mesh()
    tracks(m, second, x=0.355, width=0.18, length=0.64, z=0.13)
    m.box((0.54, 0.17, 0.6), (0, 0.09, 0.13), main, bevel=0.03, radius=0.06, segments=2, top=(0.92, 0.92))
    m.box((0.62, 0.15, 0.3), (0, 0.27, 0.14), main, bevel=0.03, radius=0.05, segments=2, top=(0.94, 0.88))
    for s in (-1, 1):
        # Ammunition drums.
        m.prism(circle(0.135, 14), 0, 0.14, 0.025, second, at=(s * 0.31, 0.36, 0.15), turn=rot(0, 0, -90 * s))
        gun(m, main, 0.05, 0.02, -0.5, 0.35, x=s * 0.21, brake=0.068, brake_length=0.12)
        m.box((0.15, 0.15, 0.12), (s * 0.21, 0.275, -0.05), second, bevel=0.025)
    m.box((0.16, 0.05, 0.16), (0, 0.42, 0.13), second, bevel=0.02)
    m.box((0.36, 0.12, 0.13), (0, 0.24, 0.36), second, bevel=0.025)
    return finish_enemy(m, RAPID_PAINT)


def enemy_armored(hits):
    """Fortress: a dark block as wide as the tile, plates over the tracks, eight-sided turret, thick short gun.

    The paint stays the same, parts go. Hit 1 tears the plates off the right side, hit 2 those of the left side and of the
    turret, hit 3 half of the right track, the roof of the turret and a corner of the hull.
    """
    main, second = ARMORED_PAINT
    m = Mesh()
    paint = {"height": 0.25, "x": 0.36, "width": 0.2, "rubber": ARMORED_RUBBER, "cleat": ARMORED_CLEAT}
    if hits < 3:
        tracks(m, second, length=0.9, **paint)
        m.box((0.54, 0.22, 0.88), (0, 0.09, 0.01), main, bevel=0.035, radius=0.05, top=(0.94, 0.9), shift=(0, 0.02))
    else:
        tracks(m, second, length=0.9, sides=(-1,), **paint)
        tracks(m, second, length=0.46, wheels=3, z=0.22, sides=(1,), **paint)
        # What is left of the front half: bare wheels on their axles.
        for z in (-0.13, -0.34):
            m.disc(0.085, 0.05, (0.31, 0.1, z), ARMORED_CLEAT, sides=10, turn=rot(0, 0, -90))
            m.disc(0.04, 0.012, (0.36, 0.1, z), DARK, sides=8, bevel=0, turn=rot(0, 0, -90), solid=False)
        hull = [(-0.27, -0.44), (0.12, -0.44), (0.27, -0.24), (0.27, 0.44), (-0.27, 0.44)]
        m.prism(rounded(hull, 0.03, 1), 0, 0.22, 0.03, main, top=(0.94, 0.9), shift=(0, 0.02), at=(0, 0.09, 0.01))
        m.box((0.24, 0.012, 0.05), (0.165, 0.306, -0.27), BARE_METAL, bevel=0, turn=rot(0, -53), solid=False)
    for s, has_plates in ((-1, hits < 2), (1, hits < 1)):
        if has_plates:
            m.box((0.25, 0.06, 0.92), (s * 0.35, 0.275, 0.0), main, bevel=0.02)
            for z in (-0.31, 0.0, 0.31):
                m.box((0.05, 0.21, 0.29), (s * 0.455, 0.08, z), main, bevel=0.014)
                m.box((0.13, 0.014, 0.06), (s * 0.355, 0.335, z), BARE_METAL, bevel=0, solid=False)
        elif hits < 3:
            # Brackets that held the plates.
            for z in (-0.26, 0.26):
                m.box((0.09, 0.03, 0.07), (s * 0.255, 0.3, z), BARE_METAL, bevel=0.008)
    head = [(-0.14, -0.25), (0.14, -0.25), (0.27, -0.12), (0.27, 0.14), (0.14, 0.27), (-0.14, 0.27), (-0.27, 0.14), (-0.27, -0.12)]
    m.prism(rounded(head, 0.035, 1), 0, 0.18 if hits < 3 else 0.1, 0.035, main, top=(0.82, 0.82), at=(0, 0.31, 0.06))
    if hits < 2:
        # Turret plates stand apart from the turret.
        for s in (-1, 1):
            m.box((0.04, 0.17, 0.32), (s * 0.3, 0.33, 0.07), second, bevel=0.014)
            m.box((0.05, 0.014, 0.2), (s * 0.13, 0.489, 0.1), BARE_METAL, bevel=0, solid=False)
        m.box((0.34, 0.16, 0.04), (0, 0.33, 0.37), second, bevel=0.014)
    m.box((0.24, 0.16, 0.1), (0, 0.325, -0.2), second, bevel=0.03)
    gun(m, second, 0.065, -0.2, -0.47, 0.405, brake=0.09, brake_length=0.1)
    if hits < 3:
        m.disc(0.09, 0.035, (0.0, 0.485, 0.03), second, sides=12)
    else:
        # The open turret: a hole with a torn rim.
        m.disc(0.165, 0.008, (0, 0.408, 0.07), "#0E0F11", sides=8, bevel=0, solid=False)
        for i, tall in enumerate((0.09, 0.05, 0.12, 0.06, 0.1, 0.05, 0.08)):
            a = math.radians(-60 + 50 * i)
            m.box((0.13, tall, 0.025), (0.18 * math.cos(a), 0.395, 0.07 + 0.18 * math.sin(a)), BARE_METAL, bevel=0,
                  top=(0.35, 1.0), turn=rot(0, 90 - math.degrees(a)), solid=False)
    return finish_enemy(m, ARMORED_PAINT)


ALL = {
    **{"tank_player_%d" % level: (lambda level=level: player(level)) for level in range(4)},
    **{"tank_player2_%d" % level: (lambda level=level: player(level, 2)) for level in range(4)},
    "tank_enemy_basic": enemy_basic,
    "tank_enemy_fast": enemy_fast,
    "tank_enemy_rapid": enemy_rapid,
    **{"tank_enemy_armored_%d" % hits: (lambda hits=hits: enemy_armored(hits)) for hits in range(4)},
}
