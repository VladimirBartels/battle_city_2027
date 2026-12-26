"""What lies on the table beside the field: the tray of the enemy reserve, the boards of the players and of the base.

Both are wooden boards with recesses, lower than the stand. The game puts the tank models on their markers.
The tray and the board of the base are in field coordinates. A player board starts at its own top left corner on the table (y = 0).
"""
import math

from mesh_kit import Mesh, _cross, _norm, circle, mix, rgb, rot
from scenery import GOLD, NAVY, NAVY_DARK, _cloth

WIDTH, LENGTH, HEIGHT = 1.25, 6.5, 0.32
TABLE = -0.62
SAND, HOLLOW = "#A67A4E", "#5E3D26"
UP = (0, 1, 0)

# ---------- tray ----------
COLUMNS, ROWS = 2, 10
TRAY_X, TRAY_Z = 14.15, 0.0
PITCH = (0.59, 0.636)
RECESS, RECESS_DEPTH = (0.55, 0.596), 0.06
MODEL_SCALE = 0.53

# ---------- player board ----------
# Two boards are as long as the tray. They mirror it on the other side of the field, whose center is at x = 6.5.
GAP = 0.3
BOARD_LENGTH = (LENGTH - GAP) / 2
BOARD_X = 13.0 - TRAY_X - WIDTH
CELL_WIDTH = 1.17
# Centers and lengths of the three parts from the top: tank, stars, lives.
TANK_Z, TANK_LENGTH = 0.66, 1.24
STARS_Z, STARS_LENGTH = 1.55, 0.54
LIVES_Z, LIVES_LENGTH = 2.44, 1.24
HEART_TOP, OUT_TOP = 0.045, 0.06

# ---------- board of the base ----------
# Under the boards of the players, with one place for every life.
FLAGS, FLAG_PITCH, FLAG_DEPTH = 3, 0.74, 0.06
FLAG_BOARD_Z, FLAG_BOARD_LENGTH = TRAY_Z + LENGTH + GAP, FLAGS * FLAG_PITCH + 0.08
FLAG_LEAN = -50  # the flags lean back more than the one of the base, so that they fit into their places


def _transform(x, y, z, scale=1.0):
    return "Transform3D(%s, %.6g, %.6g, %.6g)" % (", ".join("%g" % (scale if i % 4 == 0 else 0) for i in range(9)), x, y, z)


def _ring(m, rings, uv=None):
    """Closed strips between outlines with the same number of points. Ring: (points, normals, color)."""
    count = len(rings[0][0])
    points, normals, colors, triangles = [], [], [], []
    for ring_points, ring_normals, color in rings:
        points += ring_points
        normals += ring_normals
        colors += [color] * count
    for k in range(len(rings) - 1):
        for i in range(count):
            a, b = k * count + i, k * count + (i + 1) % count
            triangles += [(a, b, b + count), (a, b + count, a + count)]
    m.add(points, normals, triangles, colors, uv=[uv(p) for p in points] if uv else (0.0, 0.0), solid=False)


def _outline(smooth, plain, radius, steps, cuts=((), (), (), ())):
    """Pairs of points around two rectangles (x0, x1, z0, z1): on the rounded one, its normal, on the plain one.

    `cuts`: more points on the near, left, far and right side, where other parts begin.
    """
    x0, x1, z0, z1 = smooth
    result = []
    for k in range(4):
        x, z = ((x1, z1), (x0, z1), (x0, z0), (x1, z0))[k]
        target = ((plain[1], plain[3]), (plain[0], plain[3]), (plain[0], plain[2]), (plain[1], plain[2]))[k]
        sx, sz = ((1, 1), (-1, 1), (-1, -1), (1, -1))[k]
        for s in range(steps + 1):
            a = math.pi / 2 * (k + s / steps)
            c, n = (x - sx * radius, z - sz * radius), (math.cos(a), math.sin(a))
            result.append(((c[0] + radius * n[0], c[1] + radius * n[1]), n, target))
        # The side after this corner.
        for cut in sorted(cuts[k], reverse=k < 2):
            n = ((0, 1), (-1, 0), (0, -1), (1, 0))[k]
            result.append(((x, cut), n, (target[0], cut)) if k % 2 else ((cut, z), n, (cut, target[1])))
    return result


