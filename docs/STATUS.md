# Status

Rewritten 2026-12-23. Rewritten at the end of every session; keep it to one page.

## Resume after the reboot of 2026-12-24 (read this first)

Three agents were told to commit work in progress and write a handoff before the reboot. None of their work is merged. To resume, start a fresh agent per task and point it at the two files named; each brief holds the whole task.

| Task | Worktree, branch | Brief and handoff (on that branch) | Next |
|---|---|---|---|
| Creator bug hunt (fuzz bot, invariants, fix clear bugs) | `cpore-wt/creator-solid`, `fix/creator-solid` (base 1a940657) | `docs/briefs/creator-solid.md`, `creator-solid-handoff.md` | Opus agent continues; long fuzz run; report |
| Creator against the reference (audit and plan only, no code) | `cpore-wt/creator-ref`, `plan/creator-ref` (base 1a940657) | `docs/briefs/creator-ref.md`, `creator-ref-handoff.md`; reference sheets outside the repo in `~/Desarrollo/cpore-refs/creator-audit-2026-12-24/` | Opus agent finishes `docs/plans/creator-smooth.md` with owner questions |
| Cinematics at 720p for the web page | `cpore-wt/cinematics`, `ui/cinematics` | `docs/briefs/cinematics-web-handoff.md`; files in `build/web/` (egg, egg loop and giant rendered; evolving not) | Render evolving; check every frame of giant and evolving; crop the baked black bars; a bounded try at the dark mark above the giant's eye and the jaw interior in the bite; then the page agent puts the clips on the site work tree; Claude checks and publishes. Owner 2026-12-24: "update the videos on the diegoatencia.dev/primigenia pls" (that is the go-ahead to publish the clips), then "just make the handoff now for everything, and turn them off" |

If a handoff file is missing, the agent was cut off before writing it: check `git log` and `git status` in that worktree and restart the task from its brief; if the brief is missing too, the task text is in the session transcript of 2026-12-24.

Owner grilling on the creator: round 1 (Q1 to Q8) is asked and unanswered: `docs/briefs/creator-grill.md`.

All agents and both local page servers (ports 8765, 8766) were stopped on 2026-12-24 on the owner's word; nothing is running. Tracker rows for 2026-12-22 to 24 are not written yet.

**Focus (owner 2026-12-22): "lets center on the alpha now. lets finish it".** The alpha is private, the valley alone (A241). Nothing below is merged into main (`claude/v0.1-restore`). Main on origin is at ea75ba54; later docs commits (A258, A259, this page) are local. Agent cap: 6 Claude implementation agents; Opus may write code where the task is hard (`CLAUDE.md`). 

## The package to play

**Package 7**, Linux: `/home/diego/Desarrollo/cpore-wt/alpha-candidate-4/build/ship/package-7/primigenia-linux.zip` (sha256 `226f8681…c6e5`), branch `integration/alpha-candidate-4` at 1a940657, built from 0c712d73. Nobody has played it by hand. Packages 4, 5, 6 sit beside it.

It holds `rules/review-batch`, `ui/text-trial`, `ui/review-feel`, `art/alpha-faults`, `world/valley-terrain`, `quest/giant-seen`, `art/nests`, plus fixes made on the branch: licence clean-up, starter eyes, scout in sight at the hatch, herd lockout, click handling, pond trap, overlook trigger, mid-song load, valley exits, light tier without edge smoothing, eggs inside the bowl, bigger hatchling nest. Result note: `docs/briefs/alpha-candidate-4-result.md` on that branch (passes 1 to 4).

First-quest golden on that branch: tick 4015 `013f320e700c9997`. Stage version 11, snapshot 27. **Next free event id 44. Next decision id A262.**

Still red there (all older than the merge): camera 1, verb-target 4, ui 1, social 1, heights 2.

## Not in the package

- **Cinematics**: `ui/cinematics` at c1f648da (worktree `cpore-wt/cinematics`). Second rough pass of egg theft, giant, evolving; owner 2026-12-23: "these are cool now!". Next: polish, merge into the integration branch, re-stage on the new valley and for eggs inside the bowl. Both result notes say what to keep and drop: keep eb7f03cb's real eye part and the cinematics' lid, blink and gaze code; one carried egg only; the cinematic's own nest eggs go. Critic's review: `build/critic/CRITIC.md` in that worktree. Still open: Garfio's mouth wide open behind the carried egg, the giant's look against a dark cliff, screen direction flips between giant shots 2 and 3, the evolved body is a test body, each clip about 0.5 s long, sound unheard, nothing seen on a real GPU.
- **Windows build**: not started.

## Reviews of the package

- Hostile review 2 (on package 4): `build/hostile-review-2/REVIEW-2.md` in the integration worktree. Its bugs A to H are fixed from package 5 on; its design points wait on the owner (below).
- Soak test: `docs/briefs/soak-4-result.md` on `test/soak-4`. 303 runs, no crashes; it found the pond trap (fixed in package 6). Worktrees `soak-4` and `soak-5` (about 5 GB) can be removed.

## Waiting on the owner

1. Play package 7 on their GPU and hear the sound (nobody has heard it).
2. Rules from the hostile review: herd before the mound; the mound as a short group fight with the pack biting; a first fight that teaches the dodge. Claude recommends the first two before a stranger plays.
3. Length: bot about 4 min, reviewer 7 min, old target 20 to 30 min. Accept a short alpha or add content.
4. Licence: bring the alpha into main as ONE squashed commit (the branches' history holds removed files from non-accepted scans) and never push the alpha branches; whether "derive nothing" covers measurements; two CC BY jaws to download (Ursus arctos mandible, H. amphibius mandible, Univ. of Wyoming Libraries) to replace the interim starter and Rondo jaw values.
5. Merge approval, then the Windows build, then a private itch upload (only on the owner's go).
6. Claude's choices to confirm (A259.7): cinematics in fixed late-afternoon light; the evolving cinematic replaces the hatch on the first evolution only; light tier without edge smoothing.
7. Smaller: scout size at the hatch (35 px); the giant is in view about 34 m before the overlook; Zanco beak A vs B/C; friends replaced by strangers after evolving; the reward spine is tiny.

## Known faults to fix next (Claude's list)

In play: the starter's legs cross standing and running; the egg jumps 3 m from the bowl to the scout's mouth; the mound collapses in one frame; no swim pose (the starter vanishes under water at the deepest wading point); foot sliding never measured; something invisible holds the player 14 to 24 m from the giant; clicking home from the foot of the crags finds no path; the egg hatched after evolving is plain white; the nest is dim at dusk.

## Web page

Published 2026-12-23 on the owner's word: https://diegoatencia.dev/primigenia/ (site repo `alektebel.github.io`, main at cd98050; work tree `/home/diego/Desarrollo/alektebel.github.io-primigenia`). The top clip is the old egg theft: swap it when the cinematics are polished. Not checked on a real phone, Safari or Firefox.

## Learned this session

- Every Godot run by an agent needs isolated user data (XDG_DATA_HOME inside the worktree's `build/`); two agents leaked logs into the owner's folder before this was enforced.
- `pkill` in any form stays forbidden; one agent used `pkill -P <its own pid>` and reported it.
- The alpha branches must not be pushed (licence). Codex has no quota until 2026-12-26.
- Tracker rows for this session are not written yet.

## After the alpha

Queue in `docs/briefs/review-followups.md`: creature review from 27 (Odrero), wings, Babosa, pond life, hostile review items 6, 8, 9b, 10, and the rest.
