# Blob lab: pointer fight — two fixes, more scenarios, titans

Owner, 2026-12-09, after four pointer fights with impact on (4 wins, 0 openings): "it feels better, do both fixes. I want to play it with more scenarios, as well as titans."

Pillar: core loop playable (A227); the lab decides the fight (A226); naive animation (A229). Tracker test: LAB-4.
Worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`, branch `lab/blobs`, GDScript in `godot/lab/blobs/` only. No C, no game code, no merge. Read `blob-lab-pointer*.md` and `blob-lab-impact*.md` first.

## Fix 1: the opening must fire for a person
In 4 owner fights: 0 openings, though 32 of 48 avoidable attacks were avoided.
- An opening is earned whenever the player was inside a foe's wedge during its wind-up and is outside it when the bite lands, **by any means** (lunge, leap, right-click move, WASD). Also earned when a heavy hit or lunge interrupts a wind-up.
- Window 0.8 → 1.2 s (starting value). Next hit of any kind on that foe in the window is the free heavy hit.
- Make it loud: the foe stumbles forward and hangs (naive), its ring turns gold and shrinks over the window, "OPEN" pops over it, a distinct sound. The cursor over an open foe shows it.
- Fight card keeps `openings`, `opening_hits`. Test: walk out of a wedge with WASD → opening.

## Fix 2: not winnable flat-out
The default pointer scenario gets harder without more raw damage: put `impact.foe_dmg_k` back toward 1.5 and add pressure instead (third foe arriving at 10 s, or the biter gaining a second attack: a short charge with a line telegraph). Pick by the bot table: mash ≤ 60 %, careful ≥ 85 %, opening-bot ≥ careful, idle dead < 60 s, nothing > 120 s. One tuning round, report as is.

## Scenarios
A scenario = experience file (foes, kits, brains, arena, win/lose rule, friends), all in the pointer style with impact on. A **scenario picker** on one key (list overlay, click or number to start; also `--blob-lab=x:<id>`), next/previous scenario keys, and the name on screen. Marks and fight cards record the scenario id. Each scenario gets a one-line goal shown at start.

1. `duel` — one tough biter with bite + charge. Pure read-and-punish.
2. `pair` — biter + spitter (the current pointer fight, with fix 2).
3. `swarm` — six small weak fast foes that surround; lunge through lines, leap out. Knockback into each other matters.
4. `pack` — you + two friends vs four foes. Friends fight on their own; left-click a foe = your target and the friends focus it (reuse the call rule from pack_leader). A friend at low health backs off; losing all friends is not a loss.
5. `nest` — three raiders come in waves for your nest (a circle with 3 eggs). A raider that reaches it carries one egg away; hitting it makes it drop the egg. Win: all raiders dead or fled with at least one egg left. Lose: no eggs, or you die.
6. `hunt` — one fast prey that flees and two that defend it; win by killing the prey before it reaches the arena edge. Tests chasing, lunge as gap-closer, spit variant.
7. `ambush` — you start at 60 % health, surrounded by three; an exit marked on the field. Win by reaching the exit **or** killing them. Tests escape.
8. `titan` — see below.
9. `titan_pack` — the titan, with you + three friends.
10. `titan_flee` — the titan cannot be hurt; reach the far side of a longer arena alive, past its attacks.

Use existing foe brains where they fit; add small ones as needed. Arenas stay flat with simple obstacles (rocks as circles that block movement and titan attacks) where the scenario says so; `swarm` and `titan*` get 3–5 rocks.

## Titans
A titan is a foe 5–6× the player's radius, slow, with huge health. Hitting its body does little. Function first:
- **Attacks, all with big ground telegraphs** (filled shapes, 0.9–1.4 s): `stomp` (circle around a foot, shockwave ring that expands and must be left or leapt over), `sweep` (wide arc in front), `bite_down` (a circle at the player's position at wind-up start; the head stays down 1.5 s after), `charge` (long lane; it hits rocks and is stunned 2 s if it runs into one).
- **Weak points:** 2–3 marked spots (legs as separate small circles, the head only while it is down or stunned). Body hits ×0.2, leg hits ×1, head ×2.5. Breaking both legs (each has its own health) topples it for 4 s: head on the ground.
- **Camera** zooms out for titan scenarios and shakes on its steps (respect `impact.shake`). Its steps and stomp have a low sound.
- **Reads without animation:** body as a big blob with leg circles under it and a head circle; legs lift (scale, shadow) before a stomp. Naive.
- The player's lunge passes between legs; standing under the body is dangerous only during stomp.
- Tunables in `data/tunables/titan.json` (starting values): health, leg health, attack timings, damages, multipliers, topple time.
- `titan_pack`: friends attack the leg the player targets.

## Bots and numbers
Bot table per scenario (20 seeds; mash, careful, opening, idle): win %, seconds, damage taken. Targets: every scenario winnable by careful or opening bot ≥ 50 %; mash clearly worse than careful; idle loses; `titan` 60–150 s, others 20–90 s. Flag what misses; one tuning round only. Bots need: wedge/shape avoidance for titan telegraphs, targeting legs then head.

## Proof
- Lab tests + `run_devtools_tests` + `run_m0_tests` counts. New tests: opening by walking out; each scenario loads, runs 30 s with each bot without error, and its win/lose rule fires; titan body/leg/head multipliers; topple after both legs; charge into rock stuns; egg carry and drop.
- One JPG still per scenario and the bot tables in `docs/evidence/lab/blobs/scenarios/`.
- `docs/briefs/blob-lab-scenarios-result.md`: keys, scenario list with goals, numbers, unverified.

## Rules
AGENTS.md. Software GL or headless only, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never pkill/killall. The owner may have a lab window open: do not touch it. No installs. Commit after each scenario group (fixes; 1–7; titans) so partial work survives; clean tree at the end.
