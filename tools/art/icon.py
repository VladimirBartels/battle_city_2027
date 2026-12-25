#!/usr/bin/env python3
"""Application icon: a small software renderer in plain Python and the scene for it. Run by build.py, or alone:

    python3 tools/art/icon.py

It takes about a minute. The picture is the mean of PASSES images. Every pass has its own place inside the pixel, its own points on the sun and
its own part of the sky, so edges, shadows and occlusion get smooth together. Each point of light is a depth map.
There is no random number and no graphics card in it: the same code gives the same files.
"""
import array
import math
import multiprocessing
import pathlib
import struct
import zlib

from mesh_kit import Mesh, _cross, _dot, _linear, _norm, circle, rect, rgb, rot, rounded

SIZE = 1024
# macOS icon grid: the body on the canvas, its corner and its shadow.
BODY, CORNER = 824, 185.4
SHADOW_DROP, SHADOW_BLUR, SHADOW_ALPHA = 12, 13.0, 0.4

GRID = 3
PASSES = GRID * GRID
SUNS, SKIES = 5, 9  # maps per pass
SUN_MAP, SKY_MAP = 900, 360
REACH = 1.25  # half the width of the depth maps in meters

EYE_TURN, EYE_PITCH, EYE_DISTANCE = 52.0, 27.0, 4.6
FOCUS = (0.0, 0.2, -0.03)
VIEW = 0.665  # half the width of the picture at the focus in meters

SUN = _norm((0.95, 1.25, 0.12))
SUN_SPREAD = 0.075
SUN_COLOR = (1.02, 0.93, 0.79)
SKY_COLOR = (0.50, 0.54, 0.60)
BOUNCE = (0.30, 0.24, 0.18)

AMBER, AMBER_DARK = "#F7AE22", "#D9860F"
RUBBER, CLEAT, DARK, CREAM = "#3A3638", "#57504F", "#2C2829", "#FFF3D6"
SAND, SAND_LIGHT, WOOD = "#DDB987", "#E9CDA2", "#9A6A42"
BACK_TOP, BACK_BOTTOM = "#6FB0EA", "#2F6DB5"  # the blue of the flag
GUN_RAISED = 13.0  # degrees


# --- Scene ---

class SmoothMesh(Mesh):
    """Mesh of the kit with round rims instead of one bevel: here a part is some 300 pixels large."""

    def prism(self, outline, y0, y1, bevel, color, top=(1.0, 1.0), shift=(0.0, 0.0), at=(0, 0, 0), turn=None):
        corners, radius = outline
        bevel, steps, count = min(bevel, radius), 6, len(corners)
        turns = [math.pi / 2 * i / steps for i in range(steps + 1)]
        # Height, distance from the outline, and the normal as shares of outward and up.
        rings = [(y0 + bevel * (1 - math.sin(a)), bevel * (1 - math.cos(a)), math.cos(a), -math.sin(a)) for a in reversed(turns)]
        rings += [(y1 - bevel * (1 - math.sin(a)), bevel * (1 - math.cos(a)), math.cos(a), math.sin(a)) for a in turns]
        points, normals = [], []
        for y, inset, out, lift in rings:
            t = (y - y0) / (y1 - y0)
            for cx, cz, nx, nz in corners:
                x, z = cx + nx * (radius - inset), cz + nz * (radius - inset)
                points.append((x * (1 + (top[0] - 1) * t) + shift[0] * t, y, z * (1 + (top[1] - 1) * t) + shift[1] * t))
                lean = -((x * (top[0] - 1) + shift[0]) * nx + (z * (top[1] - 1) + shift[1]) * nz) / (y1 - y0)
                normals.append((nx * out, lift + lean * out, nz * out))
        triangles = []
        for a in range(0, count * (len(rings) - 1), count):
            for i in range(count):
                j = (i + 1) % count
                triangles += [(a + i, a + j, a + j + count), (a + i, a + j + count, a + i + count)]
        last = count * (len(rings) - 1)
        triangles += [(start, start + i, start + i + 1) for start in (0, last) for i in range(1, count - 1)]
        self.add(points, normals, triangles, color, at, turn, solid=False)


