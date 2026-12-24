"""Tank models. Front is -Z. The body fits into 0.92 m, barrels end at the tile edge (z = -0.5)."""
import math

from mesh_kit import Mesh, circle, mix, rot, rounded

RUBBER = "#34343A"
CLEAT = "#4A4A52"
DARK = "#2C2C32"
CREAM = "#FFF3D6"


def tracks(m, wheel, x=0.35, width=0.2, length=0.88, height=0.24, wheels=4, cleats=True, z=0.0):
    r = height * 0.499
    half = length / 2
    side = [(-half, 0.0), (half, 0.0), (half, height), (-half, height)]
    for s in (-1, 1):
        # The outline lies in the ZY plane and is extruded along X.
        turn = ((0, 1, 0), (0, 0, 1), (1, 0, 0))
        m.prism(rounded(side, r, 4), -width / 2, width / 2, 0.022, RUBBER, at=(s * x, 0.0, z), turn=turn)
        if cleats:
            run = length - 2 * r
            step = 0.082
            arc = math.pi * r
            count = int((run + 2 * arc) / step)
            for i in range(count):
                # Path: up over the front arc, back along the top, down the rear arc.
                d = (i + 0.5) * (run + 2 * arc) / count
                if d < arc:
                    a = d / r
                    y, cz, tilt = height / 2 - math.cos(a) * height / 2, -run / 2 - math.sin(a) * r, 180 - math.degrees(a)
                elif d < arc + run:
                    y, cz, tilt = height, -run / 2 + d - arc, 0
                else:
                    a = (d - arc - run) / r
                    y, cz, tilt = height / 2 + math.cos(a) * height / 2, run / 2 + math.sin(a) * r, math.degrees(a)
                if y < height * 0.12:
                    continue
                m.box((width * 0.88, 0.018, 0.042), (s * x, y, cz + z), CLEAT, bevel=0, turn=rot(-tilt if d < arc else tilt),
                      caps=(False, True), solid=False)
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


def player(level):
    main, second = "#F7A91C", "#D07F10"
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
    m.bake_occlusion()
    return {"Body": m}


def enemy_basic():
    """Plain box: square hull, square turret, short gun, bare tracks."""
    main, second = "#DDE4E8", "#93A1AC"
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
    lamps(m, 0.17, 0.21, -0.36, "#F2A43A")
    m.bake_occlusion()
    return {"Body": m}


def enemy_fast():
    """Arrow: pointed nose, narrow tracks set back, small round turret at the rear, two exhausts."""
    main, second = "#2FB59B", "#1C7F70"
    m = Mesh()
    tracks(m, main, x=0.315, width=0.14, length=0.66, height=0.21, z=0.1)
    nose = rounded([(-0.055, -0.47), (0.055, -0.47), (0.24, 0.0), (0.24, 0.42), (-0.24, 0.42), (-0.24, 0.0)], 0.04, 1)
    m.prism(nose, 0, 0.17, 0.03, main, top=(0.8, 0.86), shift=(0, 0.035), at=(0, 0.08, 0))
    m.prism(rounded([(-0.02, -0.33), (0.02, -0.33), (0.075, -0.05), (-0.075, -0.05)], 0.012, 1), 0, 0.02, 0.006, CREAM, at=(0, 0.243, 0.02), solid=False)
    m.prism(circle(0.155, 16), 0, 0.13, 0.035, main, top=(0.8, 0.8), at=(0, 0.24, 0.12))
    m.disc(0.07, 0.03, (0.0, 0.365, 0.13), second, sides=12)
    gun(m, second, 0.026, 0.0, -0.36, 0.3, brake=0.038, brake_length=0.05)
    # Tail wing and exhausts.
    for s in (-1, 1):
        m.box((0.03, 0.13, 0.1), (s * 0.17, 0.23, 0.36), second, bevel=0.01)
        m.barrel(0.045, 0.47, 0.3, DARK, sides=8, x=s * 0.1, y=0.21)
    m.box((0.62, 0.03, 0.13), (0, 0.355, 0.37), main, bevel=0.012)
    m.bake_occlusion()
    return {"Body": m}


def enemy_rapid():
    """Gun carrier: wide flat turret with two long guns far apart and ammunition drums on the sides."""
    main, second = "#A56BD6", "#6B3FA0"
    m = Mesh()
    tracks(m, second, x=0.335, width=0.2, length=0.84)
    m.box((0.48, 0.17, 0.78), (0, 0.09, 0.02), main, bevel=0.03, radius=0.08, segments=2, top=(0.92, 0.9))
    fenders(m, second, x=0.335, z0=0.12, z1=0.4)
    m.box((0.5, 0.14, 0.26), (0, 0.27, 0.08), main, bevel=0.03, radius=0.05, segments=2, top=(0.9, 0.85))
    for s in (-1, 1):
        m.prism(circle(0.125, 14), 0, 0.13, 0.025, second, at=(s * 0.27, 0.36, 0.1), turn=rot(0, 0, -90 * s))
        m.disc(0.06, 0.02, (s * 0.395, 0.36, 0.1), CREAM, sides=10, bevel=0.006, turn=rot(0, 0, -90 * s), solid=False)
        gun(m, second, 0.034, 0.0, -0.5, 0.35, x=s * 0.17, brake=0.05, brake_length=0.13)
        for z in (-0.13, -0.22):
            m.barrel(0.042, z + 0.018, z - 0.018, main, x=s * 0.17, y=0.35, bevel=0.006)
    m.box((0.14, 0.05, 0.16), (0, 0.4, 0.08), second, bevel=0.02)
    m.box((0.32, 0.12, 0.14), (0, 0.24, 0.32), second, bevel=0.025)
    m.bake_occlusion()
    return {"Body": m}


