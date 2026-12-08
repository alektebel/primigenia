# Brief: the bite opens the mouth, then closes it

Branch `combat/bite-beat-1` (this worktree, `/home/diego/Desarrollo/cpore-wt/bite-beat-1`). Continues tracker test **BITE-1**. Pillar: fights are readable.

## What the owner said (2026-12-09, after playing the wind-up card on their GPU at build 60f4e10d)
"the bitting animation is wrong, it should open its mouth then close it". They marked the wind-up card "no" three times (foe wind-up 600 ms, look variant `both`).

## What exists
- The action data already has a `jaw.open` channel in `godot/actions/data/bite.json`, `bite_walk.json`, `bite_gallop.json`, `bite_far*.json`.
- `godot/actions/action_layer.gd:862` passes `jaw.open` to `godot/actions/action_rig.gd`, which turns the part's `jaw` hook (`rotation.x = 0.06 + ...`, gape factor 0.6 to 0.7 for two mouth types) and the `pinch` hooks.
- So the mouth should move already, and the owner does not see it.

## Step 1: find out why it does not read (report before fixing anything big)
For the creatures on the wind-up card (`--arena=beats:bite`: the player's starter and the foe) and for the 17 player-met bodies (starters + 15 canon):
- Does the body have a mouth part with a `jaw` hook at all? List the ones that do not, by mouth type.
- During one bite, log per frame: phase (wind-up / active / recovery), `jaw.open` from the data, the value after the layer (line 862), and the jaw node's actual `rotation.x` and the lip gap in metres at the mouth tip. Do this for a player bite (300 ms wind-up) and a foe bite (600 ms).
- Is the timing right? Is the jaw closed for most of the wind-up and only open for a frame or two? Is the stretch to 600 ms (A222) scaling the jaw keys or leaving them at the old time?
- Is the gap big enough to see? Give the lip gap as a share of head length, and a still at the widest frame from the game camera distance of the card (software GL, JPG).
- Does the wind-up look variant mask (`beat_cards.gd` `mask`) or the grey-box mode scale `jaw.open` down?
Write the cause in two or three sentences.

## Step 2: make it read
Target, for every body with a mouth:
1. **Wind-up:** the mouth opens. It starts opening in the first 100 ms and reaches full gape by 60 % of the wind-up, then holds open (a small tremble is fine). This is part of the tell: it must be visible at the card's camera distance. Starting value: lip gap at least 25 % of head length at full gape (owner to confirm on the card).
2. **Active frame (the hit):** the mouth snaps shut within one tick (100 ms). It is shut on the frame the damage lands.
3. **Recovery:** stays shut, at most a small settle. No second open.
4. The same shape for the player (300 ms) and for a foe (600 ms): keys are placed by share of the phase, not by fixed time.
5. A body whose mouth has no jaw hook: do the smallest honest thing (report which they are); do not fake a jaw with scale tricks in this pass.
Change data (`godot/actions/data/bite*.json`) first; change `action_rig.gd` / `action_layer.gd` only if the data cannot express it, and say why. Do not touch `core/`, combat numbers, or any file in `tools/loco/eval_protected.txt`.

## Step 3: the card shows it
On the wind-up card add the measured numbers to the readout: full-gape lip gap (m and % of head), time from wind-up start to full gape, and whether the mouth is shut on the hit frame. Add two or three jaw variants to the look choices (V): for example gape 25 % / 40 % / 60 % of head length, so the owner picks live.

## Tests
- Action tests (`godot/actions/test`): for each bite clip, at phase shares 0, 0.6, 1.0 of the wind-up and at the hit frame: jaw open is ~0, >= full-gape threshold, >= threshold, ~0.
- `godot/devtools/arena/tests/test_beats.gd`: the card reports gape and "shut on hit" for a 300 ms and a 600 ms bite.
- Devtools tests, play test, Godot tests: paste counts. The play test must stay 251/0.

## Prove
- A strip of 6 stills of one foe bite at 600 ms (wind-up start, 30 %, 60 %, just before the hit, hit frame, recovery), side view, close enough to see the mouth, JPG in `docs/evidence/beats/bite/jaw/`. Same for a player bite.
- Before/after numbers of the lip gap.
- Result note `docs/briefs/bite-jaw-result.md`: cause, what changed, bodies without a jaw, what is unverified.

## Machine rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`; `--audio-driver Dummy`; `timeout`; `nice -n 10`; `--check-only` first. The owner may be playing other builds on this machine right now: kill only processes you started, by the pid you recorded; never `pkill`, `killall`, `kill $(pgrep ...)`. No installs, no pushes. Commit before stopping; never leave a dirty tree. Work only in this worktree.
