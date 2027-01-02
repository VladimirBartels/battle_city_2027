"""Interface of the diorama theme: the Godot theme, its pictures and the title. Written by build.py.

A touch target needs 44 points, which is 94 units of the canvas on the smallest iPhone (375 points for 800 units).
Buttons are therefore larger than the wooden block they show, see TOUCH_*. The focus ring fits into that margin.

Pictures are SVG and are imported as DPITexture: Godot draws them again for every window size, so they stay sharp.
"""
import math

INK = "#4A2E1F"  # text, focus ring
CARD = "#F6E9D2"
CARD_SHADE = "#DFC8A0"
WOOD, WOOD_SIDE, WOOD_LIGHT = "#9A6A42", "#6E4527", "#B98A57"
BLOCK, BLOCK_LIGHT, BLOCK_SIDE = "#EBCB97", "#F7DDB0", "#B98A57"
AMBER, AMBER_LIGHT, AMBER_SIDE = "#F2B632", "#FFCB57", "#B0720F"
# Middle, light and dark tone of every player's tank. A new entry gives a new picture `icon_player_<number>.svg`.
PLAYERS = {1: ("#F0A21E", "#FFC64A", "#B86F0C"), 2: ("#4650B4", "#737CD6", "#2B317C")}
RUBBER, RUBBER_LIGHT = "#2F2F35", "#55555E"
GROOVE = "#C9A97C"
OFF, OFF_TEXT = "#E6D6BA", "#6B5441"
FLAG, FLAG_SIDE = "#2F6DB5", "#1F4C82"

# Ring and pointers around a focused button, outside of its rectangle.
RING_OUT, POINTER_OUT = 10, 42
BUTTON_HEIGHT, PLAY_HEIGHT = 73, 87  # as drawn
TOUCH_BUTTON, TOUCH_ICON, TOUCH_SLIDER = 11, 13, 94  # invisible margins, height
# Touch controls, as large as TouchLayout makes them at most. Of the cross: the width of its arms.
STICK, CROSS, ARM = 200, 250, 90
HOLLOW = "#553219"  # behind a sunken block
DISH = "#D3BA93"
# Around a shape in its own color. Without it Godot mixes black from the empty pixels into the edge.
HALO = ' opacity="0.04"'
# From the edge of a slider to its visible track.
TRACK_INSET = 36

SVG_IMPORT = """[remap]

importer="svg"
type="DPITexture"
uid="%s"

[deps]

source_file="%s"

[params]

base_scale=1.0
"""


def svg(width, height, *parts):
    return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n%s\n</svg>\n' % (
        width, height, width, height, "\n".join(parts))


def rect(x, y, w, h, r, fill, extra=""):
    return '<rect x="%g" y="%g" width="%g" height="%g" rx="%g" fill="%s"%s/>' % (x, y, w, h, r, fill, extra)


def circle(x, y, r, fill, extra=""):
    return '<circle cx="%g" cy="%g" r="%g" fill="%s"%s/>' % (x, y, r, fill, extra)


# --- Pictures ---

def window():
    """A framed board with a paper card in it, for nine-patch: the corners of 64 do not stretch."""
    size, pad = 176, 8
    board = size - 2 * pad
    parts = [rect(pad - k, pad + 6 - k, board + 2 * k, board - 6 + 2 * k, 30 + k, INK, ' fill-opacity="0.07"') for k in (8, 6, 4, 2)]
    parts += [rect(pad, pad + 8, board, board - 8, 30, WOOD_SIDE), rect(pad, pad, board, board - 10, 30, WOOD_LIGHT),
              rect(pad, pad + 3, board, board - 13, 29, WOOD), rect(pad + 18, pad + 18, board - 36, board - 46, 16, CARD_SHADE),
              rect(pad + 18, pad + 22, board - 36, board - 50, 15, CARD)]
    for x in (pad + 15, size - pad - 15):
        for y in (pad + 15, size - pad - 25):
            parts += [circle(x, y + 1, 5, WOOD_SIDE), circle(x, y, 4, BLOCK)]
    return svg(size, size, *parts)


