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
- [x] **6. Polish**
  - [x] main menu, volume, pause
  - Balance after longer play is now the final stage (decided by the user)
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
- [x] **10. Second player, played by the computer**
  - Choice in the menu: "1 player" or "With computer". A second human can be added there later
  - The partner has a tank of another color, 3 lives and a score of its own. It defends the base in the lower half of the field, takes bonuses there and avoids shooting at the player and the base
  - Up to 6 enemies on the field at once instead of 4
  - A bullet that hits an ally does no harm but stops the ally for a short time
  - Defeat when the base is destroyed or both have no lives left. If only the human is out, the partner goes on alone
- [x] **Extra life for every 20,000 points** instead of once per game, with the text "+1 life" on the field (decided by the user), done together with stage 10
- [x] **11. Network game over the internet** with someone the player knows (decided by the user): a remote human instead of the partner played by the computer. One player creates a game and gets an invitation code, the other one enters it. No search for strangers, no accounts, no ranking
  - Comes right after stage 10, before the levels of difficulty and iOS (decided by the user). The first version is only for testing with friends: as simple as possible, no public release
  - The simulation is a good base: it is deterministic, uses integers and takes only commands, so only commands have to be sent
  - To decide: how the two computers reach each other (direct connection, a small relay server, or a service such as Game Center) and what it costs; what happens on a delay, a pause or a lost connection, for example the computer takes over
  - The friends have Macs with M2 and M4 (told by the user), so Apple silicon to Apple silicon is enough for the first version. The app needs macOS 13 or later there. To give them the app without a block by macOS it needs a paid Apple Developer account for signing and notarization; the App Store itself is not needed. Without the account they would have to build the game from source
- [x] **Wishes after the first game with a friend** (it worked well on two Macs)
  - The number of the stage is visible during the battle, not only in the opening
  - The base has 3 lives for the whole game, which cannot be refilled. When it is destroyed, the present stage starts again, and every player gets back the score, lives and stars from the start of this stage. Without lives of the base left the game is over. They are shown as small flags to the left of the field, in its lower half. This replaces the rule that a destroyed base ends the game at once (all decided by the user)
  - A player who is out takes a spare life of the partner by pressing the fire key, if the partner has at least 2. Nobody is asked, and it holds for the computer and for a friend alike (decided by the user)
  - Sound for everyone separately in a game with a friend: works already, `M` acts only on the own computer. Nothing to do
- [x] **Small required changes**, moved here from the optional ones by the user
  - **Time after the last enemy**: the battle always goes on for 4 more seconds, with or without a bonus on the field (decided by the user)
  - **A more colorful sign for an extra life**: more striking than the text with points, with a heart
  - **Version of the game**: a version number that grows with every release and is shown in the main menu, so that friends can see whether they have the same one
- [x] **Ten more stages**, 11 to 20, so that the game is harder to win (wanted by the user). Original maps, harder than the present ones, checked and measured like stages 1 to 10. No saved progress and no "Continue" for now: the user decides after longer play
- [x] **12. Three levels of difficulty** (agreed with the user): chosen in the settings and remembered. Medium is the present balance
  - Easy: 5 lives at the start, enemies shoot less often and arrive more slowly, the partner is more active
  - Hard: 2 lives at the start, enemies shoot more often and arrive faster, the partner plays as on medium
  - In a game with a friend, the level of the one who creates the game counts for both (decided by the user)
- [x] **13. Ceremony and two sounds**
  - **A ceremony after the last stage** (wanted by the user): winning the whole game deserves more than a window with the score. It lasts about 10 seconds
    - Music: a new, more solemn melody instead of the present `mus_campaign_won`, as long as the ceremony
    - Picture: a festive scene with fireworks and a podium
    - Award (wanted by the user): the tank with the most points stands on the first place of the podium, with a caption that this tank has won. The scores are part of the scene, there is no separate window with them afterwards
    - The other tank stands on the second place. With equal points both stand on the first, with a caption for a draw. A player alone stands there alone, with a caption that only congratulates. The caption names the player: "You", "Computer" or the name of the friend's tank
    - "Play again" and "Main menu" appear in the scene when it is over, a key brings them earlier (agreed with the user)
  - **Two short sounds**, noticed on the way: one of its own for a lost base with lives left (now the melody of a defeat), and one for taking a life of the partner (now silent)