def tank():
    """The player's tank with the proportions of a toy: fewer and larger parts than in the game, to stay clear at 32 px."""
    m = SmoothMesh()
    height, length, width, x = 0.27, 0.8, 0.2, 0.31
    r = height * 0.499
    side = [(-length / 2, 0.0), (length / 2, 0.0), (length / 2, height), (-length / 2, height)]
    along_x = ((0, 1, 0), (0, 0, 1), (1, 0, 0))
    run = length - 2 * r
    for s in (-1, 1):
        m.prism(rounded(side, r, 20), -width / 2, width / 2, 0.028, RUBBER, at=(s * x, 0, 0), turn=along_x)
        around = 2 * run + math.tau * r
        count = 24
        for i in range(count):
            d = around * i / count
            if d < run:
                y, z, tilt = height, d - run / 2, 0.0
            elif d < run + math.pi * r:
                a = (d - run) / r
                y, z, tilt = r + math.cos(a) * r, run / 2 + math.sin(a) * r, math.degrees(a)
            elif d < 2 * run + math.pi * r:
                continue
            else:
                a = (d - 2 * run - math.pi * r) / r + math.pi
                y, z, tilt = r + math.cos(a) * r, -run / 2 + math.sin(a) * r, math.degrees(a)
            m.prism(rect(width * 0.9, 0.05, 0.01, 3), -0.01, 0.014, 0.008, CLEAT, at=(s * x, y, z), turn=rot(tilt))
        for i in range(3):
            at = (s * (x + width / 2 - 0.004), height / 2, run * (i / 2 - 0.5))
            m.disc(height * 0.36, 0.024, at, AMBER_DARK, sides=48, bevel=0.012, turn=rot(0, 0, -90 * s))
            m.disc(height * 0.13, 0.04, at, AMBER, sides=32, bevel=0.012, turn=rot(0, 0, -90 * s))
        m.box((width + 0.035, 0.045, 0.62), (s * x, height + 0.022, 0.03), AMBER_DARK, bevel=0.018, radius=0.03, segments=6)
    m.box((0.46, 0.23, 0.76), (0, 0.09, 0.0), AMBER, bevel=0.04, radius=0.06, segments=8, top=(0.94, 0.86), shift=(0, 0.03))
    m.box((0.5, 0.21, 0.46), (0, 0.31, 0.06), AMBER, bevel=0.055, radius=0.15, segments=12, top=(0.84, 0.84))
    m.disc(0.1, 0.045, (0.0, 0.51, 0.1), AMBER_DARK, sides=48, bevel=0.018)
    # The gun is raised: its dark muzzle stands out against the blue and leaves the lamps free.
    for radius, start, end, color, bevel in ((0.088, 0.1, 0.285, AMBER_DARK, 0.025), (0.06, 0.2, 0.52, AMBER, 0.01),
                                             (0.094, 0.45, 0.61, DARK, 0.022), (0.052, 0.58, 0.612, "#0E0C0C", 0.001)):
        m.prism(circle(radius, 48), start, end, bevel, color, at=(0, 0.375, 0.05), turn=rot(-90 + GUN_RAISED))
    for s in (-1, 1):
        m.barrel(0.042, -0.3, -0.385, CREAM, sides=32, x=s * 0.14, y=0.225, bevel=0.014)
    return m


def tile():
    """One tile of the battlefield on its wooden stand. The top is at y = 0."""
    m = SmoothMesh()
    m.prism(rect(1.2, 1.2, 0.13, 14), -0.17, -0.012, 0.03, WOOD)
    m.prism(rect(1.1, 1.1, 0.09, 12), -0.05, 0.0, 0.012, SAND)
    return m


def triangles_of(*meshes):
    """(corners, normals, linear color) for every triangle."""
    result = []
    for m in meshes:
        for t in m.triangles:
            color = tuple(_linear(c) for c in m.colors[t[0]])
            result.append(([m.points[i] for i in t], [m.normals[i] for i in t], color))
    return result


