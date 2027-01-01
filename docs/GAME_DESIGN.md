# Game rules

Status of each value: **C** confirmed by the sources we found, **K** known from the classic game but not yet confirmed by a source, **O** our own value, tuned by playtesting.

## The game
One player alone or with a partner played by the computer, two players at one computer, or two on different computers; original maps, the full loop: start, battle, victory or defeat, score, replay. No map editor.

## Field
- 13 × 13 tiles (C). The map is defined in half-tile steps and brick is stored in quarter-tile steps: a tile is 4 × 4 cells (K).
- A tank takes up one tile and moves in four directions. On a turn, the coordinate across the new direction snaps to the nearest half tile (K). If both half tiles are equally close, the one behind the previous movement is chosen. If the chosen position is blocked, the other neighboring half tile is used, and if that is blocked too, the tank turns without snapping (O).
- A normal bullet removes a strip of brick 1 cell deep and 4 cells wide, centered on the line of fire. A bullet from a 3-star tank removes a strip 2 cells deep (K). The strip starts at the first layer the bullet touched.
- Enemies appear in the top row, columns 0, 6 and 12. The base is in the bottom row, column 6. Player 1 starts in column 4, and the place for player 2 is column 8 (K). Columns are counted from zero.

| Terrain | Tank | Bullet | Status |
|---|---|---|---|
| Brick | blocked | destroys part of it | K |
| Steel | blocked | only a 3-star tank destroys it | C |
| Water | blocked | flies over | K |
| Forest | passes, hidden | flies through | K |
| Ice | passes, slides | flies over | K |
| Base | blocked, both intact and destroyed | stops, an intact base is destroyed | K, destroyed state O |

Sliding (O): if the center of the tank is on ice and the player releases the direction, the tank keeps moving straight for a set distance. A new movement command interrupts the slide at once, and so do an obstacle and leaving the ice.

## Goal
- Destroy 20 enemy tanks and protect the base (C).
- The base is destroyed by any bullet, including the player's own (K). In the classic game that is a defeat; here the base has 3 lives, see "Campaign". When no player has a life left, nobody defends the base and it is destroyed as well. Defeat: the base has no life left.
- The base is surrounded by a brick wall half a tile thick (K).
- If the last enemy is destroyed in the same tick as the base or the player's last tank, the stage is not won (O).

## Enemies
- Four types (C): basic, fast, rapid-fire, armored (names and roles K). The armored tank takes 4 hits (K). In the classic game it changes color with them (C); here it loses its plates, because color shows something else.
- All enemies are gray, from light to dark in the order of danger: basic, fast, rapid-fire, armored (O, decided by the user). Red means an improved enemy, see "Bonuses taken by enemies".
- Points per type: 100, 200, 300, 400 (K).
- What sets the types apart: fast moves faster, rapid-fire has a fast bullet, armored takes more hits (K). All other values are the same as for the basic tank (O).
- The stage lists its 20 enemies in order of appearance. They use the three spawn points in turn, with a set interval between them (O).
- Behavior (O): an enemy drives straight and picks a new direction when it is blocked and from time to time at half-tile borders. In front of brick, the base or a player's tank it stays for a while and shoots. The choice is random with a preference for heading towards the base. It shoots at random intervals. The same seed always gives the same battle.
- Up to 4 enemies on the field at once in a single-player game, three spawn points at the top (K).
- Tanks number 3, 8, 13 and 18 flash, and hitting one creates a bonus (decided by the user; in the classic game three do: 4, 11 and 18). In the classic game an old bonus disappears as soon as the next flashing tank appears (C); here it stays for 3 more seconds (decided by the user), see "Bonuses".