- [x] **14. Moving tracks and more stars** (wanted by the user)
  - The tracks of a tank visibly run while it drives, and stand still when it stands
  - The star appears 25% more often, the other five bonuses share the rest equally
  - Four enemies of a stage bring a bonus instead of three
- [x] **15. Thirty stages and the length of a game** (wanted by the user)
  - Ten more original stages, 21 to 30, harder than 11 to 20
  - The length of a game is chosen in the settings: 10, 20 or 30 stages, always the first ones. 20 is the default
  - In a game with a friend, the length of the one who creates the game counts for both, like the level of difficulty
- [x] **16. One way to lose** (wanted by the user after longer play)
  - When no player has a life left, the base is destroyed as well and loses one of its 3 lives, instead of the end of the game at once
  - After a lost base the stage starts again with tanks as on stage 1: the lives of the level of difficulty, no stars. This replaces the lives and stars from the start of the stage. The score still goes back to the start of the stage
  - The fire key no longer presses a button in the outcome window
- [x] **17. Two players at one computer** (wanted by the user)
  - "2 players" in the main menu. Player 1: `W A S D` and `Space`. Player 2: arrows and the right `Shift` or the key left of it (agreed with the user)
  - Names beside the scores above the field, also in a game with the computer: "Player 1" and "Computer"
  - The keys are listed in a window "Controls", opened from the settings. Whoever is alone at a computer can use those of both players
  - The sign for taking a life says only "Fire to take a life" and stands on the side of the player who is out
  - Gamepads are not part of it. They come next if keyboards lose keys that are held at the same time
- [x] **18. Level "Expert"** (wanted by the user: two friends won 20 stages on Hard at the first try, with 6 lives left each)
  - A fourth level above Hard, and Hard itself gets harder: enemies head for the base more, shoot through brick more often, and an extra life costs more points. On Expert they also arrive and shoot faster
  - The numbers are in the section "Levels of difficulty" of `GAME_DESIGN.md` (decided by the user)
  - If Expert is still too easy: enemies that aim when the base or a player is in the line of fire. This is new behavior, not only numbers
- [ ] **19. iOS version** (wanted by the user): touch controls, safe areas, icon, export preset
  - Steering with a stick or a cross, chosen in the settings, and a fire button (decided by the user). The rules are in the section "Touch controls" of `GAME_DESIGN.md`
  - "2 players" is hidden there (decided by the user)
  - [x] Xcode 27.3 with the iPhone Simulator installed
  - [x] Apple Account added in Xcode (done by the user)
  - [x] iOS export templates of Godot 4.8
  - [x] signing certificate "Apple Development"
- [ ] **20. Test on an iPhone**: speed, heat and battery, sound, readability on the small screen, touch controls. Needs stage 19. A free Apple account is enough for the user's own device
- [ ] **Final stage: balance after longer play** (decided by the user)
- [ ] **Later**: visual theme D (realistic)

## Optional
Wanted by the user, without a date or a fixed order. Each one is decided separately before it starts.

- [ ] **App Store for macOS and iOS**: needs a paid Apple Developer account, a public name of its own (open question 1), signing and sandbox, store texts and pictures, privacy details, and a check of Apple's rules. For iOS the test on an iPhone comes first

Assets for stages 4 and 5 can be created in parallel with stage 3. The developer connects them to the game as a separate task after stage 3.

## Open questions
1. Public name: Battle City is someone else's trademark. A release, especially on the App Store, needs a name of its own; until then this is a working title.
2. Repository license: there is none yet, so all rights stay with the author.