def _recess(wood, floor, grain, cell, size, top, depth, color, corner, steps, cuts=((), (), (), ())):
    """One cell of a board with a rounded recess in its middle. The floor is darker along the wall, as if in its shade."""
    x, z = (cell[0] + cell[1]) / 2, (cell[2] + cell[3]) / 2
    hole = _outline((x - size[0] / 2, x + size[0] / 2, z - size[1] / 2, z + size[1] / 2), cell, corner, steps, cuts)
    ups = [UP] * len(hole)
    at = lambda inset, y: [(p[0] - n[0] * inset, y, p[1] - n[1] * inset) for p, n, _t in hole]
    inward = [(-n[0], 0.4, -n[1]) for _p, n, _t in hole]
    _ring(wood, [([(t[0], top, t[1]) for _p, _n, t in hole], ups, (1.0,) * 3), (at(0, top), ups, (1.0,) * 3)], grain)
    _ring(wood, [(at(0, top), inward, (0.84,) * 3), (at(0, top - depth), inward, (0.6,) * 3)], grain)
    inner = at(min(0.1, corner * 0.6), top - depth)
    _ring(floor, [(at(0, top - depth), ups, rgb(mix(color, "#4A2C18", 0.42))), (inner, ups, rgb(color))])
    floor.add(inner, ups, [(0, i, i + 1) for i in range(1, len(inner) - 1)], color, solid=False)


def _border(wood, grain, board, cells, cuts, top, bottom):
    """Rounded frame from the cells to the table. It has a point at every cell, so that no gaps open between them."""
    outline = _outline(board, cells, 0.12, 4, cuts)
    ups, out = [UP] * len(outline), [(n[0], 0, n[1]) for _p, n, _t in outline]
    at = lambda inset, y: [(p[0] - n[0] * inset, y, p[1] - n[1] * inset) for p, n, _t in outline]
    bevel = 0.035
    _ring(wood, [([(t[0], top, t[1]) for _p, _n, t in outline], ups, (1.0,) * 3), (at(bevel, top), ups, (1.0,) * 3),
                 (at(0, top - bevel), out, (0.95,) * 3), (at(0, bottom), out, (0.7,) * 3)], grain)


def _slot(index):
    row, column = divmod(index, COLUMNS)
    return (TRAY_X + WIDTH / 2 + (column - (COLUMNS - 1) / 2) * PITCH[0], TRAY_Z + LENGTH / 2 + (row - (ROWS - 1) / 2) * PITCH[1])


def slots():
    """Name and Transform3D as Godot text for every place, row by row from the top, left then right."""
    for index in range(ROWS * COLUMNS):
        x, z = _slot(index)
        yield "Slot%02d" % (index + 1), _transform(x, TABLE + HEIGHT - RECESS_DEPTH, z, MODEL_SCALE)


def tray():
    wood, floor = Mesh(), Mesh()
    grain = lambda p: (p[2] / 4 + 0.13, (p[0] - p[1]) / 2 + 0.31)
    top = TABLE + HEIGHT
    half = (PITCH[0] / 2, PITCH[1] / 2)
    for index in range(ROWS * COLUMNS):
        x, z = _slot(index)
        _recess(wood, floor, grain, (x - half[0], x + half[0], z - half[1], z + half[1]), RECESS, top, RECESS_DEPTH, SAND, 0.09, 1)
    (x0, z0), (x1, z1) = _slot(0), _slot(ROWS * COLUMNS - 1)
    columns = [x0 + half[0]]
    rows = [_slot(i * COLUMNS)[1] - half[1] for i in range(1, ROWS)]
    _border(wood, grain, (TRAY_X, TRAY_X + WIDTH, TRAY_Z, TRAY_Z + LENGTH), (x0 - half[0], x1 + half[0], z0 - half[1], z1 + half[1]),
            (columns, rows, columns, rows), top, TABLE)
    return {"Wood": wood, "Floor": floor}


