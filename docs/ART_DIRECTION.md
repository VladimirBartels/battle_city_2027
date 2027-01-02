# Art direction

**Status: style A, "Diorama", is approved for the first version.** Reference: `docs/style-concepts/index.html#A`, screenshots `A-diorama.jpg` and `A-diorama-close.jpg`.

The user also liked style D (realistic), and it remains a possible second visual theme. That is why `view` takes models and materials from a visual theme rather than from hard-coded paths. We are not making the second theme now. Style C and neon are not used.

The model set in `game/assets/themes/diorama/` is approved by the user. It is the active theme of the game, with its bonuses and all its effects. Only the text with points still comes from the placeholder theme. To regenerate the models, run `python3 tools/art/build.py`, then `tools/godot.sh --headless --path . --import`.

## Look
A tabletop toy model of a battlefield: wooden stand, rounded shapes, matte materials, warm daylight, soft shadows.

## Readability
- The whole field is visible at once. The camera is fixed and looks down at an angle.
- Tanks, bonuses and bullets stand out on any terrain. Objects do not get lost behind walls.
- Enemy types differ in silhouette. Their grays only support it.

## Palette
| Element | Colors |
|---|---|
| Player 1 | amber `#F2B632`, `#D99A1E` |
| Player 2 | indigo `#3D45A0`, `#303786`, matte, deeper than the flag, water and ice |
| Basic enemy | `#F0F2F4`, `#AEB5BB` |
| Fast enemy | `#ABB1B8`, `#7A8188` |
| Rapid-fire enemy | `#6A6F75`, `#474B50` |
| Armored enemy | `#3A3D42`, `#282A2E`, marks and torn edges `#C3C9CE`, tracks `#A0A7AE` on `#5B6067` |
| Enemy that took stars, steps 1 to 3 | light red `#EC5A62`, medium red `#B0132C`, dark red `#6A0B1F`, on tanks used by nothing else |
| Brick | `#D96A45`, `#CF5F3D`, `#E07A52`, `#C95538` |
| Steel | `#AEBBC6`, `#D5DEE5` |
| Ground | `#D6B482`, `#DFC093` |
| Stand | `#9A6A42` |
| Forest | `#7FAE4D`, `#6B9D45`, `#93BD58` |
| Water, ice | `#3FB3D6`, `#DFF4FB` |
| Bonus: stands, outlines, pickup, flashing enemies | petrol `#0D4F5E` with ivory `#EDEBE3`, used by nothing else |
| Protection | green `#1FB84A` with white: the ring, and the helmet bonus in `#2FA850`, `#1C7A38`. More saturated and less yellow than the forest |
| Sign of a tank stopped by its partner | white `#FFFFFF` with a violet rim `#4B2A86`, the violet is used by nothing else |

All enemies are neutral, slightly cool grays, from light to dark in the order of danger. Nothing on them has another color, so that the player's tank stands out at once. Red means an enemy improved by stars. The reds are cooler than brick, which is orange. The armored tank keeps its paint when it is hit. Exact colors live in `game/assets/materials/` and `tools/art/`.

## Shapes
- A brick tile is made of separate bricks and breaks along the logical grid: 4 × 4 cells per tile. The 2 × 4 layout in the reference does not suit the game.
- Tank: tracks, hull, turret, barrel. The player's level is visible in the shape.
- The tanks of both players have the same shapes, only the paint differs. `PLAYER_PAINT` in `tools/art/tanks.py` holds it, the models of the second player are `tank_player2_0` to `tank_player2_3`.
- Player levels: 0 short gun, 1 longer gun with a muzzle brake, 2 twin guns, 3 one heavy cannon and a ram plate.
- Enemies: the ground around and between the parts tells them apart as much as the parts do.
  - Basic: a plain light box between two dark tracks as long as itself.
  - Fast: an arrow. A long pointed nose with nothing beside it, short tracks at the rear, a wing across them.
  - Rapid-fire: a fork. A short wide rear and two long guns far apart, with open ground between them.
  - Armored: a full dark square with light marks. Plates hide the tracks.
