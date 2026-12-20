# Blob lab pointer: result (LAB-4)

Branch `lab/blobs`, worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`. GDScript in `godot/lab/blobs/` only (plus the test list in `godot/devtools/tests/run_devtools_tests.gd`).

## Launch and keys
`godot --path godot -- --blob-lab=x:pointer`; inside the lab **F12** (Shift+F12: rules and numbers only). `--blob-lab=pointer` starts the style alone; Tab does not cycle to it (it stays F1..F4).
Left click foe: target + auto-bite. Left click ground: second attack. Right click: move. Middle drag: camera (wheel zoom as before). WASD: hand movement, cancels auto-run while held.
**F** ground click variant (lunge / spit / leap). **7** cursor aims, **8** charge, **9** swipe (live toggles). `[ ]` `- =` the `pointer.*` numbers. G/B/V/Y marks, Enter result card.

## Tunables (starting values, all marked so)
bite_s 0.8, pick_m 0.8, close_k 0.8, ground_move 0 (lunge), aim_cursor 1, charge_on 1, swipe_on 0.
lunge: len 5 m, speed 24 m/s, dmg 12, cd 2.5 s. spit: dmg 8, cd 1.5 s, speed 16, range 12, busy 0.25 s. leap: range 6 m, dmg 14, radius 2 m, cd 3 s, air time 0.45 s.
charge: max 0.6 s, tap under 0.15 s, bite dmg x2 and recovery x1.8 at full, lunge/spit/leap length x1.6 and dmg x1.5 at full, move x0.5 while charging.
swipe: within 0.35 s, reach 3 m, dmg 6, cd 1.2 s, crossing pad 0.3 m. fx_s 0.6 (how long the click line and landing mark stay).

## Bot table (20 seeds, `docs/evidence/lab/blobs/pointer/bot_table.txt`), as it came out
| bot | win % | secs | dmg taken | dmg given | >120 s | median survive |
|---|---|---|---|---|---|---|
| pointer_mash | 100 | 14.0 | 124 | 211 | 0 | 13.1 |
| pointer_careful | 100 | 20.0 | 78 | 208 | 0 | 19.1 |
| idle | 0 | 45.7 | 228 | 0 | 0 | 46.5 |
Careful takes 37 % less damage than mash at equal wins (the table's "clearly better" rule: equal wins and 25 % less damage). Idle dies under 60 s, no fight over 120 s. Flag: **mash wins 100 %** (the experience is easy for a click-only player; not tuned, one round only). Foes were not tuned.
The careful bot also steps aside with WASD while the lunge is on cooldown. It does not charge and does not swipe.

## Tests
`godot-devtools-test` command run directly (not through make, which rebuilds the extension): **5420 checks, 0 failures** (before: 5273). New file `tests/test_blob_lab_pointer.gd`: 147 checks. `run_m0_tests.gd` (the `godot-test` target): **4269 checks, 0 failures**.
Two existing tests changed: `test_blob_lab.gd` expected Tab to cycle only four styles (kept: Tab ignores pointer); `test_blob_lab_experiences.gd` wrote a card with no input (it now calls `lab.note_input()` first, the new rule says a no-input card is not written).

## No-input fight card fix
Input = any key press (not one that restarted the fight), a mouse button, or a held move key. A fight that ends with none: result card shown, **not** written to `fights.jsonl`, the lab auto-restarts once, the second no-input fight in a row waits (any key or R). Tests in `test_blob_lab_pointer.gd` (`_idle_guard`).

## Notes and what is not verified
- Real mouse play is **not verified by a person or by a real window**: mouse events were simulated (`_lab_mouse` test: press/release edges, right click, middle drag) and the style was driven by controls (`click`, `lmb_down`, `lmb_up`, `cursor`, `move_to`). Click-through feel, picking through a real camera, charge and swipe timing with a real hand are for the owner.
- Foe picking uses a ray against the foe's vertical axis (radius + 0.25 m) first, then the ground point within `pointer.pick_m` of its surface. Tested with synthetic rays only.
- **Swipe (c)** is OFF by default: with it on (or charge on), a ground click acts on release, not on press, so a tap has the length of the button press as latency; with both off it acts on press. A swipe needs the blob within `swipe_reach` of a crossed foe, otherwise the stroke is a ground click (lunge); a swipe on cooldown also falls through to a lunge.
- Lunge and leap go through bodies and are not invulnerable; a lunge that leaves a wind-up counts as avoided on the card only because the foe's attack then misses (the card's own rule).
- Lunge, spit and leap use the bite's table row for their snapshot and ids `lunge`, `spit`, `leap` (no counters apply to them). Numbers are starting values.
- Stills: `still_target_bite.jpg` (ring, bite active, cursor line and bite arc) and `still_ground_lunge.jpg` (lunge line, landing mark, cooldown ring) made with `tests/pointer_evidence.gd` (foe brains off, scripted clicks), software GL.
- `make godot-devtools-test` / `make godot-test` were not run through make (the `godot` prerequisite rebuilds the C extension); the same godot commands were run directly.