# --- Renderer ---

def fill(corners, size, depth, owner=None, number=0):
    """Draws a triangle of (x, y, nearness) into the buffer `depth`, where the larger value wins."""
    (x0, y0, d0), (x1, y1, d1), (x2, y2, d2) = corners
    area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if abs(area) < 1e-9:
        return
    dx = ((d1 - d0) * (y2 - y0) - (d2 - d0) * (y1 - y0)) / area
    dy = ((d2 - d0) * (x1 - x0) - (d1 - d0) * (x2 - x0)) / area
    edges = [e if e[1] <= e[3] else (e[2], e[3], e[0], e[1]) for e in ((x0, y0, x1, y1), (x1, y1, x2, y2), (x2, y2, x0, y0))]
    for row in range(max(0, math.ceil(min(y0, y1, y2))), min(size - 1, math.floor(max(y0, y1, y2))) + 1):
        cuts = [ax + (bx - ax) * (row - ay) / (by - ay) for ax, ay, bx, by in edges if ay <= row <= by and by > ay]
        if len(cuts) < 2:
            continue
        first, last = max(0, math.ceil(min(cuts))), min(size - 1, math.floor(max(cuts)))
        value = d0 + (first - x0) * dx + (row - y0) * dy
        for i in range(row * size + first, row * size + last + 1):
            if value > depth[i]:
                depth[i] = value
                if owner is not None:
                    owner[i] = number
            value += dx


def basis(direction):
    side = _norm(_cross((0.0, 1.0, 0.0), direction))
    return side, _cross(direction, side)


def depth_map(triangles, direction, size):
    """What the light from this direction reaches. The first two results turn a point into a column and a row."""
    side, up = basis(direction)
    k = size / 2 / REACH
    side, up = (tuple(k * c for c in axis) for axis in (side, up))
    depth = array.array("f", [-9.0]) * (size * size)
    for corners, _normals, _color in triangles:
        fill([(size / 2 + _dot(p, side), size / 2 + _dot(p, up), _dot(p, direction)) for p in corners], size, depth)
    return side, up, direction, size, depth


def lit(maps, point, normal, bias):
    """Light from all directions of `maps`: the mean cosine, with 0 for the blocked ones."""
    # The point is lifted off its own surface.
    px, py, pz = point[0] + 0.006 * normal[0], point[1] + 0.006 * normal[1], point[2] + 0.006 * normal[2]
    nx, ny, nz = normal
    total = 0.0
    for (ux, uy, uz), (vx, vy, vz), (dx, dy, dz), size, depth in maps:
        facing = nx * dx + ny * dy + nz * dz
        if facing > 0:
            x = int(size / 2 + px * ux + py * uy + pz * uz + 0.5)
            y = int(size / 2 + px * vx + py * vy + pz * vz + 0.5)
            if not (0 <= x < size and 0 <= y < size and depth[y * size + x] > px * dx + py * dy + pz * dz + bias):
                total += facing
    return total / len(maps)


def lights(number):
    """Directions to the sun and to the sky for one pass. All passes together cover both evenly."""
    golden = math.pi * (3 - math.sqrt(5))
    side, up = basis(SUN)
    suns, skies = [], []
    for i in range(SUNS):
        k = i * PASSES + number
        r, a = SUN_SPREAD * math.sqrt((k + 0.5) / (SUNS * PASSES)), k * golden
        suns.append(_norm(tuple(SUN[j] + r * (math.cos(a) * side[j] + math.sin(a) * up[j]) for j in range(3))))
    for i in range(SKIES):
        k = i * PASSES + number
        y = 1 - (k + 0.5) / (SKIES * PASSES)
        r, a = math.sqrt(1 - y * y), k * golden
        skies.append((r * math.cos(a), y, r * math.sin(a)))
    return suns, skies


