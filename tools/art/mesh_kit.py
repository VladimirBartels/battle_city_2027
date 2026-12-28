"""Small modelling kit: beveled solids with vertex colors, baked occlusion, GLB output.

Plain Python, no packages. Y is up, models face -Z, units are meters.
Colors are sRGB hex strings, the GLB stores them linear as glTF requires.
"""
import json
import math
import struct


def _norm(v):
    length = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / length for c in v)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def rgb(color):
    return tuple(int(color[i:i + 2], 16) / 255.0 for i in (1, 3, 5))


def mix(a, b, t):
    """Blend of two hex colors."""
    return "#" + "".join("%02X" % round(255 * (x + (y - x) * t)) for x, y in zip(rgb(a), rgb(b)))


def rot(x=0.0, y=0.0, z=0.0):
    """Rotation matrix from angles in degrees, applied in the order X, Y, Z."""
    cx, sx, cy, sy, cz, sz = (f(math.radians(a)) for a in (x, y, z) for f in (math.cos, math.sin))
    return (
        (cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx),
        (sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx),
        (-sy, cy * sx, cy * cx),
    )


def _apply(matrix, v):
    return tuple(_dot(row, v) for row in matrix)


# ---------- outlines ----------
# An outline is a convex polygon in the XZ plane with rounded corners:
# a list of (arc center x, z, normal x, z) and the corner radius.

def rounded(points, radius, segments=1):
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    if area < 0:
        points = points[::-1]
    count, result = len(points), []
    normals = []
    for i in range(count):
        a, b = points[i], points[(i + 1) % count]
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dz)
        normals.append((dz / length, -dx / length))
    for i in range(count):
        n1, n2, p = normals[i - 1], normals[i], points[i]
        k = radius / (1.0 + n1[0] * n2[0] + n1[1] * n2[1])
        center = (p[0] - k * (n1[0] + n2[0]), p[1] - k * (n1[1] + n2[1]))
        a1 = math.atan2(n1[1], n1[0])
        turn = (math.atan2(n2[1], n2[0]) - a1) % math.tau
        for s in range(segments + 1):
            a = a1 + turn * s / segments
            result.append((center[0], center[1], math.cos(a), math.sin(a)))
    return result, radius


def rect(width, depth, radius, segments=1):
    x, z = width / 2, depth / 2
    return rounded([(-x, -z), (x, -z), (x, z), (-x, z)], radius, segments)


def circle(radius, sides):
    return [(0.0, 0.0, math.cos(i * math.tau / sides), math.sin(i * math.tau / sides)) for i in range(sides)], radius


