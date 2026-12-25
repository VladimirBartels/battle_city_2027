# Roadmap

- [x] **0. Preparation**: agents, rules, architecture, style samples
- [x] **1. Skeleton**: Godot 4.8, empty project, test runner. Done when the project opens, a sample test passes and a deliberately broken one fails
- [x] **2. Playable prototype** with simple shapes: map, movement, shooting, destruction, base
- [x] **3. Full loop**
  - [x] 4 enemy types, waves, lives, victory and defeat
  - [x] bonuses and score
- [x] **4. Graphics** in style A (diorama)
  - [x] tanks, terrain, base, environment
  - [x] effects and bonus models
  - [x] interface
- [x] **5. Sound and music**: first working version, to be tuned after longer play
- [ ] **6. Polish**
  - [x] main menu, volume, pause
  - [ ] balance after longer play
  - [x] macOS build: `tools/build_macos.sh`, ad-hoc signature only
- [x] **7. Beside the field**
  - Right: 20 small models of the enemy tanks, each disappears when its tank is destroyed
  - Left: a board for each player with the tank, lives and rank
  - Above: a tag with the score of each player
- [x] **8. Campaign of 10 stages**
  - 10 original stages with growing difficulty, the present one is the first; every stage has its own list of 20 enemies
  - After a victory: outcome with "Next stage", a short "Stage N" screen, the next battle. Score, lives and stars are kept
  - After a defeat, by lives or by the base, the game starts again from the first stage, with 3 lives and no points. There is no choice of a stage and no saved progress
  - After the last stage: a final screen with the total score
- [x] **9. Required changes**, wanted by the user after playing the campaign
  - Music of its own for the victory of the whole game, after the last stage
  - A hit by an enemy costs the player's tank a star instead of the tank. Only a tank without stars is destroyed
  - All enemies in one range of grays, from light to dark. The types then have to differ clearly in shape, also in the small enemy reserve, and the damage of the armored tank needs a sign other than its color
  - Enemies react to bonuses: an enemy that happens to drive over a bonus takes it. Enemies never drive to a bonus on purpose, not even to a near one (decided by the user)
    - The effects are in the section "Bonuses taken by enemies" of `GAME_DESIGN.md`
- [ ] **10. Second player, played by the computer**
  - Choice in the menu: "1 player" or "With computer". A second human can be added there later
  - The partner has a tank of another color, 3 lives and a score of its own. It protects the base, hunts enemies, takes bonuses and avoids shooting at the player and the base
  - Up to 6 enemies on the field at once instead of 4
  - A bullet that hits an ally does no harm but stops the ally for a short time
  - Defeat when the base is destroyed or both have no lives left. If only the human is out, the partner goes on alone
- [ ] **Later**: second human player, visual theme D (realistic)

## Optional
Wanted by the user, without a date or a fixed order. Each one is decided separately before it starts.

- [ ] **iOS version**: touch controls, safe areas, icon, export preset. Needs Xcode and the iOS export templates
- [ ] **Test on an iPhone**: speed, heat and battery, sound, readability on the small screen, touch controls. Needs the iOS version. A free Apple account is enough for the user's own device
- [ ] **App Store for macOS and iOS**: needs a paid Apple Developer account, a public name of its own (open question 1), signing and sandbox, store texts and pictures, privacy details, and a check of Apple's rules. For iOS the test on an iPhone comes first
- [ ] **Network game**: two players on different devices. The simulation is a good base: it is deterministic, uses integers and takes only commands. To decide: same network or internet, a server or a direct connection, what happens on a delay or a lost connection. Comes after the second player

Assets for stages 4 and 5 can be created in parallel with stage 3. The developer connects them to the game as a separate task after stage 3.

## Open questions
1. Public name: Battle City is someone else's trademark. A release, especially on the App Store, needs a name of its own; until then this is a working title.
2. Repository license: there is none yet, so all rights stay with the author.