def render_pass(job):
    """One image of linear colors, size x size, three floats a pixel."""
    size, number = job
    triangles = triangles_of(tank(), tile())
    suns, skies = lights(number)
    sun_maps = [depth_map(triangles, d, SUN_MAP) for d in suns]
    sky_maps = [depth_map(triangles, d, SKY_MAP) for d in skies]

    turn, pitch = math.radians(EYE_TURN), math.radians(EYE_PITCH)
    to_eye = (math.sin(turn) * math.cos(pitch), math.sin(pitch), -math.cos(turn) * math.cos(pitch))
    right, up = basis(to_eye)
    (rx, ry, rz), (ux, uy, uz), (ex, ey, ez) = right, up, to_eye
    eye = tuple(f + EYE_DISTANCE * d for f, d in zip(FOCUS, to_eye))
    scale = size / 2 / VIEW * EYE_DISTANCE
    # The corner of the pixel grid is moved by the place of this pass inside the pixel.
    ox, oy = size / 2 - (number % GRID + 0.5) / GRID, size / 2 - (number // GRID + 0.5) / GRID
    near, owner = array.array("d", [0.0]) * (size * size), array.array("l", [-1]) * (size * size)
    screen = []
    for index, (corners, _normals, _color) in enumerate(triangles):
        flat = []
        for p in corners:
            v = tuple(p[i] - eye[i] for i in range(3))
            w = -1.0 / _dot(v, to_eye)
            flat.append((ox + scale * w * _dot(v, right), oy - scale * w * _dot(v, up), w))
        screen.append(flat)
        fill(flat, size, near, owner, index)

    half = _norm((SUN[0] + ex, SUN[1] + ey, SUN[2] + ez))
    top, bottom = ([_linear(c) for c in rgb(color)] for color in (BACK_TOP, BACK_BOTTOM))
    floor = min(p[1] for corners, _n, _c in triangles for p in corners)
    image = array.array("f", [0.0]) * (3 * size * size)
    for i in range(size * size):
        column, row = i % size, i // size
        sx, sy = (column - ox) / scale, (oy - row) / scale
        ray = (sx * rx + sy * ux - ex, sx * ry + sy * uy - ey, sx * rz + sy * uz - ez)
        index = owner[i]
        if index < 0:
            # The backdrop is a blue floor. Only the shadow shows that it is one.
            t = (floor - eye[1]) / ray[1]
            point, normal = (eye[0] + t * ray[0], floor, eye[2] + t * ray[2]), (0.0, 1.0, 0.0)
            fade = min(math.hypot(column / size - 0.42, row / size - 0.12), 1.0)
            fade = fade * fade * (3 - 2 * fade)
            color = [a + (b - a) * fade for a, b in zip(top, bottom)]
        else:
            corners, normals, color = triangles[index]
            (x0, y0, w0), (x1, y1, w1), (x2, y2, w2) = screen[index]
            area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
            b = ((column - x0) * (y2 - y0) - (x2 - x0) * (row - y0)) / area
            c = ((x1 - x0) * (row - y0) - (column - x0) * (y1 - y0)) / area
            a, b, c = (1 - b - c) * w0, b * w1, c * w2
            t = 1.0 / near[i]
            point = (eye[0] + t * ray[0], eye[1] + t * ray[1], eye[2] + t * ray[2])
            na, nb, nc = normals
            normal = _norm((a * na[0] + b * nb[0] + c * nc[0], a * na[1] + b * nb[1] + c * nc[1], a * na[2] + b * nb[2] + c * nc[2]))
        sun, sky = lit(sun_maps, point, normal, 0.004), 2 * lit(sky_maps, point, normal, 0.012)
        shine = 0.0
        if index >= 0 and sun > 0:
            # A soft highlight, half-way between the sun and the eye.
            shine = 0.09 * max(0.0, _dot(half, normal)) ** 36 * sun / max(0.1, _dot(SUN, normal))
        bounce = 0.5 - 0.5 * normal[1]
        for k in range(3):
            image[3 * i + k] = color[k] * (SUN_COLOR[k] * sun + SKY_COLOR[k] * sky + BOUNCE[k] * bounce) + shine
    return image


def render(size, pool):
    """Picture in sRGB, a list of bytes for every row."""
    total = [0.0] * (3 * size * size)
    for image in pool.imap(render_pass, [(size, number) for number in range(PASSES)]):
        total = [a + b for a, b in zip(total, image)]

    def display(value):
        # Straight up to 0.7, then a soft shoulder instead of clipped highlights.
        value /= PASSES
        if value > 0.7:
            value = 0.7 + 0.3 * (1 - math.exp((0.7 - value) / 0.3))
        value = 12.92 * value if value <= 0.0031308 else 1.055 * value ** (1 / 2.4) - 0.055
        return min(255, max(0, round(255 * value)))

    line = 3 * size
    return [[display(v) for v in total[row * line:(row + 1) * line]] for row in range(size)]


# --- Shape and files ---

def coverage(x, y):
    """How much of the pixel is inside the body, 0 to 1. The corners are continuous, like those of system icons."""
    half, reach, power = BODY / 2, 1.25 * CORNER, 2.6
    x, y = abs(x + 0.5 - SIZE / 2), abs(y + 0.5 - SIZE / 2)
    if x <= half - 1 - reach or y <= half - 1 - reach:
        return 1.0 if max(x, y) < half else 0.0
    count = 0
    for sub in range(64):
        u = max(0.0, x + (sub % 8 - 3.5) / 8 - half + reach) / reach
        v = max(0.0, y + (sub // 8 - 3.5) / 8 - half + reach) / reach
        count += u ** power + v ** power <= 1.0
    return count / 64


def blurred(rows, sigma):
    """Gaussian blur of a picture that is the same after swapping rows and columns."""
    reach = math.ceil(3 * sigma)
    weights = [math.exp(-0.5 * (i / sigma) ** 2) for i in range(-reach, reach + 1)]
    weights = [w / sum(weights) for w in weights]
    for _ in range(2):
        padded = [[0.0] * reach + row + [0.0] * reach for row in rows]
        # Turned over after each pass, so the second one goes along the columns.
        rows = [list(column) for column in zip(*(
            [sum(map(float.__mul__, weights, row[i:i + 2 * reach + 1])) for i in range(len(row) - 2 * reach)] for row in padded))]
    return rows


def write_png(path, rows, channels):
    data, previous = bytearray(), [0] * (channels * SIZE)
    for row in rows:
        data.append(2)  # each byte minus the one above it
        data += bytes((a - b) & 255 for a, b in zip(row, previous))
        previous = row
    chunk = lambda kind, body: struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6 if channels == 4 else 2, 0, 0, 0))
                     + chunk(b"sRGB", b"\0") + chunk(b"IDAT", zlib.compress(bytes(data), 9)) + chunk(b"IEND", b""))