## Shooting and collisions
- A tank can have one bullet in flight, a player with the second star can have two (K, second bullet C).
- Opposing bullets of the player and an enemy destroy each other (K). The whole path within a tick is checked, not only the end point.
- Against brick a bullet is 4 cells wide, the same as the strip it removes: any leftover brick that blocks a tank can always be shot away. Against steel, the base, tanks and other bullets it is 2 cells wide, centered on the line of fire (O).
- A bullet stops at the first layer where it touches something. Everything it touches in that layer is hit: brick is removed, the base is destroyed, steel holds unless the tank has 3 stars (O).
- A bullet appears in the middle of the tank's front edge and its path is checked from that edge, so a wall right in front of the tank is never skipped (O).
- While a tank's first bullet is in flight, the second one can follow only after a short pause, so that they read as two separate shots. Without a bullet in flight there is no pause, so a star never makes shooting slower (O).
- The bullet limit is checked at the moment of the shot. If a bullet is destroyed in this tick, the next shot is possible from the next tick (O).
- Enemy bullets do not harm enemies (K), but stop at them (O).
- Tanks cannot pass through each other (K).
- If a spawn point is occupied, the enemy waits or appears at the next free one (O).
- Tick order: commands and turns, tank movement, creating shots, bullet movement, hits, spawning, checking the outcome. A shot uses the tank's position and direction after the turn and movement, and a new bullet moves in the same tick (O).

Clarifications made during implementation (all O):
- If a tank is not aligned to the grid, its bullet removes every brick cell it touches, that is, a strip 5 cells wide.
- Depth 2 applies only to brick, and only if brick is touched in the first layer. Steel is removed in whole half tiles.
- Hits are applied after all bullets of the tick have moved: two bullets that touch the same brick in one tick both stop.
- Bullets of the player and an enemy destroy each other on any contact, not only head-on. Bullets of the same side fly through each other.
- A slide starts in the tick when the direction is released. The edge of the ice counts as ice.
- On a 180° turn with both half tiles equally close, the smaller coordinate is used.
- All tanks turn first, then move in list order.
- The first enemy arrives in the first tick. If the field was full for longer than the interval, a replacement arrives as soon as an enemy is destroyed.
- If all spawn points are occupied, the enemy waits. The turn continues from the point that was used.
- Protection also applies to the player's first tank in a battle. A new enemy can act and be hit at once.
- A bullet that touches two tanks at the same distance damages both.
- A bullet of a destroyed tank keeps flying and does not count towards the limit of the player's new tank.
- A bullet of one player stops at the other player's tank, see "Second player".

## Bonuses
Picking one up gives 500 points (C).

| Bonus | Effect | Status |
|---|---|---|
| Star | 1: fast bullets, 2: two bullets at once, 3: pierces steel | C |
| Grenade | destroys all enemies on the field | C |
| Clock | temporarily stops the enemies | C |
| Shovel | temporarily reinforces the base walls with steel | C, form of protection K |
| Tank | extra life | C |
| Helmet | temporary invulnerability | K |

Duration of the clock, shovel and helmet: O.

Details (all O):
- The first hit on a flashing tank creates the bonus, even if the tank survives, and the tank stops flashing. A flashing tank destroyed by a grenade leaves no bonus.
- The kind of bonus is random. The star comes in 25 of 120 cases, a quarter more often than one in six (decided by the user), each of the other five in 19 of 120. It appears at a random half-tile position where a tank fits and which a player can reach. The same seed gives the same bonuses.
- A bonus never appears on brick, only the way to it may lead through brick. It never overlaps another bonus.
- A bonus has no time limit of its own. When the next flashing tank arrives, the bonuses already on the field stay for 3 more seconds and then disappear (decided by the user). Until then they can be picked up as usual.
- A new bonus changes nothing about an old one: if the flashing tank is hit 1 second after its arrival, the old bonus stays for 2 more seconds beside the new one (decided by the user). So several bonuses can be on the field together.
- A bonus created in the same tick as a flashing tank arrives is not affected by this arrival. Two flashing tanks hit in the same tick bring one bonus together.
- A tank that touches several bonuses in one tick takes all of them.
- Players pick up a bonus by touching it with their tank, and so do enemies, see "Bonuses taken by enemies". If both touch it in the same tick, the player gets it.
- Star: a tank with 3 stars gets only the points.
- Grenade: enemies destroyed by it give no points.
- Clock: enemies neither move nor shoot, including those that arrive meanwhile. Bullets in flight keep going.
- Shovel: the wall around the base becomes intact steel. When the time is up, it becomes intact brick. Places taken by a tank at that moment are skipped, places under a bonus are not: a whole wall matters more, and the bonus can still be reached from its open half or by shooting the brick away. The wall blinks shortly before the end.
- Helmet: the same protection as after respawning, only longer.
- Picking up the same bonus again starts its time anew. Times do not add up.

