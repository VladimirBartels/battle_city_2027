# Art direction

**Status: style A, "Diorama", is approved for the first version.** Reference: `docs/style-concepts/index.html#A`, screenshots `A-diorama.jpg` and `A-diorama-close.jpg`.

The user also liked style D (realistic), and it remains a possible second visual theme. That is why `view` takes models and materials from a visual theme rather than from hard-coded paths. We are not making the second theme now. Style C and neon are not used.

## Look
A tabletop toy model of a battlefield: wooden stand, rounded shapes, matte materials, warm daylight, soft shadows.

## Readability
- The whole field is visible at once. The camera is fixed and looks down at an angle.
- Tanks, bonuses and bullets stand out on any terrain. Objects do not get lost behind walls.
- Enemy types differ in silhouette, not only in color.

## Palette (starting point taken from the reference)
| Element | Colors |
|---|---|
| Player | `#F2B632`, `#D99A1E` |
| Basic enemy | `#C9D2D8`, `#9BA8B1` |
| Fast enemy | `#5FB7A5`, `#43907F` |
| Armored enemy | `#C4564B`, `#963C33` |
| Rapid-fire enemy | to be chosen, distinct from the others |
| Brick | `#D96A45`, `#CF5F3D`, `#E07A52`, `#C95538` |
| Steel | `#AEBBC6`, `#D5DEE5` |
| Ground | `#D6B482`, `#DFC093` |
| Stand | `#9A6A42` |
| Forest | `#7FAE4D`, `#6B9D45`, `#93BD58` |
| Water, ice | `#3FB3D6`, `#DFF4FB` |

The red armored enemy is close to the brick color: check the contrast from the game camera and change the color if needed.

## Shapes
- A brick tile is made of separate bricks and breaks along the logical grid: 4 × 4 cells per tile. The 2 × 4 layout in the reference does not suit the game.
- Tank: tracks, hull, turret, barrel. The player's level is visible in the shape.
- The base is marked with our own flag, not an eagle.
- All models, emblems and fonts are original.

## Budget (preliminary, to be refined by measuring on an iPhone)
- One directional light with a shadow.
- Up to 3,000 triangles per tank, repeated elements through MultiMesh.
