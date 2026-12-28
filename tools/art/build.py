#!/usr/bin/env python3
"""Generates the diorama theme: models and effects (.glb files and their scenes), the ceremony after
the last stage, the wood texture, the interface and the application icon, which takes about a minute.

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

import bonuses
import ceremony
import effects
import icon
import interface
import reserve
import scenery
import tanks
from mesh_kit import write_glb

ASSETS = pathlib.Path(__file__).resolve().parents[2] / "game" / "assets"
PAINT, TANK_PAINT, GLOW = "toy_paint.tres", "tank_paint.tres", "glow.tres"
# Mesh name -> material. Everything else is painted.
MATERIALS = {
    "Brick": "brick.tres", "Steel": "steel.tres", "Water": "water.tres", "Ice": "ice.tres", "Tree": "forest.tres",
    "Glow": GLOW, "Ground": "ground.tres", "Floor": "ground.tres", "Wood": "wood.tres", "Brass": "steel.tres",
    "Burst": "burst.tres", "Plates": "burst.tres", "Outline": "burst.tres", "Stand": "burst.tres", "Bubble": "protection.tres",
    "Sky": "burst.tres", "Planks": "wood.tres",
}
NO_SHADOW = {"Water", "Ice", "Glow", "Ground", "Floor", "Burst", "Plates", "Outline", "Stand", "Bubble", "Frost", "Star", "Sky", "Planks", "Scenery", "HangingA", "HangingB"}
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


def animation(length, tracks, loop=False):
    """Sub-resources with one animation. `tracks`: property path -> {time: value as Godot text}."""
    lines = ['\n[sub_resource type="Animation" id="animation"]', 'resource_name = "play"', "length = %s" % length]
    if loop:
        lines.append("loop_mode = 1")
    for i, (path, keys) in enumerate(tracks.items()):
        head = "tracks/%d/" % i
        lines += [head + 'type = "value"', head + "imported = false", head + "enabled = true", head + 'path = NodePath("%s")' % path,
                  head + "interp = 1", head + "loop_wrap = true", head + "keys = {",
                  '"times": PackedFloat32Array(%s),' % ", ".join("%g" % t for t in keys),
                  '"transitions": PackedFloat32Array(%s),' % ", ".join("1" for _ in keys),
                  '"update": 0,', '"values": [%s]' % ", ".join(keys.values()), "}"]
    return lines + ['\n[sub_resource type="AnimationLibrary" id="library"]', "_data = {", '&"play": SubResource("animation")', "}"]


def write_scene(model, meshes, motion=None, in_physics=False, box=None, extra=(), resources=(), hidden=(), places=(), paint=PAINT):
    """`motion`: result of `animation`, played at once. `in_physics`: it moves nodes, which must happen in physics ticks.
    `extra`: lines with more nodes, `resources`: lines with what they need, `hidden`: names of meshes that start hidden,
    `places`: names of meshes with their Transform3D, `paint`: material of the meshes that are not in MATERIALS."""
    used = sorted({MATERIALS.get(name, paint) for name in meshes})
    lines = ["[gd_scene format=3]\n", '[ext_resource type="PackedScene" path="%s" id="model"]' % resource_path(model)]
    lines += ['[ext_resource type="Material" path="res://game/assets/materials/%s" id="%s"]' % (m, m.split(".")[0]) for m in used]
    lines += resources
    lines += motion or []
    title = "".join(word.capitalize() for word in model.stem.split("_"))
    lines.append('\n[node name="%s" instance=ExtResource("model")]' % title)
    for index, name in enumerate(meshes):
        lines.append('\n[node name="%s" parent="." index="%d"]' % (name, index))
        if name in dict(places):
            lines.append("transform = " + dict(places)[name])
        lines.append('material_override = ExtResource("%s")' % MATERIALS.get(name, paint).split(".")[0])
        if name in hidden:
            lines.append("visible = false")
        if name in NO_SHADOW:
            lines.append("cast_shadow = 0")
        if box and name == "Burst":
            # The shader moves the pieces far from their places in the mesh.
            lines.append("custom_aabb = AABB(%g, 0, %g, %g, %g, %g)" % (-box[0], -box[0], 2 * box[0], box[1], 2 * box[0]))
            lines.append("instance_shader_parameters/progress = 0.0")
    if motion:
        lines += ['\n[node name="AnimationPlayer" type="AnimationPlayer" parent="."]', 'libraries = {\n&"": SubResource("library")\n}',
                  'autoplay = &"play"'] + (["callback_mode_process = 0"] if in_physics else [])
    lines += extra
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


def write_effects(folder):
    folder.mkdir(parents=True, exist_ok=True)

    def write(name, meshes, *scene):
        path = folder / (name + ".glb")
        write_glb(path, meshes)
        write_import(path, MODEL_IMPORT)
        write_scene(path, meshes, *scene)
        report(name, meshes)

    for name, (make, seconds, reach, height) in effects.ALL.items():
        play = animation(seconds, {"Burst:instance_shader_parameters/progress": {0: "0.0", seconds: "1.0"}})
        write(name, make(), play, False, (reach, height))
    turn = {t * 4 / 4: "Vector3(0, %g, 0)" % (t * math.tau / 4) for t in range(5)}
    write("protection", effects.protection(), animation(4, {"Plates:rotation": turn}, True), True)
    write("frozen", effects.frozen())
    write("stopped", effects.stopped(), animation(0.8, {"Burst:instance_shader_parameters/progress": {0: "0.0", 0.8: "1.0"}}, True), False, (0.5, 0.8))


def bonus_motion():
    """The figure swings and floats, its two meshes together. It never turns edge-on."""
    steps, seconds = 16, 2.4
    wave = lambda k: math.sin(k * math.tau / steps)
    turn = {seconds * k / steps: "Vector3(0, %.4f, 0)" % (0.38 * wave(k)) for k in range(steps + 1)}
    rise = {seconds * k / steps: "Vector3(0, %.4f, 0)" % (0.045 * wave(2 * k)) for k in range(steps + 1)}
    return animation(seconds, {"%s:%s" % (n, p): keys for n in ("Body", "Outline") for p, keys in (("rotation", turn), ("position", rise))}, True)


def write_beside_the_field(folder):
    """The tray of the reserve, the board of a player with its star, the places of both boards, and the board of the base."""
    def write(name, meshes, **options):
        path = folder / (name + ".glb")
        write_glb(path, meshes)
        write_import(path, MODEL_IMPORT)
        write_scene(path, meshes, **options)
        report(name, meshes)

    marker = lambda name, parent, transform: '\n[node name="%s" type="Marker3D" parent="%s"]\ntransform = %s' % (name, parent, transform)
    group = lambda name: '\n[node name="%s" type="Node3D" parent="."]' % name
    write("reserve", reserve.tray(), extra=[group("Slots")] + [marker(name, "Slots", place) for name, place in reserve.slots()])
    write("player_board_star", reserve.star())
    write("base_board", reserve.base_board(), places=list(reserve.flag_places()))
    middle, top = reserve.WIDTH / 2, reserve.HEIGHT
    nodes = [marker("Tank", ".", reserve.tank_place())]
    # The outline has the color of the number and makes it bolder. It lies flat on the heart, readable from the camera.
    nodes.append('\n[node name="Lives" type="Label3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 0, 1, 0, -1, 0, %.6g, %.6g, %.6g)' % (
        middle, top + reserve.OUT_TOP + 0.01, reserve.LIVES_Z - 0.07))
    nodes.append('pixel_size = 0.01\nshaded = true\nmodulate = Color(1, 0.97, 0.9, 1)\noutline_modulate = Color(1, 0.97, 0.9, 1)\ntext = "3"\nfont_size = 84\noutline_size = 8')
    nodes.append(group("Stars"))
    for index, place in enumerate(reserve.star_places()):
        nodes.append('\n[node name="Star%d" parent="Stars" instance=ExtResource("star")]' % (index + 1))
        nodes.append("transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %.6g, %.6g, %.6g)" % place)
    star = '[ext_resource type="PackedScene" path="%s" id="star"]' % resource_path(folder / "player_board_star.tscn")
    write("player_board", reserve.player_board(), extra=nodes, resources=[star], hidden={"Out"})
    places = [marker(name, ".", place) for name, place in reserve.board_places()]
    (folder / "player_boards.tscn").write_text("\n".join(["[gd_scene format=3]", '\n[node name="PlayerBoards" type="Node3D"]'] + places) + "\n")


def write_ceremony(folder):
    """The set, the fireworks and the confetti, and the scene that puts them together and moves them."""
    folder.mkdir(parents=True, exist_ok=True)

    def write(name, meshes, **options):
        path = folder / (name + ".glb")
        write_glb(path, meshes)
        write_import(path, MODEL_IMPORT)
        write_scene(path, meshes, **options)
        report(name, meshes)

    write("ceremony_set", ceremony.set_meshes(), places=ceremony.set_places(), hidden={"Draw", "Solo"})
    for name, (make, reach, height) in ceremony.EFFECTS.items():
        write(name, make(), box=(reach, height))
    (folder / "ceremony.tscn").write_text(ceremony.scene(resource_path(folder)))


def report(name, meshes):
    print("%-24s %5d triangles" % (name, sum(len(m.triangles) for m in meshes.values())))


def main():
    models, environment = ASSETS / "models", ASSETS / "environment"
    models.mkdir(parents=True, exist_ok=True)
    environment.mkdir(parents=True, exist_ok=True)
    for name, make in {**tanks.ALL, **scenery.ALL}.items():
        meshes = make()
        path = (environment if name in ("ground", "stand") else models) / (name + ".glb")
        write_glb(path, meshes)
        write_import(path, MODEL_IMPORT)
        write_scene(path, meshes, paint=TANK_PAINT if name in tanks.ALL else PAINT)
        report(name, meshes)
    for name, make in bonuses.ALL.items():
        meshes, path = make(), models / (name + ".glb")
        write_glb(path, meshes)
        write_import(path, MODEL_IMPORT)
        write_scene(path, meshes, bonus_motion(), True)
        report(name, meshes)
    write_beside_the_field(environment)
    write_effects(ASSETS / "vfx")
    write_ceremony(ASSETS / "ceremony")
    write_wood(environment / "wood.png")
    interface.write(ASSETS / "ui", resource_path, write_import)
    for path in icon.write(ASSETS / "ui"):
        write_import(path, TEXTURE_IMPORT)


if __name__ == "__main__":
    main()
