# Battle City 2027

A 3D game with classic Battle City mechanics: Godot 4, GDScript. macOS first, an iOS port may follow.

## Language
Everything in the project is in English: documentation, agent definitions, goals and tasks, briefs to subagents and their reports, code comments, in-game text, commits and all GitHub messages. The only exception is the conversation between the main session and the user, which is in Russian.

## Documents
- `docs/GAME_DESIGN.md`: game rules and the status of each value
- `docs/ARCHITECTURE.md`: layers, folders, conventions
- `docs/ART_DIRECTION.md`, `docs/AUDIO_DIRECTION.md`: look and sound
- `docs/ROADMAP.md`: stages and open questions
- `docs/ASSET_LICENSES.md`: record of external assets

## Roles
This section is for the main session. If you are a subagent, follow your own instructions and task, and do not start other agents.

The main session is the orchestrator: it splits work into tasks, delegates them to subagents, checks the results, maintains the documentation and Git, and agrees decisions with the user. Code, graphics and sound are made by subagents.

| Agent | Tasks |
|---|---|
| `developer` | code, scenes, tests |
| `reviewer` | review, read-only |
| `designer` | models, materials, light, effects, interface |
| `musician` | music and sounds |

### Workflow
1. Write the task: goal, files, acceptance criteria, what is out of scope.
2. Run tasks in parallel only if their files do not overlap.
3. Give an open PR to `reviewer`: it posts findings in the PR, `developer` fixes them, `reviewer` checks again and resolves the threads itself. After two rounds without agreement the orchestrator decides.
4. A PR is ready when `reviewer` has left a `Ready to merge` comment for the latest commit. The user merges.
5. Check personally: run the tests, look at screenshots of the game. An agent's report is not proof.
6. Show the result to the user.

## Git
- One branch per task: `feat/…`, `fix/…`, `art/…`, `audio/…`, `chore/…`. Changes reach `main` only through a PR.
- GitHub deletes a branch by itself after its PR is merged. The orchestrator then deletes the local copy, with `git branch -d`, and the worktrees that belong to it.
- Only the orchestrator commits, pushes and opens PRs, and only with the user's consent. Review comments in a PR are posted by `reviewer`.
- Every PR that changes the game raises the version in `project.godot`: a stage of the roadmap the second number (0.2.0 to 0.3.0), a smaller change or a fix the third (0.3.0 to 0.3.1). PRs with only documents or tools leave it. Copies with different versions cannot play together.

## Hard constraints
- Classic mechanics, original content. No sprites, music, logo or maps from the original game. The repository is public.
- There is one player for now, but the code must not assume it: the second one will be a human or the computer.
- Installing software and downloading external assets requires the user's consent.
- Never use anything that needs a macOS permission: no `screencapture`, screen or audio recording, or control of other apps. The user has declined it. Take pictures from inside Godot, from the viewport texture.
