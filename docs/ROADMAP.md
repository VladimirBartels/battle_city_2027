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
- [ ] **Later**: second player (human or computer), new maps, visual theme D (realistic), iOS

Assets for stages 4 and 5 can be created in parallel with stage 3. The developer connects them to the game as a separate task after stage 3.

## Open questions
1. Public name: Battle City is someone else's trademark. A release, especially on the App Store, needs a name of its own; until then this is a working title.
2. Repository license: there is none yet, so all rights stay with the author.