def focus(button_height):
    """Ring with a gap around a button and a wooden pointer on each side, for nine-patch.

    A button of another height stretches the pointers a little, that is why their tips are blunt.
    """
    width, height = 2 * POINTER_OUT + 64, 2 * RING_OUT + button_height
    middle = height / 2
    ring = '<rect x="%g" y="%g" width="%g" height="%g" rx="25" fill="none" stroke="%s" stroke-width="6"/>' % (
        POINTER_OUT - 7, 3, 78, height - 6, INK)
    parts = [ring]
    for side in (1, -1):
        x = lambda v: v if side > 0 else width - v
        parts.append('<path d="M%g %g L%g %g V%g L%g %g Z" fill="%s" stroke="%s" stroke-width="5" stroke-linejoin="round"/>' % (
            x(5), middle - 21, x(27), middle - 4, middle + 4, x(5), middle + 21, AMBER, INK))
    return svg(width, height, *parts)


def knob(state):
    """Handle of a slider. All states have the same size. The selected one gets a ring and arrows to both sides."""
    width, height = 96, TOUCH_SLIDER
    x, y = width / 2, height / 2
    if state == "disabled":
        return svg(width, height, circle(x, y, 17, GROOVE), circle(x, y, 13, OFF))
    if state == "normal":
        return svg(width, height, circle(x, y + 2, 18, WOOD_SIDE), circle(x, y - 1, 18, WOOD_SIDE), circle(x, y - 1, 15, BLOCK), circle(x, y - 1, 5, WOOD))
    parts = [circle(x, y, 24, INK), circle(x, y, 18.5, CARD), circle(x, y, 15.5, AMBER), circle(x, y, 5, INK)]
    for side in (1, -1):
        arrow = "M%g %g L%g %g L%g %g Z" % (x + side * 31, y - 12, x + side * 42, y, x + side * 31, y + 12)
        for edge, line in ((CARD, 11), (INK, 5)):
            parts.insert(0 if edge == CARD else len(parts), '<path d="%s" fill="%s" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (
                arrow, AMBER, edge, line))
    return svg(width, height, *parts)


def track(fill, edge):
    """Slider track for nine-patch. Its ends are inset, so that the handle covers them at 0 and at 10."""
    return svg(2 * TRACK_INSET + 24, 18, rect(TRACK_INSET, 0, 24, 18, 9, edge), rect(TRACK_INSET + 3, 3, 18, 12, 6, fill))


def filled(edge):
    """Filled part of the track. Its right end is square and stays under the handle."""
    x = TRACK_INSET
    return svg(x + 12, 18, '<path d="M%g 0H%gA9 9 0 0 0 %g 18H%gZ" fill="%s"/>' % (x + 12, x + 9, x + 9, x + 12, edge),
               '<path d="M%g 3H%gA6 6 0 0 0 %g 15H%gZ" fill="%s"/>' % (x + 12, x + 9, x + 9, x + 12, AMBER))


def tick():
    return svg(4, 10, rect(0, 0, 4, 10, 2, WOOD))


def pause():
    """White: the theme colors it."""
    return svg(32, 32, rect(5, 3, 8, 26, 3, "#FFFFFF"), rect(19, 3, 8, 26, 3, "#FFFFFF"))


def life():
    """Heart for a life that was earned, on a golden burst with a light and a dark edge: it stands out from any ground."""
    shape = "M48 86C20 64 8 50 8 32C8 18 18 9 30 9C38 9 45 13 48 20C51 13 58 9 66 9C78 9 88 18 88 32C88 50 76 64 48 86Z"
    heart = lambda color, width: '<path d="%s" transform="translate(22 22) scale(0.84)" fill="%s" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (
        shape, color, color, width)
    points = [(62 + r * math.sin(k * math.pi / 12), 62 + r * math.cos(k * math.pi / 12)) for k in range(24) for r in ((54, 43)[k % 2],)]
    burst = "M" + "L".join("%.1f %.1f" % p for p in points) + "Z"
    star = lambda color, width: '<path d="%s" fill="%s" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (burst, color, color, width)
    return svg(124, 124, star(INK, 14), star("#FFFFFF", 6), star("#FFC61F", 0), heart("#FFFFFF", 12), heart("#E8232E", 0),
               '<ellipse cx="46" cy="45" rx="7.5" ry="6" fill="#FF8A8F" transform="rotate(-35 46 45)"/>')


