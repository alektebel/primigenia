# Result: QA-1, the real game shows the merged changes (branch fix/game-shows-changes, not merged)

## Causes of "nothing has changed"
1. **Stale studio creature (fixed).** `Game.player_genome()` took the newest json in `user://studio` over the starter; the owner had a 2026-11-23 starter there. Now a new prologue game always starts from the bundled e_first; a studio creature plays only via "Jugar con esta criatura" or a continued save. Test `make godot-stale-creature-test` (fails on the old code).
2. **Approved v3 skull mouths are not merged.** `godot/creature/craneo.gd` is only on `art/mouth-teeth` (A252). `Exemplars.NEW_MOUTH` in main switches the older, unapproved mouths: left off. Needs the owner-approved merge of `art/mouth-teeth`.
3. **The animals are far.** Homes are about 60-160 m from the nest; from there they are a few pixels tall (stills `12_*_player_view`).

## Verdicts (real game, software GL, isolated user dir)
Start creature e_first: yes. Rondo, Zanco, Espinodo, Garfio: yes, match the review looks. Editor (short vertebrae, drag bends, wheel thickens a free vertebra, wheel over a part resizes it): yes. 3D part hover highlights the part; it shows no name label.

Package run (the built binary, Space + click «Empezar» + E sent with XTest): new game shows e_first at the nest and the editor opens on it (`docs/evidence/game-check/paquete*.jpg`). The owner's batch-2 package, run the same way in a clean user dir, also showed e_first: its contents were fine, the stale studio file was what replaced it.

Motion: at their own homes Espinodo and Garfio walk; Garfio runs at about 3.5 m/s and turns towards the player; Rondo and Zanco stayed standing during their clips; a wild animal moved away from home by the debug teleport stands still. Death: a debug KILL marks the Rondo dead and it slumps only slightly, hard to see (not judged further).

## Continue with the old save
Refused: "Esta partida es de una versión anterior. Empieza una partida nueva." (saved engine stage version 6, current 9). The file is not touched.

## Suites (after merging claude/v0.1-restore with collision fixes and water, exit 0 unless said)
godot-test 4824/0; play 251/0; nest-edit 20+16/0; alpha-release 32/0; first-quest e2e 27/0, tick 7398, hash 842cb0e89089d1c4; stale-creature 5/0; studio-test all 0 failures; creature-test 1598/0, radial 286 with the 2 known failures (Babosa, Zancuda; rc 2).

## Handoff
- Package: `build/ship/primigenia-linux` (and `.zip`), built from b1a9290e. Self-check: `SHIP_CHECK ticks=300 h1=d27df152dc604167 h100=99bb9b84f0812cfd h300=47e0a886f56f6a71 sha256=b8459a4f991aa49be65b86179d78c59e7995194fc4f3e77498f1d01d70e8aa39`.
- Owner page: `build/parts-review/en-el-juego/index.html` (not committed). Stills: `docs/evidence/game-check/`.
- Evidence script: `godot/game/tests/game_check_evidence.gd` (steps menu,start,species,walk,motion,editor,pond,probe; `probe` is now the KILL check).
- Not verified: Forward+ on the owner's GPU (only CPORE_LIT=1 and CPORE_WATER=d simulations under software GL); Windows package not run; no real mouse.
- Open: merge of art/mouth-teeth (owner's call); wild animals moved away from home by debug stand still; Rondo stands still while grazing.
