#!/usr/bin/env python3
"""Generates the models of the diorama theme: .glb files, their scenes and the wood texture.

    python3 tools/art/build.py

A scene next to each .glb assigns the shared materials from game/assets/materials/. The .import file is
written only if it is missing. The uid is derived from the path, so a clean build gives the same one.
"""
import hashlib
import math
import pathlib
import random
import struct
import zlib

import scenery
import tanks
from mesh_kit import write_glb

ASSETS = pathlib.Path(__file__).resolve().parents[2] / "game" / "assets"
PAINT, GLOW = "toy_paint.tres", "glow.tres"
# Mesh name -> material. Everything else is painted.
MATERIALS = {
    "Brick": "brick.tres", "Steel": "steel.tres", "Water": "water.tres", "Ice": "ice.tres", "Tree": "forest.tres",
    "Glow": GLOW, "Ground": "ground.tres", "Wood": "wood.tres", "Brass": "steel.tres",
}
NO_SHADOW = {"Water", "Ice", "Glow", "Ground"}
MODEL_IMPORT = """[remap]

importer="scene"
importer_version=1
type="PackedScene"
uid="%s"

[deps]

source_file="%s"

[params]

nodes/apply_root_scale=true
nodes/root_scale=1.0
meshes/ensure_tangents=false
meshes/generate_lods=false
meshes/create_shadow_meshes=false
meshes/light_baking=0
meshes/force_disable_compression=true
animation/import=false
"""
TEXTURE_IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"
uid="%s"

[deps]

source_file="%s"

[params]

compress/mode=0
mipmaps/generate=true
detect_3d/compress_to=0
"""


def resource_path(path):
    return "res://" + path.relative_to(ASSETS.parents[1]).as_posix()


def write_import(path, template):
    target = path.with_name(path.name + ".import")
    if not target.exists():
        number = int.from_bytes(hashlib.sha256(resource_path(path).encode()).digest()[:8], "big") >> 1
        digits = "abcdefghijklmnopqrstuvwxy012345678"
        text = ""
        while number:
            number, digit = divmod(number, len(digits))
            text = digits[digit] + text
        target.write_text(template % ("uid://" + text, resource_path(path)))


def write_scene(model, meshes):
    used = sorted({MATERIALS.get(name, PAINT) for name in meshes})
    lines = ["[gd_scene format=3]\n", '[ext_resource type="PackedScene" path="%s" id="model"]' % resource_path(model)]
    lines += ['[ext_resource type="Material" path="res://game/assets/materials/%s" id="%s"]' % (m, m.split(".")[0]) for m in used]
    title = "".join(word.capitalize() for word in model.stem.split("_"))
    lines.append('\n[node name="%s" instance=ExtResource("model")]' % title)
    for index, name in enumerate(meshes):
        lines.append('\n[node name="%s" parent="." index="%d"]' % (name, index))
        lines.append('material_override = ExtResource("%s")' % MATERIALS.get(name, PAINT).split(".")[0])
        if name in NO_SHADOW:
            lines.append("cast_shadow = 0")
    model.with_suffix(".tscn").write_text("\n".join(lines) + "\n")


def write_wood(path, size=512):
    """Tileable grain along U: waves with whole periods, stretched along the board."""
    r = random.Random(27)
    waves = [(r.randint(1, 3), r.randint(3, 40), r.uniform(0, math.tau), 1.0) for _ in range(10)]
    fibers = [r.uniform(-1, 1) for _ in range(size)]
    rows = bytearray()
    dark, light = (122, 72, 40), (172, 110, 66)
    for v in range(size):
        rows.append(0)
        for u in range(size):
            a, b = u / size * math.tau, v / size * math.tau
            bend = 0.25 * math.sin(a + 2 * b) + 0.12 * math.sin(2 * a - 3 * b)
            total = sum(math.sin(fu * a * 0 + fv * (b + bend * 0.35) + p + 0.6 * math.sin(fu * a)) for fu, fv, p, _k in waves) / 10
            t = min(max(0.5 + 0.75 * total + 0.09 * fibers[v] + 0.05 * fibers[(v * 7 + u // 32) % size], 0.0), 1.0)
            rows += bytes(round(x + (y - x) * t) for x, y in zip(dark, light))
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))
    write_import(path, TEXTURE_IMPORT)


def main():
    models, environment = ASSETS / "models", ASSETS / "environment"
    models.mkdir(parents=True, exist_ok=True)
    environment.mkdir(parents=True, exist_ok=True)
    for name, make in {**tanks.ALL, **scenery.ALL}.items():
        meshes = make()
        path = (environment if name in ("ground", "stand") else models) / (name + ".glb")
        write_glb(path, meshes)
        write_import(path, MODEL_IMPORT)
        write_scene(path, meshes)
        print("%-24s %5d triangles" % (name, sum(len(m.triangles) for m in meshes.values())))
    write_wood(environment / "wood.png")


if __name__ == "__main__":
    main()