class Mesh:
    """Triangles with positions, normals, colors and one UV set. Each solid is remembered for occlusion."""

    def __init__(self):
        self.points, self.normals, self.colors, self.uvs, self.triangles = [], [], [], [], []
        self.parts = []
        self.unshaded = set()
        # Numbers for a shader that moves vertices, the same even count for each: UV2 first, then CUSTOM0 and CUSTOM1.
        # See effects.py and `tracks` in tanks.py.
        self.motion = []

    def add(self, points, normals, triangles, color, at=(0, 0, 0), turn=None, uv=(0.0, 0.0), solid=True):
        first = len(self.points)
        if turn:
            points = [_apply(turn, p) for p in points]
            normals = [_apply(turn, n) for n in normals]
        points = [tuple(p[i] + at[i] for i in range(3)) for p in points]
        self.points += points
        self.normals += [_norm(n) for n in normals]
        self.colors += [rgb(color)] * len(points) if isinstance(color, str) else color
        self.uvs += [uv] * len(points) if isinstance(uv, tuple) else uv
        for a, b, c in triangles:
            pa, pb, pc = points[a], points[b], points[c]
            face = _cross(tuple(pb[i] - pa[i] for i in range(3)), tuple(pc[i] - pa[i] for i in range(3)))
            if _dot(face, face) < 1e-16:
                continue
            average = tuple(self.normals[first + a][i] + self.normals[first + b][i] + self.normals[first + c][i] for i in range(3))
            if _dot(face, average) < 0:
                b, c = c, b
            self.triangles.append((first + a, first + b, first + c))
        if solid:
            low = [min(p[i] for p in points) for i in range(3)]
            high = [max(p[i] for p in points) for i in range(3)]
            self.parts.append((first, len(self.points), low, high))

    def prism(self, outline, y0, y1, bevel, color, top=(1.0, 1.0), shift=(0.0, 0.0),
              at=(0, 0, 0), turn=None, caps=(True, True), uv=(0.0, 0.0), solid=True):
        """Extruded outline with beveled rims. `top` scales the upper outline, `shift` moves it (X, Z)."""
        corners, radius = outline
        bevel = min(bevel, radius)
        rings = [(y0, bevel, 0), (y0 + bevel, 0.0, 1), (y1 - bevel, 0.0, 1), (y1, bevel, 2)] if bevel else [(y0, 0, 1), (y1, 0, 1)]
        points, normals, triangles = [], [], []
        count = len(corners)

        def place(corner, y, inset):
            t = (y - y0) / (y1 - y0)
            x = corner[0] + corner[2] * (radius - inset)
            z = corner[1] + corner[3] * (radius - inset)
            return (x * (1 + (top[0] - 1) * t) + shift[0] * t, y, z * (1 + (top[1] - 1) * t) + shift[1] * t)

        for y, inset, kind in rings:
            for corner in corners:
                points.append(place(corner, y, inset))
                if kind == 1:
                    low, high = place(corner, y0, 0.0), place(corner, y1, 0.0)
                    lean = -((high[0] - low[0]) * corner[2] + (high[2] - low[2]) * corner[3]) / (y1 - y0)
                    normals.append((corner[2], lean, corner[3]))
                else:
                    normals.append((0, -1 if kind == 0 else 1, 0))
        for ring in range(len(rings) - 1):
            for i in range(count):
                a, b = ring * count + i, ring * count + (i + 1) % count
                triangles += [(a, b, b + count), (a, b + count, a + count)]
        for cap, ring, up in ((caps[0], 0, -1), (caps[1], len(rings) - 1, 1)):
            if not cap:
                continue
            start = ring * count
            if not bevel:
                points += points[start:start + count]
                normals += [(0, up, 0)] * count
                start = len(points) - count
            triangles += [(start, start + i, start + i + 1) for i in range(1, count - 1)]
        self.add(points, normals, triangles, color, at, turn, uv, solid)

    def box(self, size, at, color, bevel=0.02, radius=None, segments=1, **options):
        """`at` is the center of the bottom."""
        radius = bevel if radius is None else radius
        self.prism(rect(size[0], size[2], radius, segments), 0.0, size[1], bevel, color, at=at, **options)

    def disc(self, radius, height, at, color, sides=12, bevel=0.01, **options):
        self.prism(circle(radius, sides), 0.0, height, bevel, color, at=at, **options)

    def barrel(self, radius, start, end, color, sides=10, bevel=0.008, top=1.0, x=0.0, y=0.0, **options):
        """Cylinder along -Z from z = start to z = end (end < start)."""
        self.prism(circle(radius, sides), 0.0, start - end, bevel, color, top=(top, top), at=(x, y, start), turn=rot(-90), **options)

    def lathe(self, profile, color, sides=16, at=(0, 0, 0), turn=None, solid=True):
        """Smooth body of revolution around Y. `profile`: (radius, y) from the bottom up."""
        points, normals, triangles = [], [], []
        for k, (r, y) in enumerate(profile):
            a, b = profile[max(k - 1, 0)], profile[min(k + 1, len(profile) - 1)]
            for i in range(sides):
                c, s = math.cos(i * math.tau / sides), math.sin(i * math.tau / sides)
                points.append((r * c, y, r * s))
                normals.append(_norm(((b[1] - a[1]) * c, a[0] - b[0], (b[1] - a[1]) * s)))
        for k in range(len(profile) - 1):
            for i in range(sides):
                a, b = k * sides + i, k * sides + (i + 1) % sides
                triangles += [(a, b, b + sides), (a, b + sides, a + sides)]
        self.add(points, normals, triangles, color, at, turn, solid=solid)

    def arc(self, r0, r1, y0, y1, a0, a1, color, steps=8, **options):
        """Curved bar around Y between two angles in degrees. A full circle has no end faces."""
        full = a1 - a0 >= 360
        spots = [math.radians(a0 + (a1 - a0) * i / steps) for i in range(steps + 1)]
        section = [(r0, y0), (r1, y0), (r1, y1), (r0, y1)]
        points, normals, triangles = [], [], []
        for k, side in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
            first = len(points)
            for a in spots:
                for r, y in (section[k], section[(k + 1) % 4]):
                    points.append((r * math.cos(a), y, r * math.sin(a)))
                    normals.append((side[0] * math.cos(a), side[1], side[0] * math.sin(a)))
            for i in range(first, first + 2 * steps, 2):
                triangles += [(i, i + 1, i + 3), (i, i + 3, i + 2)]
        for a, sign in () if full else ((spots[0], 1), (spots[-1], -1)):
            first = len(points)
            points += [(r * math.cos(a), y, r * math.sin(a)) for r, y in section]
            normals += [(sign * math.sin(a), 0, -sign * math.cos(a))] * 4
            triangles += [(first, first + 1, first + 2), (first, first + 2, first + 3)]
        self.add(points, normals, triangles, color, **options)

    def place(self, turn=None, at=(0, 0, 0), scale=1.0):
        """Moves everything built so far: size, then turn, then place."""
        turn = turn or rot()
        self.points = [tuple(c + at[i] for i, c in enumerate(_apply(turn, tuple(scale * c for c in p)))) for p in self.points]
        self.normals = [_apply(turn, n) for n in self.normals]

    def bake_occlusion(self, strength=0.75, reach=0.45, rays=48):
        """Darkens vertices that are blocked by the boxes around other solids or by the ground.

        Parts in `unshaded` keep their color: long ones that end inside another part would turn black.
        """
        directions = []
        for i in range(rays):
            y = 1 - 2 * (i + 0.5) / rays
            r, a = math.sqrt(1 - y * y), i * math.pi * (3 - math.sqrt(5))
            directions.append((r * math.cos(a), y, r * math.sin(a)))
        shrink = 0.012
        for own, (first, last, _low, _high) in enumerate(self.parts):
            if own in self.unshaded:
                continue
            boxes = [([v + shrink for v in p[2]], [v - shrink for v in p[3]]) for i, p in enumerate(self.parts) if i != own]
            cache = {}
            for index in range(first, last):
                key = (self.points[index], self.normals[index])
                if key not in cache:
                    normal = key[1]
                    origin = tuple(key[0][i] + normal[i] * 0.004 for i in range(3))
                    total = blocked = 0.0
                    for d in directions:
                        weight = _dot(d, normal)
                        if weight <= 0.05:
                            continue
                        total += weight
                        near = reach
                        if d[1] < 0:
                            near = min(near, max(0.0, -origin[1] / d[1]))
                        for low, high in boxes:
                            t0, t1 = 0.0, near
                            for i in range(3):
                                if low[i] >= high[i]:
                                    t0 = t1
                                    break
                                if abs(d[i]) < 1e-9:
                                    if not low[i] < origin[i] < high[i]:
                                        t0 = t1
                                        break
                                else:
                                    a, b = (low[i] - origin[i]) / d[i], (high[i] - origin[i]) / d[i]
                                    t0, t1 = max(t0, min(a, b)), min(t1, max(a, b))
                                    if t0 >= t1:
                                        break
                            if t0 < t1:
                                near = t0
                        blocked += weight * (1 - near / reach)
                    cache[key] = 1 - strength * blocked / total
                self.colors[index] = tuple(c * cache[key] for c in self.colors[index])