# Armored tank by the number of hits taken: main paint, second paint.
ARMORED_PAINT = [("#A81F3C", "#6E1228"), ("#A81F3C", "#6E1228"), ("#6F2A35", "#4A1C25"), ("#45383A", "#2F2729")]


def enemy_armored(hits):
    """Fortress: the widest tank, plates over the tracks, eight-sided turret, thick short gun.

    Hit 1 tears off the track plates, hit 2 the turret plates, hit 3 leaves a burnt hull with embers.
    """
    main, second = ARMORED_PAINT[hits]
    trim = CREAM if hits < 2 else mix(CREAM, DARK, 0.3 if hits == 2 else 0.65)
    metal = "#8C939B"
    m, glow = Mesh(), Mesh()
    tracks(m, second, x=0.36, width=0.2, length=0.9, height=0.25)
    m.box((0.54, 0.22, 0.88), (0, 0.09, 0.01), main, bevel=0.035, radius=0.05, top=(0.94, 0.9), shift=(0, 0.02))
    if hits == 0:
        for s in (-1, 1):
            m.box((0.25, 0.05, 0.88), (s * 0.355, 0.275, 0.0), main, bevel=0.018)
            for z in (-0.295, 0.0, 0.295):
                m.box((0.04, 0.2, 0.275), (s * 0.46, 0.09, z), main, bevel=0.014)
                m.box((0.13, 0.014, 0.05), (s * 0.355, 0.325, z), trim, bevel=0, solid=False)
    else:
        # Brackets that held the plates.
        for s in (-1, 1):
            for z in (-0.2, 0.2):
                m.box((0.2, 0.03, 0.05), (s * 0.33, 0.262, z), metal, bevel=0.008)
    head = [(-0.14, -0.25), (0.14, -0.25), (0.27, -0.12), (0.27, 0.14), (0.14, 0.27), (-0.14, 0.27), (-0.27, 0.14), (-0.27, -0.12)]
    m.prism(rounded(head, 0.035, 1), 0, 0.18, 0.035, main, top=(0.82, 0.82), at=(0, 0.31, 0.06), turn=rot(0, 0 if hits < 3 else -7))
    if hits < 2:
        # Turret plates stand apart from the turret.
        for s in (-1, 1):
            m.box((0.04, 0.17, 0.32), (s * 0.3, 0.33, 0.07), second, bevel=0.014)
        m.box((0.34, 0.16, 0.04), (0, 0.33, 0.37), second, bevel=0.014)
        for s in (-1, 1):
            m.box((0.05, 0.014, 0.2), (s * 0.13, 0.489, 0.1), trim, bevel=0, solid=False)
    m.box((0.24, 0.16, 0.1), (0, 0.325, -0.2), second, bevel=0.03)
    gun(m, second, 0.065, -0.2, -0.47, 0.405, brake=0.09, brake_length=0.1, tip=DARK if hits < 3 else "#1E1A1A")
    m.disc(0.09, 0.035, (0.0, 0.485, 0.03), second, sides=12)
    if hits >= 2:
        # Scorch marks lie flat on the armor.
        for x, z, r in ((-0.14, -0.27, 0.06), (0.165, 0.34, 0.05)):
            m.disc(r, 0.008, (x, 0.306, z), "#1C1718", sides=7, bevel=0, solid=False)
        m.disc(0.058, 0.008, (0.1, 0.487, 0.165), "#1C1718", sides=7, bevel=0, solid=False)
    if hits == 3:
        # The first one lies on the slanted rear edge of the hull.
        glow.box((0.3, 0.014, 0.04), (0, 0.288, 0.408), "#FF9A2E", bevel=0, turn=rot(45))
        for x, y, z, w, d, a in ((-0.14, 0.309, -0.27, 0.1, 0.035, 35), (0.165, 0.309, 0.34, 0.08, 0.028, -30), (0.1, 0.49, 0.165, 0.1, 0.035, 50), (-0.12, 0.487, 0.12, 0.14, 0.025, -60)):
            glow.box((w, 0.014, d), (x, y, z), "#FF9A2E", bevel=0, turn=rot(0, a))
    m.bake_occlusion()
    return {"Body": m, "Glow": glow} if hits == 3 else {"Body": m}


ALL = {
    **{"tank_player_%d" % level: (lambda level=level: player(level)) for level in range(4)},
    "tank_enemy_basic": enemy_basic,
    "tank_enemy_fast": enemy_fast,
    "tank_enemy_rapid": enemy_rapid,
    **{"tank_enemy_armored_%d" % hits: (lambda hits=hits: enemy_armored(hits)) for hits in range(4)},
}