### Bonuses taken by enemies
Wanted by the user, all O. The classic game has nothing of this.

- An enemy takes a bonus only by chance, when its way leads over it. Enemies never drive to a bonus on purpose and do not know where it is. A frozen enemy takes nothing.
- A new bonus never appears on a place that an enemy touches at that moment.
- An enemy gets no points, and nobody else does. The bonus is gone for the players.
- An enemy that has taken a star turns from gray to red, so that everyone sees that it is improved (decided by the user): light red at step 1, medium red at step 2, dark red at step 3. Its shape still shows its type. Its model in the reserve stays gray.

| Bonus | Effect for the enemies |
|---|---|
| Star | the rank of the enemy rises by one step for the rest of its life, with the same steps as for a player (decided by the user): 1 fast bullets, 2 two bullets at once, 3 bullets pierce steel. An enemy whose bullets are fast from the start begins at step 1. The rank is no armor: hits work as before |
| Grenade | every player's tank on the field takes one hit as if from a bullet: a star less, or destroyed without stars. Protection helps |
| Clock | the players' tanks stand still for a short time and cannot shoot. Bullets in flight keep going |
| Shovel | the wall around the base disappears for a time, brick or steel. Then it comes back as intact brick; places taken by a tank at that moment are skipped |
| Tank | the enemy destroyed last comes back: its model returns to its place in the reserve, and it arrives again after all others, without a rank and without flashing. Without a destroyed enemy nothing happens |
| Helmet | the enemy cannot be harmed for a short time |

- A grenade taken by a player does not destroy an enemy protected by a helmet, just as protection helps a player against the enemies' grenade.
- A shovel of one side ends the effect of the other side's shovel at once. The two clocks do not touch each other.
- These times are shorter than those for the players: the player must be able to survive a bonus that got away.
- One falling sound of its own tells the player that an enemy took the bonus. What it does is seen: the red color, the hit on the player's tank, the ice, the missing wall, the model back in the reserve, the ring of protection.

## Lives and score
- 3 lives at the start (K), 5 on Easy, 2 on Hard and Expert, see "Levels of difficulty". An extra one for every 20,000 points (at 20,000: C, again at 40,000, 60,000 and so on: O, decided by the user), for every 30,000 on Hard and every 40,000 on Expert (decided by the user). A sign with a red heart and "+1", larger and more colorful than the points, shows where it was earned, for a life from the tank bonus as well (O).
- Points for an enemy go to the player whose bullet destroyed it, even if that player's tank is already gone. Each player has their own score (O). It starts from zero in every game, and there is no saved record yet (O).
- An enemy bullet that hits the player's tank takes one star from it (O, chosen by the user; in the classic game the tank is destroyed at once). The tank stays where it is and goes on with what the lower star level can do; bullets in flight do not change. Every bullet counts, two in one tick take two stars. There is no protection after such a hit.
- A tank without stars is destroyed by a hit and takes a life with it. After a short delay the player reappears at their spawn point, or waits until it is free (O). The tank in play counts as one of the lives (O).
- A new tank starts without stars and gets brief protection (K).

## Campaign
All O unless marked.