def _linear(c):
    c = min(max(c, 0.0), 1.0)
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def write_glb(path, meshes):
    """`meshes`: name -> Mesh. Every mesh becomes a node with one surface."""
    blob, views, accessors, nodes, items = bytearray(), [], [], [], []

    def store(data, component, kind, count, target, **extra):
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": target})
        accessors.append({"bufferView": len(views) - 1, "componentType": component, "count": count, "type": kind, **extra})
        blob.extend(data)
        blob.extend(b"\0" * (-len(blob) % 4))
        return len(accessors) - 1

    for name, mesh in meshes.items():
        # Identical vertices are merged. Rounding keeps the output the same on every run.
        lookup, order, indices = {}, [], []
        for triangle in mesh.triangles:
            for i in triangle:
                key = (tuple(round(c, 5) + 0.0 for c in mesh.points[i]), tuple(round(c, 4) + 0.0 for c in mesh.normals[i]),
                       tuple(round(65535 * _linear(c)) for c in mesh.colors[i]), tuple(round(c, 5) + 0.0 for c in mesh.uvs[i]),
                       tuple(round(c, 5) + 0.0 for c in mesh.motion[i]) if mesh.motion else ())
                if key not in lookup:
                    lookup[key] = len(order)
                    order.append(key)
                indices.append(lookup[key])
        count = len(order)
        assert count < 65536, name
        pack = lambda part, size, code: b"".join(struct.pack("<%d%s" % (size, code), *key[part]) for key in order)
        bounds = {"min": [min(k[0][i] for k in order) for i in range(3)], "max": [max(k[0][i] for k in order) for i in range(3)]}
        attributes = {
            "POSITION": store(pack(0, 3, "f"), 5126, "VEC3", count, 34962, **bounds),
            "NORMAL": store(pack(1, 3, "f"), 5126, "VEC3", count, 34962),
            "COLOR_0": store(b"".join(struct.pack("<4H", *k[2], 65535) for k in order), 5123, "VEC4", count, 34962, normalized=True),
            "TEXCOORD_0": store(pack(3, 2, "f"), 5126, "VEC2", count, 34962),
        }
        if mesh.motion:
            # Godot reads sets 2 and 3 as CUSTOM0, 4 and 5 as CUSTOM1.
            for k in range(len(mesh.motion[0]) // 2):
                attributes["TEXCOORD_%d" % (k + 1)] = store(
                    b"".join(struct.pack("<2f", *key[4][2 * k:2 * k + 2]) for key in order), 5126, "VEC2", count, 34962)
        index = store(struct.pack("<%dH" % len(indices), *indices), 5123, "SCALAR", len(indices), 34963)
        items.append({"name": name, "primitives": [{"attributes": attributes, "indices": index, "material": 0}]})
        nodes.append({"name": name, "mesh": len(items) - 1})
    document = {
        "asset": {"version": "2.0", "generator": "Battle City 2027 tools/art"},
        "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": items,
        "materials": [{"name": "vertex_color", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.6}}],
        "buffers": [{"byteLength": len(blob)}], "bufferViews": views, "accessors": accessors,
    }
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
        file.write(struct.pack("<I4s", len(text), b"JSON") + text)
        file.write(struct.pack("<I4s", len(blob), b"BIN\0") + blob)