def write(folder):
    """Returns the paths of both pictures: the macOS shape and the full square."""
    folder.mkdir(parents=True, exist_ok=True)
    with multiprocessing.Pool() as pool:
        write_png(folder / "app_icon_full.png", render(SIZE, pool), 3)
        body = render(BODY, pool)
    mask = [[coverage(x, y) for x in range(SIZE)] for y in range(SIZE)]
    shadow = blurred(mask, SHADOW_BLUR)
    margin, rows = (SIZE - BODY) // 2, []
    for y in range(SIZE):
        row = []
        for x in range(SIZE):
            inside = mask[y][x]
            under = SHADOW_ALPHA * shadow[y - SHADOW_DROP][x] if y >= SHADOW_DROP else 0.0
            alpha = inside + under * (1 - inside)
            level = round(255 * alpha)
            color = [0, 0, 0]
            if inside and level:
                # The shadow is black, so the picture only gets darker where both meet.
                at = 3 * (x - margin)
                color = [round(c * inside / alpha) for c in body[y - margin][at:at + 3]]
            row += color + [level]
        rows.append(row)
    write_png(folder / "app_icon.png", rows, 4)
    return folder / "app_icon.png", folder / "app_icon_full.png"


if __name__ == "__main__":
    write(pathlib.Path(__file__).resolve().parents[2] / "game" / "assets" / "ui")