- There are 30 stages in a fixed order. Every stage has a map and a list of 20 enemies of its own. The terrain and the mix of enemies get harder from stage to stage, the balance values stay the same during a game.
- A game has 10, 20 or 30 stages (decided by the user): the first ones of this order. The length is chosen in the settings, at first it is 20, and it is remembered between launches. It holds for all three ways to play and does not change during a game, also not with "New game" and "Play again". With a friend, the length of the one who creates the game counts for both, and the friend's own choice is not changed.
- A new game always starts at stage 1. There is no choice of a stage and no saved progress.
- Every stage opens with its name and the length of the game, "Stage 3 of 10", for 2 seconds. The map is visible behind it, the battle waits. The intro melody plays. While the window has no focus, this time stands still.
- After a victory the next stage follows. Every player keeps score, lives and the stars of the tank (K). Whoever waits for a new tank at that moment starts the next stage with a new tank without stars, the life is already lost. The points for extra lives are counted over the whole game, not per stage: a life already given is not given again.
- A new stage begins like any battle: new terrain, no bonus on the field, no effects running, tanks at their spawn points with the short protection.
- After the last enemy is destroyed, the battle goes on for 4 more seconds, with or without a bonus on the field (decided by the user). Everything still works during this time: bonuses, bullets in flight, also a bullet that hits the base. Then the stage is won.
- The base has 3 lives for the whole game (decided by the user). Nothing gives them back. When the base is destroyed and has lives left, a window says "Base destroyed", a short melody of its own plays (O), and the same stage starts again with its opening. Every player starts it with a tank as on stage 1: the lives of the level of difficulty and no stars, whatever they had before (decided by the user). The score goes back to what it was at the start of this stage (O).
- When the last player loses the last life, the base is destroyed in the same moment, because nobody is left to defend it (decided by the user). It costs one life of the base like any other loss, also when a bullet hits the base in the same tick. The window then adds "No tanks left to defend it".
- The game is over when the base is destroyed without a life left, and only then.
- The lives of the base are shown as small blue flags on a board to the left of the field, in its lower half, under the boards of the players.
- The number of the stage is shown during the battle, small, in the strip above the field at the left edge.
- After a defeat, the game is over. The next one starts at stage 1 with the lives of its level of difficulty, no points and no stars.
- After the victory on the last stage of the chosen length the game is won, and a ceremony takes the place of the outcome window (decided by the user).

### Ceremony
What it shows and says: decided by the user, the times and keys: O.

- It lasts 10 seconds: a podium, fireworks and a melody of its own. Picture and sound begin in the moment of the victory. The battlefield and the scores above it are gone meanwhile.
- The tank of the player with more points stands on the first place, the other one on the second. With equal points both stand on the first, player 1 on the left. A player alone stands there alone. The tanks look as they did at the end; whoever was out has a tank without stars.
- Every player's name and score stand in front of the tank, there is no sum of both. The caption says "You win!", "Computer wins!", with a friend "Anna wins!", with two players at one computer "Player 1 wins!" or "Player 2 wins!", "Draw!", and for a single player "Campaign complete!". With a friend everybody is "You" on the own computer. With the computer the human is "Player 1" on the sign in front of the tank, but the caption stays "You win!".
- Then "Play again", which is selected and starts at stage 1, and "Main menu" appear. They and `R` for a new game work half a second later, so that a late press to skip chooses nothing.
- `Enter`, `Space`, `Esc`, a click or a touch goes to the end at once. This counts only after the first second and with a new press, because the player may still be shooting. The fireworks fall silent, the melody goes on.
- While the window has no focus everything waits, as in the opening of a stage. With a friend it goes on.
- With a friend each of the two watches and skips the own ceremony. If one has chosen or left before that of the other is over, the other one sees nothing of it until then; whoever has chosen sees a sign that says so.

## Levels of difficulty
Decided by the user, the numbers of the partner on Easy: O.

| | Easy | Medium | Hard | Expert |
|---|---|---|---|---|
| Lives of every player at the start | 5 | 3 | 2 | 2 |
| Shortest time between two arrivals of enemies | 4.5 s | 3 s | 2 s | 1 s |
| Time between two shots of an enemy | 1.2 to 4.2 s | 0.75 to 2.75 s | 0.5 to 1.8 s | 0.33 to 1.2 s |
| How much an enemy prefers a way towards the base to another one | 4 to 3 | 4 to 3 | 6 to 3 | 8 to 3 |
| The same for a way through brick | 2 to 3 | 2 to 3 | 3 to 3 | 4 to 3 |
| Points for an extra life | 20,000 | 20,000 | 30,000 | 40,000 |
| Partner played by the computer | more active | normal | normal | normal |

- Medium is the balance without changes and the level at the first start of the game. Everything not in the table is the same on all levels: the stages, the lives of the base, the number, types and speed of the enemies, bonuses.
- On Easy the partner notices enemies earlier, shoots more often, defends itself against more bullets, goes farther for a bonus and covers one more row of the field. It stays a defender.
- The level is chosen in the settings (decided by the user) and remembered between launches. It holds for all three ways to play and does not change during a game, also not with "New game" and "Play again".
- With a friend, the level of the one who creates the game counts for both. The friend's own choice is not changed.
- The sign with the name of the stage shows the level as well.