def _heart(m, y0, y1, color, size, z):
    """Flat heart with a light rim, its point toward the camera."""
    count = 22
    rim = []
    for i in range(count):
        a = i * math.tau / count
        rim.append((16 * math.sin(a) ** 3 / 32, -(13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a) + 2.5) / 32))
    center = (WIDTH / 2, z)
    place = lambda k, y: [(center[0] + p[0] * k * size, y, center[1] + p[1] * k * size) for p in rim]
    # From the middle, because a heart is not convex.
    face = place(0.95, y1)
    m.add(face + [(center[0], y1, z)], [UP] * (count + 1), [(count, i, (i + 1) % count) for i in range(count)], color, solid=False)
    out = [_norm((p[0], 0.3, p[1])) for p in rim]
    _ring(m, [(face, [_norm((n[0], 0.8, n[2])) for n in out], rgb(mix(color, "#FFFFFF", 0.12))), (place(1, y1 - 0.02), out, rgb(color)),
              (place(1, y0), out, rgb(mix(color, "#000000", 0.4)))])


def tank_place():
    """Transform3D of the tank model."""
    return _transform(WIDTH / 2, HEIGHT - RECESS_DEPTH, TANK_Z + 0.05, 0.94)


def star_places():
    """Center and floor of the three star recesses, left to right."""
    for k in (-1, 0, 1):
        yield WIDTH / 2 + k * CELL_WIDTH / 3, HEIGHT - 0.05, STARS_Z


def player_board():
    """`Out` marks a player without lives: planks nailed across the place of the tank and a gray heart over the red one."""
    wood, floor, out = Mesh(), Mesh(), Mesh()
    grain = lambda p: (p[2] / 4 + 0.51, (p[0] - p[1]) / 2 + 0.07)
    x0, x1 = (WIDTH - CELL_WIDTH) / 2, (WIDTH + CELL_WIDTH) / 2
    between = [x0 + CELL_WIDTH / 3, x1 - CELL_WIDTH / 3]
    span = lambda center, length: (center - length / 2, center + length / 2)
    tank, stars, lives = span(TANK_Z, TANK_LENGTH), span(STARS_Z, STARS_LENGTH), span(LIVES_Z, LIVES_LENGTH)
    _recess(wood, floor, grain, (x0, x1, *tank), (CELL_WIDTH - 0.08, TANK_LENGTH - 0.08), HEIGHT, RECESS_DEPTH, SAND, 0.16, 2, (between, (), (), ()))
    for x, _y, z in star_places():
        half = CELL_WIDTH / 6
        # The outer edges are those of the other cells exactly.
        edges = [x0, *between, x1]
        left = min(edges, key=lambda edge: abs(edge - (x - half)))
        right = min(edges, key=lambda edge: abs(edge - (x + half)))
        _recess(wood, floor, grain, (left, right, *stars), (0.37, 0.47), HEIGHT, 0.05, HOLLOW, 0.13, 2)
    _recess(wood, floor, grain, (x0, x1, *lives), (CELL_WIDTH - 0.08, LIVES_LENGTH - 0.08), HEIGHT, 0.05, SAND, 0.16, 2, ((), (), between, ()))
    rows = [tank[1], stars[1]]
    _border(wood, grain, (0, WIDTH, 0, BOARD_LENGTH), (x0, x1, tank[0], lives[1]), ((), rows, (), rows), HEIGHT, 0)
    _heart(floor, HEIGHT - 0.05, HEIGHT + HEART_TOP, "#B5322B", 1.06, LIVES_Z)
    _heart(out, HEIGHT - 0.05, HEIGHT + OUT_TOP, "#77716C", 1.1, LIVES_Z)
    for turn, y in ((45, 0.0), (-45, 0.05)):
        out.box((0.2, 0.05, 1.42), (WIDTH / 2, HEIGHT + y, TANK_Z), "#4F4540", bevel=0.012, turn=rot(0, turn))
        for end in (-1, 1):
            a = math.radians(turn)
            out.disc(0.035, 0.014, (WIDTH / 2 + end * 0.6 * math.sin(a), HEIGHT + y + 0.05, TANK_Z + end * 0.6 * math.cos(a)), "#D5CEC4", sides=6, bevel=0, solid=False)
    return {"Wood": wood, "Floor": floor, "Out": out}