- Hits on the armored tank take parts away. Its tracks are lighter than its hull, so that each one shows as a striped band once its plates are gone. 1: the plates of the right side. 2: those of the left side and of the turret. 3: the front half of the right track, a corner of the hull and the roof of the turret, which leaves a hole with a torn light rim.
- Tracks run while a tank drives, as on a real one: forwards along the top, backwards on the ground. The cleats go all the way around, under the tank as well, so none appears or vanishes, and a lug on the outer side of each shows the motion under fenders and plates too. Wheels stand still.
  - `track_shift`, an instance uniform of every material on a tank, is the distance driven forwards in tiles. At 0 the tank looks right standing. `tracks.gdshaderinc` moves the cleats: `tank_paint.gdshader`, `enemy_rank.gdshader` and `overlay.gdshader` include it, and a new material for tanks has to do the same.
  - The picture repeats after exactly 0.2 tile, `TRACK_PERIOD` in `tools/art/tanks.py`, for all tanks. It must not be smaller: the fast enemy drives 0.0625 tile per frame, a third of it. Near half of it the tracks would flicker, beyond that they would seem to run backwards. One tile, where `TankTracks` begins again, must stay a multiple of it.
- The base is marked with our own flag, a blue swallowtail with a diamond, not an eagle.
- All models, emblems and fonts are original.

## Bonuses and effects
- An enemy that took a star keeps its model and gets the material `enemy_rank_1.tres`, `enemy_rank_2.tres` or `enemy_rank_3.tres` instead of `tank_paint.tres`. It colors only the paint, in the same red for all four types: tracks, gun tips, light marks and torn edges stay gray. The models carry the mark for paint in their UV, written by `finish_enemy` in `tools/art/tanks.py`. Flashing and ice are an overlay on top and work as on gray.
- The petrol and ivory pair means "bonus". The user chose it over pink, which is not used in the game.
- Protection is green everywhere: four plates with a white upper edge circle the tank inside a thin bubble, for players and enemies alike, and the helmet bonus has the same color. The color is in three places: `PROTECTION` in `tools/art/effects.py`, `HELMET` in `tools/art/bonuses.py` and `protection.tres` for the bubble.
- The six bonuses stand on a common round base, are recognizable by silhouette and swing gently.
- An enemy that carries a bonus flashes in the bonus colors, at most 3 changes per second. A frozen enemy turns blue and grows ice.
- A tank stopped by its partner has a white swirl turning over its turret, `game/assets/vfx/stopped.tscn`, for as long as it cannot move or shoot. Its tracks, the end of its gun and its color stay visible. No other sign is a spiral or lies over the turret.
- Effects are solid shapes that shrink instead of fading. Each one is a single mesh moved by a shader, without particle systems.
- A new life is a red heart on a golden burst with a large "+1" (`life_popup.tscn`): it pops up, stands, then rises and shrinks, in 1.1 s.
- Effect colors are corrected for the exposure of the environment. If the exposure changes, update `EXPOSURE` in `tools/art/effects.py` and rebuild.

## Beside the field
Made by `tools/art/reserve.py`. Both sides are wooden boards on the table with shallow recesses, lower than the stand, so that they belong to the toy and stay in the background. They mirror each other beside the upper half of the field, which stays in the center of the picture.

- Enemy reserve, right: a tray with 20 sand-colored recesses. The models are the enemy tanks at 0.53 of their size, all pointing away from the camera: that way the nose of the fast tank and the two guns of the rapid-fire one are clearest. Empty recesses need no other mark.
- Player boards, left, one per player, two as long as the tray: the tank, the rank as gold stars in three dark hollows, and the number of lives on a red heart. A player without lives has dark planks nailed across the place of the tank and a gray heart with 0. Nothing on the board depends on the color of the tank.
- Board of the base, left, under the players: the flag of the base, small, for every life it has. A lost one falls over, shrinks and leaves a dark empty place. The window "Base destroyed" repeats the row with `icon_base_flag.svg`, a lost life as a pale shadow of it.

## Interface
The theme is `game/assets/ui/diorama_ui.tres`. It and its SVG pictures are generated by `tools/art/interface.py`, which `tools/art/build.py` runs.

