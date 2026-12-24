# Roadmap

- [x] **0. Preparation**: agents, rules, architecture, style samples
- [x] **1. Skeleton**: Godot 4.8, empty project, test runner. Done when the project opens, a sample test passes and a deliberately broken one fails
- [x] **2. Playable prototype** with simple shapes: map, movement, shooting, destruction, base
- [ ] **3. Full loop**
  - [x] 4 enemy types, waves, lives, victory and defeat
  - [ ] bonuses and score
- [ ] **4. Graphics** in style A (diorama)
  - [x] tanks, terrain, base, environment
  - [ ] effects: spawning, protection, explosions; bonus icons, interface
- [ ] **5. Sound and music**
- [ ] **6. Polish**: menu, balance, macOS build (needs export templates, 1.35 GB)
- [ ] **Later**: second player (human or computer), new maps, visual theme D (realistic), iOS

Assets for stages 4 and 5 can be created in parallel with stage 3. The developer connects them to the game as a separate task after stage 3.

## Open questions
1. Character of the sound: see the proposal in `docs/AUDIO_DIRECTION.md`.
2. Public name: Battle City is someone else's trademark. A release, especially on the App Store, needs a name of its own; until then this is a working title.
3. Repository license: there is none yet, so all rights stay with the author.
4. Before bonuses: should there be a pause between the two shots at 2 stars? Right now, holding Space fires them almost as one.