## Beside the field
All O, the idea of a reserve is classic. The field stays in the center of the picture. Both sides belong to its upper half and mirror each other.

Player boards, on the left:
- One board for every player in the battle, one below the other from the top. With one player there is one board.
- A board shows the player's tank as it looks now, the number of lives and the rank: 0 to 3 stars, the star level of the tank.
- Lives are counted like in "Lives and score": the tank in play is one of them.
- While a player waits for a new tank, the board shows the tank without stars, because upgrades are lost. A player without lives left has a board that clearly looks out of the battle.

Scores, above the field:
- Every player has a score of their own, shown in a tag of its own: a small picture of the player's tank in its color and the number. The tags stand side by side in the order of the players, centered above the field.

Enemy reserve, on the right:
- Small models of all 20 enemies of the stage stand in a tray: 2 columns of 10, in order of arrival, row by row from the top (left, then right). Each model shows the type of its enemy.
- When an enemy is destroyed, by a bullet or a grenade, its own model disappears, wherever it stands in the order. The others stay in their places.
- An enemy that has arrived but still lives keeps its model. The models left are therefore always the enemies still to be destroyed, and the number "Enemies" is no longer shown.
- Which enemies flash is not shown in the reserve.

## Menu and pause
All O.

- The game starts in the main menu: the title, "1 player", "2 players", "With computer", "With a friend", "Settings", "Quit". "Settings" opens a window with the volume of sounds and of music, the level of difficulty and the length of a game, each with a slider, and with a button "Controls". This opens a window with the keys: Player 1 `W A S D` and `Space`, Player 2 arrows and right `Shift`, without a word about the kinds of game (decided by the user), and below them the keys for pause, sound and a new game. "Back" and `Esc` lead back to the settings. Behind the main menu stands the battlefield before the battle: the map without tanks, nothing moves in the battle. The menu theme plays.
- "1 player", "2 players" and "With computer" start a new game at once. The menu theme gives way to the intro of the stage.
- `Esc`, `P` or the pause button on the screen pause the battle, `Esc` or `P` again continue it. The pause window shows the number of the stage and has "Continue", "New game" and "Main menu".
- When the window loses focus, the battle is paused by itself. It never continues by itself: the player decides when.
- During a pause the battle stands completely still and its sounds wait. It goes on exactly where it stopped. Keys held when the pause began do not count afterwards until they are pressed again.
- The outcome window shows the number of the stage and the score, after a lost base with lives left the lives of the base instead of the score. After a victory it offers "Next stage", after a lost base with lives left "Play stage again", after a defeat "Play again", which starts at stage 1, and always "Main menu". Its buttons work after 1 second, and a key held since the battle does not press them: a player who is still shooting must not skip the result. For the same reason `Space`, the fire key, presses nothing in this window at any time (O); `Enter`, the mouse and a touch do. There is no pause after the outcome. After the last stage there is the ceremony instead, see "Campaign".
- `R` starts a new game after a defeat and after the last stage. It does nothing elsewhere: a slip during a battle must not cost the whole game.
- `M` switches all sound off and on everywhere. This is not remembered after the game is closed.
- Volumes go from 0 to 10, where 10 is the loudness of the files and 0 is silence. They work at once and are remembered between launches. "Sounds" covers the battle and the interface, "Music" the melodies.
- "New game" and "Main menu" lose the game in progress. In the pause window, after a victory followed by another stage and after a lost base with lives left they ask once: the first press changes the text to "Lose this game?", the second one confirms. For half a second after the question a press does nothing, so that a double click does not confirm. Selecting something else takes the question back.
- Every menu can be used with the mouse, with a touch, and with the keyboard alone: arrows or `W A S D`, `Enter` or `Space`, in the outcome window only `Enter`. The selected item is always clearly visible.
- "Quit" is not shown on iOS.
- The main menu shows the version of the game, small, in the lower right corner, for example "v0.2.0". It grows with every build that is given to others.
- For half a second after the main menu opens, a click or touch does nothing, so that an extra click on "Main menu" does not hit what lies under it.

## Our values
Tank and bullet speeds, spawn interval, respawn delay, pause between two shots, length of the protection after respawning, enemy behavior probabilities, slide distance and bonus durations: O. All of them live in `game/data/`.