def base_flag():
    """Flag of the base for a life of it. Darkened by the window, it is a lost one, so the outline alone must be clear."""
    cloth = "M14 9H66L55 24L66 39H14Z"
    edge = lambda color, width: ' stroke="%s" stroke-width="%g" stroke-linejoin="round"' % (color, width)
    return svg(72, 64, '<path d="%s" fill="%s"%s/>' % (cloth, INK, edge(INK, 8)), rect(5, 2, 12, 60, 6, INK),
               '<path d="%s" fill="%s"%s/>' % (cloth, FLAG, edge(FLAG, 1)), rect(8, 5, 6, 54, 3, CARD),
               '<path d="M36 12L48 24L36 36L24 24Z" fill="%s"/>' % AMBER_LIGHT, '<path d="M36 17L43 24L36 31L29 24Z" fill="%s"/>' % CARD)


def tank(middle, light, dark):
    """Small tank from the side and above, its gun to the right. The proportions are those of tank_player_0."""
    width, height, scale = 56, 48, 47
    turn, tilt = math.radians(24), math.radians(42)
    parts = []

    def spot(forward, up, near):
        """Meters from the center of the tank to the picture. `near`: toward the viewer."""
        x = forward * math.cos(turn) + near * math.sin(turn)
        depth = near * math.cos(turn) - forward * math.sin(turn)
        return 27.7 + scale * x, 29 + scale * (depth * math.sin(tilt) - up * math.cos(tilt))

    def face(points, fill, round_off=1.2):
        # The line in the same color rounds the corners.
        text = " ".join("%.1f,%.1f" % spot(*p) for p in points)
        parts.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (text, fill, fill, round_off))

    def block(f0, f1, u0, u1, n0, n1, end, side, top, lean=0.0):
        """Box with its three visible faces. `lean`: how much the upper side is smaller."""
        a, b, c, d = f0 + lean, f1 - lean, n0 + lean, n1 - lean
        face([(f0, u0, n0), (f0, u0, n1), (a, u1, d), (a, u1, c)], end)
        face([(f0, u0, n1), (f1, u0, n1), (b, u1, d), (a, u1, d)], side)
        face([(a, u1, c), (b, u1, c), (b, u1, d), (a, u1, d)], top)

    def track(n0, n1):
        side = [(f, u, n1) for f, u in ((-0.41, 0.09), (-0.33, 0), (0.33, 0), (0.41, 0.09), (0.41, 0.17), (0.33, 0.25), (-0.33, 0.25), (-0.41, 0.17))]
        face([(-0.33, 0, n0), (-0.33, 0, n1), (-0.41, 0.09, n1), (-0.41, 0.17, n1), (-0.33, 0.25, n1), (-0.33, 0.25, n0), (-0.41, 0.17, n0), (-0.41, 0.09, n0)], RUBBER)
        face([(-0.33, 0.25, n0), (0.33, 0.25, n0), (0.41, 0.17, n0), (0.41, 0.17, n1), (0.33, 0.25, n1), (-0.33, 0.25, n1)], RUBBER_LIGHT)
        face(side, RUBBER)

    track(-0.43, -0.23)
    block(-0.37, 0.37, 0.08, 0.3, -0.25, 0.25, dark, middle, light, 0.02)
    track(0.23, 0.43)
    for forward in (-0.28, 0.0, 0.28):
        x, y = spot(forward, 0.125, 0.43)
        parts.append('<ellipse cx="%.1f" cy="%.1f" rx="4.1" ry="3.7" fill="%s"/>' % (x, y, middle))
    block(-0.22, 0.2, 0.26, 0.3, 0.22, 0.44, dark, middle, light)
    x0, y0 = spot(0.1, 0.4, 0)
    x1, y1 = spot(0.56, 0.4, 0)
    parts.append('<path d="M%.1f %.1fL%.1f %.1f" stroke="%s" stroke-width="5" stroke-linecap="round"/>' % (x0, y0, x1, y1, dark))
    x2, y2 = spot(0.48, 0.4, 0)
    parts.append('<path d="M%.1f %.1fL%.1f %.1f" stroke="%s" stroke-width="6" stroke-linecap="round"/>' % (x2, y2, x1, y1, RUBBER))
    block(-0.25, 0.13, 0.3, 0.47, -0.18, 0.18, dark, middle, light, 0.03)
    x, y = spot(-0.05, 0.48, 0)
    parts.append('<ellipse cx="%.1f" cy="%.1f" rx="4.6" ry="3.2" fill="%s"/>' % (x, y, middle))
    return svg(width, height, *parts)


