# Blob lab: make the pointer fight feel dynamic (impact pass)

Owner, 2026-12-09, after three pointer fights: "still dont really like it" → "The fighting ui feels bad, not dynamic."
His fights: 17–19 hits taken each, 3–6 of ~15 avoidable attacks avoided, bodies mostly standing and trading.

Pillar: core loop playable (A227); lab decides the fight (A226); function first, naive animation (A229: squash, lunge, flash are exactly what is allowed). Tracker test: LAB-4.
Worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`, branch `lab/blobs`, GDScript in `godot/lab/blobs/` only. No C, no game code, no merge.

Goal: the same pointer fight, but every hit is felt and the fight moves around the field. Everything below is one module with **one master toggle key** (impact on/off, so the owner can A/B it) and per-effect tunables in `data/tunables/impact.json` (starting values). It must apply to every style and experience, default ON in `pointer`, and be recorded in marks and fight cards (`impact: 0|1`).

## A. Hits are felt
1. **Hit-stop:** on a landed hit both bodies freeze (start 60 ms light, 110 ms heavy/charged, 140 ms on a kill). Sim time, deterministic; bots unaffected in outcome beyond the shifted ticks (say what changes in the bot table).
2. **Knockback:** the body hit is pushed along the hit direction (start 1.2 m light, 2.5 m heavy, 4 m lunge), eased out over ~0.18 s; knocked into another foe, that one staggers briefly. A foe hit during its wind-up is **interrupted** (wind-up cancelled, short stagger) by heavy bites and lunges only.
3. **Squash and stretch:** attacker stretches toward the target on strike and squashes on recovery; victim squashes on hit and wobbles back (spring, 2 bounces max). Never scale from 0.
4. **Flash and burst:** victim flashes white 80 ms; a small burst of 6–10 particles at the contact point in the victim's colour; a brief arc/trail for the bite, a streak for the lunge.
5. **Damage numbers:** pop at the contact point, rise and fade in 0.6 s; larger and yellow for charged, red for damage to the player.
6. **Camera:** trauma-based shake (trauma² , decays ~1.5/s; light 0.2, heavy 0.45, player hit 0.35), capped; a small zoom punch on heavy hits and a 0.25 s slow-motion (time scale 0.35) on the killing blow. A tunable `impact.shake` 0 turns shake off.
7. **Sound:** short synthesized or existing project sounds for bite, heavy bite, lunge whoosh, hit taken, foe wind-up tick, kill. Look in `godot/audio/` (or wherever the game's sfx live) first and reuse; otherwise generate tiny procedural tones in code (AudioStreamGenerator or a baked AudioStreamWAV). Agent runs stay on `--audio-driver Dummy`; the owner hears them on his launch. One tunable for volume.

## B. The fight moves
8. **The auto-bite is a small lunge:** each auto-bite hops the blob ~0.8 m into the target and back out to reach distance, instead of standing still.
9. **Foes move between attacks:** after an attack a foe steps back or circles (strafe 0.6–1.2 s) before coming in again; the spitter keeps repositioning. No foe stands still for more than ~1 s unless winding up or staggered.
10. **Readable danger:** a foe's wind-up shows as its body pulling back and a growing ground wedge/arc where the bite will land (filled over the wind-up); the wedge turns bright the last 100 ms. Leaving the wedge = avoided.
11. **Reward for getting out:** lunging out of a wedge gives a short "opening" on that foe (0.8 s, its ring pulses): the next bite on it within the window is a heavy hit for free. Show "DODGE" / "OPENING" as a small pop.
12. **Lunge cooldown** 2.5 → 1.6 s (starting value) and the cooldown is visible as a ring around the player blob that fills.

## C. HUD that reacts
13. Health bars over each blob: on damage the lost chunk stays white then drains (0.4 s); bar shakes on a heavy hit; the player's bar is larger at the bottom centre. Target ring pulses on each bite. Low health: bar pulses, vignette at <25 %.
14. A hit counter for consecutive hits without being hit ("x3"), resets on damage taken; no gameplay effect.
15. UI motion rules (AGENTS.md "UI motion"): ease-out, ≤250 ms for UI transitions, no animation on keyboard actions, never from scale 0. In-world impact effects above are exempt from the 250 ms cap where stated.

## Bots and numbers
Rerun the pointer bot table (20 seeds; mash, careful, idle) with impact on and off. Targets: careful wins more or takes clearly less damage than mash; idle dies under 60 s; no fight over 120 s; **mash no longer wins 100 %** (the foes' move-and-return and the wedge should cost a player who never leaves it; if mash is still ≥90 %, raise foe bite damage or add a second biter once, and report). Add a bot that uses the opening (lunge out of the wedge, then bite).

## Proof
- Lab tests + `godot-devtools-test` + `run_m0_tests` counts. New tests: hit-stop freezes both bodies for the set ticks; knockback distance; wind-up interrupt only by heavy/lunge; opening window grants one heavy hit; impact off reproduces the previous fight card for a fixed seed and bot.
- A short capture as 6–8 JPG frames across one hit (wind-up wedge, contact flash, knockback, number) in `docs/evidence/lab/blobs/impact/`, and the two bot tables.
- `docs/briefs/blob-lab-impact-result.md`: keys, numbers, what is unverified (feel with a real hand and real audio is the owner's).

## Rules
AGENTS.md. Software GL or headless only, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never pkill/killall. The owner may have a lab window open: do not touch it. No installs. Commit before stopping; clean tree.