## Second player
All O unless marked. The second player is the computer, called the partner here, a second human at the same computer, see "Two players at one computer", or a friend, see "Playing with a friend". Nothing in the battle but the source of the commands depends on who plays.

- The main menu starts a game with "1 player", "2 players" or "With computer". A new game after a defeat or from the pause window keeps this choice.
- The partner starts at the place for player 2. Its tank is indigo (decided by the user), with the same four star levels as the player's. It has as many lives as the player at the start, a score, stars and the extra life for points of its own. All rules for players hold for it as well.
- Up to 6 enemies are on the field at once instead of 4 (K). This does not change when one of the two is out.
- A bullet that hits an ally does no harm and takes no star. It stops, and the ally cannot move or shoot for 1 second (K, length O). Protection helps against it. A tank that is already stopped in this way is not stopped anew before the time is over. Bullets of the two fly through each other.
- A bonus belongs to the one who takes it: star, life and helmet to that tank only. Grenade, clock and shovel work for both.
- A player who is out presses the fire key to take a life from the partner, if the partner has at least 2 (decided by the user). This is possible 5 seconds after the last tank was lost. A small sign without a name counts these seconds down, "Take a life in 3", and then says "Fire to take a life" (text decided by the user). It stands at the bottom on the side of the player who is out: left for player 1, right for player 2 (decided by the user). With a friend everybody sees only the own sign. Nobody is asked. The player comes back after the usual delay, without stars. A computer that is out does not take a life from the human by itself (O). A short sound tells that a life was taken (O).
- If only one is out, the other goes on alone; a human who is out watches and can still pause or leave.
- Whoever is out when the stage is won comes back on the next stage with 1 life, without stars and with the score kept.
- The names of both stand beside their scores above the field (decided by the user): "Player 1" and "Computer", with two humans at one computer "Player 1" and "Player 2", with a friend the names of the tanks. The outcome window and the ceremony use the same names. A player alone has no name.

How the partner plays:
- It is a defender (decided by the user). Its place is the lower half of the field, around the base; attacking is the human's part. It takes a position between the base and the enemies, meets those that come near, and shoots from there at what gets into its line.
- It does not cross into the upper half to hunt. It leaves its half only for a short time to finish an enemy it is already fighting right at the border, or when the human is out of the battle; then it goes further, but returns as soon as an enemy threatens the base.
- If water or steel cuts its half in two (stage 10), it changes to the other side only when an enemy is there and the human is not near. It crosses the upper half without stopping and then stays on that side.
- It takes bonuses in its half that lie on its way or near it. A bonus that is nearer to the human is left to the human for 8 seconds; after that the partner may take it as well.
- It does not shoot when its bullet would hit the human or the base first, does not shoot away the wall around the base, and gets out of the way when it blocks the human.
- It is a helpful but not a perfect partner: it needs time to react, does not see tanks hidden in the forest, and knows nothing the human cannot see. The human should remain the more important player.
- Its choices come from the seed of the battle: the same seed and the same commands of the human give the same battle.

## Two players at one computer
Wanted by the user. All O unless marked. All rules of "Second player" hold, the limit of 6 enemies as well.

- "2 players" in the main menu starts it. Both share one keyboard, each has keys of their own (agreed with the user):

| | Drive | Fire |
|---|---|---|
| Player 1, yellow tank, starts left of the base | `W A S D` | `Space` |
| Player 2, indigo tank, starts right of the base | arrows | right `Shift`, or the key left of it (`/` on a US keyboard) |

- The keys are read by their place, so the language of the keyboard does not matter. The left `Shift` does nothing. `Enter` is not a fire key, because it presses the buttons in the windows.
- In all other games the one human at the computer can use the keys of both players: arrows or `W A S D` to drive, `Space`, right `Shift` or the key left of it to fire. So the window "Controls" is right for every kind of game.
- The names are "Player 1" and "Player 2", nobody is "You". They stand only above the field, not over the tanks (decided by the user). The keys are explained in the settings, see "Menu and pause", and nowhere else (decided by the user).
- Either of the two can take a life of the other, each with the own fire key only.
- Pause, sound and all windows are shared: whoever presses first decides. Pausing or losing the focus lets go of the keys of both.
- Some keyboards do not report many keys held at once. The game cannot change that. Gamepads may come later.