# Center lines of the letters: capital height 96, small letters 60, baseline at 0. Path and width.
# The T counts as narrower than it is, so that the next letter moves under its arm.
# The e is a little taller and has its bar as a third value, thinner and less deep than the other strokes. Otherwise
# the strokes and the side under them fill its eye and its mouth.
LETTERS = {
    "D": ("M0 0V-96H20a48 48 0 0 1 0 96Z", 68),
    "T": ("M0-96H64M32-96V0", 56),
    "a": ("M60-30a30 30 0 1 0-60 0a30 30 0 1 0 60 0M60-60V0", 60),
    "e": ("M64-32C63-52 51-65 33-65C13-65 0-50 0-31C0-11 13 2 33 2C40 2 46 1 51-1", 64, "M4-27H65"),
    "k": ("M0-96V0M42-60L2-24M17-37L46 0", 46),
    "n": ("M0-60V0M0-32a28 28 0 0 1 56 0V0", 56),
    "s": ("M47-50C42-57 34-60 25-60C11-60 3-54 3-45C3-34 14-32 25-30C37-28 49-26 49-15C49-5 39 0 25 0C15 0 6-3 0-11", 49),
}
STROKE = 21
BAR_THINNER, BAR_DEPTH = 8, 5


def lettering(text, x, y, scale, spacing, space=0, tilt=()):
    """Places of the letters: a path, its transform and the thin bar, if any. Returns them with the end of the line."""
    places = []
    for index, letter in enumerate(text):
        if letter == " ":
            x += space
            continue
        path, width, *bar = LETTERS[letter]
        angle = tilt[index % len(tilt)] if tilt else 0
        places.append((path, (x, y, angle, scale), bar))
        x += (width + STROKE) * scale + spacing
    return places, x


def strokes(places, color, width, dx=0, dy=0, bar_width=None, bar_dy=None):
    """All letters in one color. A thin bar can have its own width and shift."""
    line = '<path transform="translate(%g %g) rotate(%g) scale(%g)"%s d="%s"/>'
    lines = ['<g fill="none" stroke="%s" stroke-width="%g" stroke-linecap="round" stroke-linejoin="round">' % (color, width)]
    for path, (x, y, angle, scale), bar in places:
        for thin in bar:
            thin_width = ' stroke-width="%g"' % (width - BAR_THINNER if bar_width is None else bar_width)
            lines.append(line % (x + dx, y + (dy if bar_dy is None else bar_dy), angle, scale, thin_width, thin))
        lines.append(line % (x + dx, y + dy, angle, scale, "", path))
    return "\n".join(lines + ["</g>"])