- Everything is part of the toy: a window is a framed board with a paper card in it, a button is a wooden block that sinks when pressed, battle numbers are small tags. The colors come from the stand, the ground, the player (main action, filled slider) and the flag (only in the title). Text is dark brown `#4A2E1F` on light surfaces, with a contrast of at least 4.5:1.
- The selected button has a dark ring with a gap around it and a pointer on each side, the selected slider a ring and arrows around its handle. Shape shows the selection, not only color. Nothing else in the interface uses rings or pointers. A slider under the mouse looks the same as a selected one, because Godot has one style for both.
- A button is larger than the block it shows: the invisible margin makes it 94 units high, 44 points on the smallest iPhone. Put buttons and sliders under each other without spacing. A window needs its side margins of 64 for the pointers. "Settings" and "Quit" in the main menu share a row, 60 units apart, so that the pointer between them stays clear of the other button.
- Type variations: `TitleLabel`, `HeadingLabel`, `HudLabel`, `PlayButton`, `IconButton`, `ScoreTag` with `ScoreLabel`, `NoticePanel`, and `Backdrop` for a `Panel` that dims the battlefield behind a window.
- The score of every player is a `ScoreTag` in the strip above the field, all of them centered together: a small tank in the color of the player, `icon_player_1.svg` or `icon_player_2.svg`, then the number, right-aligned in a `ScoreLabel` with room for six digits. The strip is narrow: the tag is 59 units high, starts 5 units below the edge and must not get higher. The tones of the pictures are in `PLAYERS` in the generator, one entry per player.
- The touch controls (`touch_*.svg`) are blocks in wooden sockets that sink under the finger. Whatever is held turns amber, over a larger area than the thumb covers: the arrows reach to the center of the cross, the flash on the fire button grows to its edge. Fire is amber at rest too, with a shell in front of a flash, the main action. The stick without a thumb is pale, in the tones of the ground. Under the thumb its dish is dark and lets the field through. The four marks in it are fixed, they do not point at anything selected. The pictures are as large as `TouchLayout` makes the controls at most: change `STICK`, `CROSS` and `ARM` in the generator with it.
- The font is the built-in one of Godot. Text is at least 30 units high, 15 pixels in the smallest window.
- `title.svg` is the title "Desk Tanks" with our own lettering: rounded painted letters and the swallowtail flag of the base with its diamond. To change it, edit `title()` and `LETTERS` in the generator. `LETTERS` holds only the letters of the name.

## Ceremony
`game/assets/ceremony/ceremony.tscn`, made by `tools/art/ceremony.py`, which `tools/art/build.py` runs. Whoever wins the last stage gets ten seconds in a toy theater in the evening: a stage of painted wood, an arch with bulbs, hanging stars, fireworks, and the winner on a podium.

- The boards behind the tanks are light, cream and pale blue, so that both players stand out. The sky is dark for the fireworks. Petrol, protection green and violet do not appear.
- The scene has its own light and camera. The camera uses `field_camera.gd`, so a certain part of the scene is visible in every window. If the two constants there change, change `HALF_HEIGHT` and `HALF_WIDTH` in the generator too. `Interface/Frame` keeps the same shape: a point in it always lies over the same place of the scene.
- Fireworks, paper and bulbs are meshes with `burst.gdshader`. Their `progress` comes from the animation, so everything stops and skips together.
- The bursts follow the sounds of `tools/audio/ceremony.py`: 4.0, 5.2, 6.4, 7.4, the salvo at 8.5, then four small ones in four places at 8.7, 8.9, 9.1 and 9.3 s. `ROCKETS` in the generator holds the times and places. Whoever changes one side changes the other.
- The two buttons stand beside each other, an exception to the rule above, because the height belongs to the podium. The 100 units between them leave room for the pointers. Up and down move between them as well as left and right.

Contract for the code, all names are unique in the scene:

| Node | Meaning |
|---|---|
| `%Timeline` | `AnimationPlayer` with `ranked` (first and second place), `draw` (both on the first), `solo` (one tank), 10 s each, and the loop `calm` for afterwards. To skip: `seek(10.0, true)`, then `play("calm")`. Nothing plays by itself |
| `%First`, `%Second` | Places for a tank model in `ranked`, in `solo` only `%First`. The model is added with its own transform left as it is |
| `%FirstLeft`, `%FirstRight` | The same in `draw`, player 1 on the left |
| `%Caption` | The sign above |
| `%FirstName`, `%FirstScore`, and so on for every place | Name and score in front of the place |
| `%Buttons`, `%PlayAgain`, `%MainMenu` | Hidden until 10.0 s |

The animations show and hide the places, the signs and the buttons, and move the places. The code sets only the texts and the models. A name has to be fitted with `ShortName.fit` and one of the name labels, whose text has the usual size: the result also fits into the caption.

## Application icon
`game/assets/ui/app_icon.png` (macOS shape on a transparent canvas) and `app_icon_full.png` (full opaque square for iOS) show the player's tank as a chunky toy on one tile of the stand, against the blue of the flag. `tools/art/icon.py` models and renders them in plain Python. It is part of `tools/art/build.py` and also runs alone, in about a minute.

## Budget (preliminary, to be refined by measuring on an iPhone)
- One directional light with a shadow.
- Up to 3,000 triangles per tank, repeated elements through MultiMesh.