## Touch controls
For the iPhone. All O unless marked.

- The controls are shown only on a device with a touch screen, during a battle. A connected keyboard works as well.
- Steering is chosen in the settings and remembered (decided by the user): "Stick", the default, or "Cross".
  - Stick: it appears where the thumb touches the left half of the screen. The tank drives in one of the 4 directions, the one nearest to the thumb, and stands while the thumb is in the small middle. Near a diagonal the present direction is kept, so that it does not flicker. When the thumb goes further than the edge, the stick follows it.
  - Cross: 4 arrows in a fixed place at the bottom left. The thumb can slide from one arrow to the next without lifting.
- Fire: a large button at the bottom right. Holding it goes on shooting, like holding the fire key. A short tap always fires a shot. The area that reacts is larger than the picture.
- Driving and shooting work at the same time, each finger belongs to the control it touched first.
- The cross, the fire button and the stick at rest do not cover the field, the boards beside it or the pause button. Only the stick under the thumb may lie over the field. On an iPad there is less room, and the cross covers a small part of the lower left corner.
- A finger that is already on the controls when the battle begins counts at once. Nothing is fired by a tap before that.
- Whoever is out takes a life of the partner with the fire button, like with the fire key.
- "2 players" is not in the menu there, because it needs a keyboard (decided by the user). The window "Controls", which lists keys, is not offered either.
- When the app goes to the background, the battle is paused like after a loss of the focus.

## Playing with a friend
All O. Two humans on two computers, in the place of the partner played by the computer. The first version is only for testing with friends.

- "With a friend" in the main menu opens a window with "Create game" and "Join game" (decided by the user).
  - "Create game" shows a code of 4 characters to send to the friend and waits. The code uses only capital letters and digits that cannot be confused (no O and 0, no I and 1). "Copy" puts it on the clipboard, "Cancel" goes back.
  - "Join game" asks for the code. Small letters count as capital ones, spaces are ignored. A wrong or old code gives a clear message, and the window stays open.
  - A code is good for one game and for two players. The game starts by itself as soon as both are there.
- Both need the same version of the game. If the versions differ, both see a message that says so, and no game starts.
- Whoever created the game is player 1, the friend is player 2. All rules of "Second player" hold; the battle does not know that a human plays.
- Both computers calculate the same battle, only the commands are sent. Every command takes effect a short time after the key press, for both players alike, so that it can arrive in time. The game measures the connection before the start and chooses this time for the whole game: about 0.1 seconds on a good connection, at most about 0.3. On a slow connection both see a short note before the first stage. If a command is late all the same, both battles wait for it; after half a second a sign says so, and `Esc`, on a touch screen the pause button, then offers to leave the game.
- A window that opens by itself during a game with a friend (the friend's pause, a message, the question whether to leave) reacts only after 1 second, so that a player who is still shooting does not press its buttons.
- Pause: either of the two can pause and continue, always for both. Losing the window focus does not pause, it only releases the keys.
- "Next stage", "Play stage again", "Play again", "New game" and "Main menu": what one player chooses counts for both. Leaving ends the game for the friend as well, with a message.
- If the connection is lost, the battle stops, and after a few seconds without the friend a message leads back to the main menu. Going on with the computer in the friend's place may come later.
- The two battles are compared all the time. If they ever differ, the game stops with a message instead of going on with two different battles.
- Every player gives the own tank a name (decided by the user), in the window "With a friend", before creating or joining a game. It is remembered on this computer. Up to 12 characters: letters of any alphabet, digits, space, hyphen; anything else is left out. Letters without a picture are left out, and a name that is too wide for its place is shortened there. Chinese characters may appear as boxes, because the font does not have them. Without a name it is "Player 1" or "Player 2".
- Both computers show both names: beside the scores above the field, over the tanks during the opening of a stage, in the outcome window instead of "You" and "Friend", and in messages such as "Anna has left the game".
- No chat, no accounts. Only the names of the tanks, the commands and the code are sent, and only the own name is stored, on the own computer.

## Sources
- https://en.wikipedia.org/wiki/Battle_City
- https://www.strategywiki.org/wiki/Battle_City/Gameplay (search excerpts only: the site refuses automated reading)
- https://www.hardcoregaming101.net/tank-battalion-battle-city/