def title():
    """Rounded wooden letters with a thick side, and the swallowtail flag of our base with its diamond."""
    name, end = lettering("Desk Tanks", 28, 124, 1.0, 10, 34, (-2, 1.5, -1, 1.5, 0, 1, -1.5, 1, -1, 2))
    depth = 9
    parts = [strokes(name, INK, STROKE + 15, dy=dy) for dy in (0, depth / 2, depth)]
    parts += [strokes(name, AMBER_SIDE, STROKE, dy=dy, bar_dy=min(dy, BAR_DEPTH)) for dy in range(depth, 0, -2)]
    parts += [strokes(name, AMBER, STROKE), strokes(name, AMBER_LIGHT, 6, -2, -4, bar_width=5)]
    pole, top, wide, high = end + 12, 22, 138, 84
    flag = "M%g %gH%gL%g %gL%g %gH%gZ" % (pole, top, pole + wide, pole + wide - 28, top + high / 2, pole + wide, top + high, pole)
    diamond = lambda size: "M%g %gl%g %gl%g %gl%g %gZ" % (pole + 60, top + high / 2 - size, size, size, -size, size, -size, -size)
    outline = ' stroke="%s" stroke-width="%g" stroke-linejoin="round"'
    parts += [rect(pole - 11, 5, 22, 146, 11, INK),
              '<path d="%s" transform="translate(0 6)" fill="%s"%s/>' % (flag, INK, outline % (INK, 15)),
              '<path d="%s" fill="%s"%s/>' % (flag, INK, outline % (INK, 15)),
              '<path d="%s" transform="translate(0 6)" fill="%s"%s/>' % (flag, FLAG_SIDE, outline % (FLAG_SIDE, 4)),
              '<path d="%s" fill="%s"%s/>' % (flag, FLAG, outline % (FLAG, 4)),
              '<path d="%s" fill="%s"%s/>' % (diamond(27), AMBER_LIGHT, outline % (AMBER_LIGHT, 4)),
              '<path d="%s" fill="%s"%s/>' % (diamond(14), CARD, outline % (CARD, 4)),
              rect(pole - 5, 11, 10, 134, 5, BLOCK), circle(pole, 14, 11, INK), circle(pole, 14, 6, AMBER)]
    return svg(round(pole + wide + 12), 156, *parts)


# --- Touch controls ---

def polygon(points, fill, round_off, extra=""):
    """The line in the same color rounds the corners."""
    return '<path d="M%sZ" fill="%s" stroke="%s" stroke-width="%g" stroke-linejoin="round"%s/>' % (
        "L".join("%.4g %.4g" % p for p in points), fill, fill, round_off, extra)


def turned(points, quarters, x=0.0, y=0.0):
    """Turns points that look up clockwise around the origin, then moves them. Quarters are values of `Direction`."""
    for _ in range(quarters):
        points = [(-b, a) for a, b in points]
    return [(a + x, b + y) for a, b in points]


def ring(x, y, outer, inner, fill, extra=""):
    circles = "".join("M%g %ga%g %g 0 1 0 %g 0a%g %g 0 1 0 %g 0Z" % (x - r, y, r, r, 2 * r, r, r, -2 * r) for r in (outer, inner))
    return '<path d="%s" fill="%s" fill-rule="evenodd"%s/>' % (circles, fill, extra)


def disc(x, y, radius, fill, light, side, depth):
    """Round block, seen a little from the front: `y` is the center of its upper side."""
    return [circle(x, y + depth * k / 4, radius, side) for k in (4, 2)] + [circle(x, y, radius, light), circle(x, y + 2, radius - 2, fill)]


def stick_plate(held):
    """Dish with a mark for every direction. Without a thumb it is pale. With one the dish lets the field through."""
    middle, outer, inner = STICK / 2, STICK / 2 - 4, STICK / 2 - 17
    rim, light, side, mark = (WOOD, WOOD_LIGHT, WOOD_SIDE, CARD) if held else (BLOCK, BLOCK_LIGHT, BLOCK_SIDE, WOOD)
    parts = [ring(middle, middle, outer + 4, inner, side, HALO), circle(middle, middle, inner + 1, WOOD_SIDE if held else DISH, ' fill-opacity="0.6"' if held else "")]
    parts += [ring(middle, middle + 3, outer, inner, side), ring(middle, middle - 2, outer, inner, light), ring(middle, middle, outer - 1, inner, rim)]
    parts += [polygon(turned([(-10, -63), (0, -73), (10, -63)], quarters, middle, middle), mark, 4) for quarters in range(4)]
    return svg(STICK, STICK, *parts)


def stick_knob(held):
    size = STICK / 2
    middle, depth = size / 2, 4 if held else 8
    top = middle - 3 if held else middle - 5
    fill, light, side = (AMBER, AMBER_LIGHT, AMBER_SIDE) if held else (BLOCK, BLOCK_LIGHT, BLOCK_SIDE)
    # A hollow for the thumb: its upper edge is in the shade, its lower one in the light.
    return svg(size, size, circle(middle, top + depth / 2, 43 + depth / 2 + 2, side, HALO), *disc(middle, top, 43, fill, light, side, depth), circle(middle, top, 25, side, ' fill-opacity="0.55"'),
               circle(middle, top + 3, 24, light), circle(middle, top + 2, 23.5, fill))