def star():
    """One star of the rank, lying flat, its center on the floor of the recess."""
    m = Mesh()
    height, edge = 0.1, 0.055
    rim = []
    for i in range(10):
        a, r = i * math.pi / 5, 0.22 if i % 2 == 0 else 0.105
        rim.append((r * math.sin(a), edge, -r * math.cos(a)))
    for i in range(10):
        p, q = rim[i], rim[(i + 1) % 10]
        n = _norm(_cross(tuple(q[k] - p[k] for k in range(3)), tuple((0, height, 0)[k] - p[k] for k in range(3))))
        n = n if n[1] > 0 else tuple(-c for c in n)
        m.add([p, q, (0, height, 0)], [n] * 3, [(0, 1, 2)], "#FFAE00" if i % 2 else "#FFC61F", solid=False)
        side = _norm((p[0] + q[0], 0, p[2] + q[2]))
        m.add([p, q, (q[0], 0, q[2]), (p[0], 0, p[2])], [side] * 4, [(0, 1, 2), (0, 2, 3)], "#C47200", solid=False)
    return {"Star": m}


def board_places():
    """Name and Transform3D of both player boards in field coordinates."""
    for index in range(2):
        yield "Board%d" % (index + 1), _transform(BOARD_X, TABLE, TRAY_Z + index * (BOARD_LENGTH + GAP))


def _first_flag():
    return FLAG_BOARD_Z + (FLAG_BOARD_LENGTH - FLAGS * FLAG_PITCH) / 2


def flag_places():
    """Name and Transform3D of the foot of every flag."""
    for index in range(FLAGS):
        yield "Flag%d" % (index + 1), _transform(BOARD_X + WIDTH / 2 - 0.38, TABLE + HEIGHT - FLAG_DEPTH, _first_flag() + (index + 0.82) * FLAG_PITCH)


def _small_flag():
    """The flag of the base with a shorter pole and a larger cloth."""
    m, lean = Mesh(), rot(FLAG_LEAN)
    m.disc(0.075, 0.04, (0, 0, 0), GOLD, sides=8, bevel=0.012)
    m.disc(0.032, 0.62, (0, 0.01, 0), "#FFFFFF", sides=6, bevel=0, turn=lean)
    m.prism(circle(0.06, 8), 0.6, 0.7, 0.03, GOLD, turn=lean)
    up = 0.19
    _cloth(m, 0.76, 0.4, (0.02, up * lean[1][1], up * lean[2][1]), NAVY, NAVY_DARK, columns=8, rows=2, turn=lean)
    return m


def base_board():
    """The meshes of the flags start at the foot of the pole, so that a lost one can fall over."""
    wood, floor = Mesh(), Mesh()
    result = {"Wood": wood, "Floor": floor}
    grain = lambda p: (p[2] / 4 + 0.37, (p[0] - p[1]) / 2 + 0.59)
    top = TABLE + HEIGHT
    middle = BOARD_X + WIDTH / 2
    x0, x1 = middle - CELL_WIDTH / 2, middle + CELL_WIDTH / 2
    first = _first_flag()
    for index in range(FLAGS):
        z0 = first + index * FLAG_PITCH
        _recess(wood, floor, grain, (x0, x1, z0, z0 + FLAG_PITCH), (CELL_WIDTH - 0.1, FLAG_PITCH - 0.08), top, FLAG_DEPTH, HOLLOW, 0.13, 2)
        result["Flag%d" % (index + 1)] = _small_flag()
    rows = [first + index * FLAG_PITCH for index in range(1, FLAGS)]
    _border(wood, grain, (BOARD_X, BOARD_X + WIDTH, FLAG_BOARD_Z, FLAG_BOARD_Z + FLAG_BOARD_LENGTH), (x0, x1, first, first + FLAGS * FLAG_PITCH),
            ((), rows, (), rows), top, TABLE)
    return result