def cross_board():
    middle, arm = CROSS / 2, ARM / 2
    def shape(inset, dy, fill, round_off=14, extra=""):
        a, b = arm - inset, middle - inset
        corners = [(-a, -a), (-a, -b), (a, -b)]
        return polygon([p for quarters in range(4) for p in turned(corners, quarters, middle, middle + dy)], fill, round_off, extra)
    return svg(CROSS, CROSS, shape(11, 0, WOOD_SIDE, 22, HALO), shape(11, 4, WOOD_SIDE), shape(11, -4, WOOD_LIGHT), shape(11, -2, WOOD), shape(15, -1, HOLLOW))


def cross_arrow(quarters, pressed):
    """Block for one arm of the cross, up to its center. The picture is not turned: the light always comes from above."""
    middle, arm = CROSS / 2, ARM / 2
    left, top = [(-arm, -middle), (0, -arm), (-arm, 0), (-middle, -arm)][quarters]
    width, height = (ARM, middle) if quarters % 2 == 0 else (middle, ARM)
    outline = [(-30, -112), (30, -112), (30, -43), (0, -13), (-30, -43)]
    shape = lambda dy, fill: polygon(turned(outline, quarters, -left, dy - top), fill, 8)
    sign = polygon(turned([(-15, -68), (0, -87), (15, -68)], quarters, -left, (1 if pressed else -5) - top), INK, 7)
    if pressed:
        return svg(width, height, shape(1, AMBER_SIDE), shape(2, AMBER), sign)
    return svg(width, height, shape(2, BLOCK_SIDE), shape(-1, BLOCK_SIDE), shape(-5, BLOCK_LIGHT), shape(-3.5, BLOCK), sign)


def fire(pressed):
    """A shell in front of the flash of its shot. Pressed the flash reaches the edge, so that it shows around the thumb."""
    middle = STICK / 2
    parts = [circle(middle, middle, 100, WOOD_SIDE, HALO), circle(middle, middle + 3, 96, WOOD_SIDE), circle(middle, middle - 2, 96, WOOD_LIGHT), circle(middle, middle, 95, WOOD),
             circle(middle, middle, 84, HOLLOW)]
    top = middle + 4 if pressed else middle - 8
    parts += disc(middle, top, 78, AMBER, AMBER_LIGHT, AMBER_SIDE, 1 if pressed else 13)
    rays = (75, 50) if pressed else (56, 41)
    flash = [(middle + rays[k % 2] * math.sin(k * math.pi / 12), top - rays[k % 2] * math.cos(k * math.pi / 12)) for k in range(24)]
    parts.append(polygon(flash, CARD, 4))
    body = "M-15 31V-8C-15 -24 -7 -34 0 -40C7 -34 15 -24 15 -8V31Z"
    parts += ['<g transform="translate(%g %g) rotate(35)">' % (middle, top + 2),
              '<path d="%s" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/>' % (body, AMBER, INK),
              '<path d="M-15 -8C-15 -24 -7 -34 0 -40C7 -34 15 -24 15 -8Z" fill="%s"/>' % INK, rect(-15, 14, 30, 6, 0, INK), "</g>"]
    return svg(STICK, STICK, *parts)


PICTURES = {
    "window": window, "focus": lambda: focus(BUTTON_HEIGHT), "focus_play": lambda: focus(PLAY_HEIGHT),
    "slider_knob": lambda: knob("normal"), "slider_knob_selected": lambda: knob("selected"),
    "slider_knob_disabled": lambda: knob("disabled"), "slider_tick": tick,
    "slider_track": lambda: track(WOOD, WOOD_SIDE), "slider_filled": lambda: filled(WOOD_SIDE), "slider_filled_selected": lambda: filled(INK),
    "icon_pause": pause, "icon_life": life, "icon_base_flag": base_flag, "title": title,
    **{"icon_player_%d" % number: (lambda tones=tones: tank(*tones)) for number, tones in PLAYERS.items()},
    **{name + end: (lambda make=make, pressed=pressed: make(pressed)) for end, pressed in (("", False), ("_pressed", True)) for name, make in {
        "touch_stick": stick_plate, "touch_knob": stick_knob, "touch_fire": fire,
        **{"touch_arrow_" + side: (lambda state, quarters=quarters: cross_arrow(quarters, state))
           for quarters, side in enumerate(("up", "right", "down", "left"))}}.items()},
    "touch_cross": cross_board,
}


# --- Theme ---

def color(value, alpha=1.0):
    return "Color(%s, %g)" % (", ".join("%.4g" % (int(value[i:i + 2], 16) / 255) for i in (1, 3, 5)), alpha)


def sides(name, values):
    return {name % side: value for side, value in zip(("left", "top", "right", "bottom"), values)}


def flat(fill, radius, margins, border=(0, 0, 0, 0), edge=INK, expand=(0, 0, 0, 0), alpha=1.0, **extra):
    corners = {"corner_radius_" + c: radius for c in ("top_left", "top_right", "bottom_right", "bottom_left")}
    return "StyleBoxFlat", {
        **sides("content_margin_%s", margins), "bg_color": color(fill, alpha), **sides("border_width_%s", border),
        "border_color": color(edge), **corners, "corner_detail": 10, **sides("expand_margin_%s", expand), **extra}


def nine_patch(picture, margins, content, expand):
    return "StyleBoxTexture", {
        **sides("content_margin_%s", content), "texture": 'ExtResource("%s")' % picture,
        **sides("texture_margin_%s", margins), **sides("expand_margin_%s", expand)}


def block(fill, light, side, radius, across, up, touch, touch_across=0):
    """States of a wooden block. The height never changes: hover lifts the block, pressing sinks it into the board."""
    def state(color, above, below, border, edge, lift=0):
        across_all = across + touch_across
        return flat(color, radius, (across_all, up + above + touch, across_all, up + below + touch), border, edge,
                    (-touch_across, lift - touch, -touch_across, -touch))
    return {
        "normal": state(fill, 0, 8, (0, 0, 0, 8), side),
        "hover": state(light, -3, 11, (0, 0, 0, 11), side, 3),
        "pressed": state(fill, 7, 1, (0, 7, 0, 0), side),
        "disabled": state(OFF, 4, 4, (2, 2, 2, 2), GROOVE),
    }


def button_colors(prefix="font", off=OFF_TEXT):
    names = {"font": ("font_color",), "icon": ("icon_normal_color",)}[prefix]
    names += tuple("%s_%s_color" % (prefix, state) for state in ("hover", "pressed", "hover_pressed", "focus"))
    return {**{name: color(INK) for name in names}, prefix + "_disabled_color": color(off)}


def styles():
    """Type -> (base type, style boxes, other items by kind)."""
    label = lambda size, **more: {"font_sizes": {"font_size": size}, "colors": {"font_color": color(INK)}, **more}
    ring = flat(INK, 24, (0, 0, 0, 0), (6, 6, 6, 6), INK, (RING_OUT - TOUCH_ICON,) * 4, draw_center="false")
    pointer, out = POINTER_OUT, RING_OUT
    around = lambda picture, high: nine_patch(picture, (pointer + 28, out + high // 2 - 4) * 2, (0, 0, 0, 0), (pointer, out - TOUCH_BUTTON) * 2)
    bar = lambda picture, right: nine_patch(picture, (TRACK_INSET + 9, 8, right, 8), (0, 9, 0, 9), (0, 0, 0, 0))
    outlined = {"font_color": color(AMBER), "font_outline_color": color(INK)}
    return {
        "Button": (None, {**block(BLOCK, BLOCK_LIGHT, BLOCK_SIDE, 18, 32, 9, TOUCH_BUTTON), "focus": around("focus", BUTTON_HEIGHT)},
                   {"font_sizes": {"font_size": 34}, "colors": {**button_colors(), **button_colors("icon")},
                    "constants": {"h_separation": 12}, "fonts": {"font": "bold"}}),
        "PlayButton": ("Button", {**block(AMBER, AMBER_LIGHT, AMBER_SIDE, 18, 48, 9, TOUCH_BUTTON), "focus": around("focus_play", PLAY_HEIGHT)},
                       {"font_sizes": {"font_size": 44}}),
        "IconButton": ("Button", {**block(BLOCK, BLOCK_LIGHT, BLOCK_SIDE, 16, 18, 14, TOUCH_ICON, TOUCH_ICON), "focus": ring}, {}),
        "HSlider": (None, {"slider": bar("slider_track", TRACK_INSET + 9), "grabber_area": bar("slider_filled", 1),
                           "grabber_area_highlight": bar("slider_filled_selected", 1)},
                    {"icons": {"grabber": "slider_knob", "grabber_highlight": "slider_knob_selected",
                               "grabber_disabled": "slider_knob_disabled", "tick": "slider_tick"},
                     "constants": {"center_grabber": 0, "grabber_offset": 0, "tick_offset": 0}}),
        "Label": (None, {}, label(30)),
        "TitleLabel": ("Label", {}, {"font_sizes": {"font_size": 88}, "colors": outlined,
                                     "constants": {"outline_size": 20}, "fonts": {"font": "bold"}}),
        "HeadingLabel": ("Label", {}, label(56, fonts={"font": "bold"})),
        "HudLabel": ("Label", {"normal": flat(CARD, 14, (18, 4, 18, 8), (3, 3, 3, 6), WOOD)}, label(32, fonts={"font": "bold"})),
        "ScoreTag": ("PanelContainer", {"panel": flat(CARD, 14, (16, 2, 18, 7), (3, 3, 3, 6), WOOD)}, {}),
        "ScoreLabel": ("Label", {}, label(36, fonts={"font": "bold"})),
        "PanelContainer": (None, {"panel": nine_patch("window", (64,) * 4, (64, 38, 64, 48), (8, 8, 8, 8))}, {}),
        "NoticePanel": ("PanelContainer", {"panel": flat(CARD, 14, (22, 6, 22, 10), (3, 3, 3, 6), WOOD)}, {}),
        "Backdrop": ("Panel", {"panel": flat(INK, 0, (0, 0, 0, 0), alpha=0.35)}, {}),
    }


def theme(folder_path):
    boxes, items = [], {}
    for kind, (base, styleboxes, others) in styles().items():
        if base:
            items["%s/base_type" % kind] = '&"%s"' % base
        for state, (box, properties) in styleboxes.items():
            name = "%s_%s" % (kind, state)
            boxes.append('[sub_resource type="%s" id="%s"]\n%s\n' % (
                box, name, "\n".join("%s = %s" % (key, value) for key, value in properties.items())))
            items["%s/styles/%s" % (kind, state)] = 'SubResource("%s")' % name
        for group, values in others.items():
            for key, value in values.items():
                if group == "icons":
                    value = 'ExtResource("%s")' % value
                elif group == "fonts":
                    value = 'SubResource("%s")' % value
                items["%s/%s/%s" % (kind, group, key)] = value
    used = [name for name in PICTURES if name != "title" and not name.startswith(("icon_", "touch_"))]
    pictures = ['[ext_resource type="DPITexture" path="%s/%s.svg" id="%s"]' % (folder_path, name, name) for name in used]
    # Without a base font this is the built-in font of Godot, made bolder.
    font = '[sub_resource type="FontVariation" id="bold"]\nvariation_embolden = 0.6\n'
    return "\n".join(['[gd_resource type="Theme" format=3]\n', *pictures, "", font, *boxes, "[resource]",
                      "default_font_size = 30", *("%s = %s" % item for item in sorted(items.items()))]) + "\n"


def write(folder, resource_path, write_import):
    folder.mkdir(parents=True, exist_ok=True)
    for name, make in PICTURES.items():
        path = folder / (name + ".svg")
        path.write_text(make())
        write_import(path, SVG_IMPORT)
    (folder / "diorama_ui.tres").write_text(theme(resource_path(folder)))
