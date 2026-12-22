# Eyes: sunk-eye rules and a conservative correction · PART-1

Branch `art/eyes-sunk` (from main `claude/v0.1-restore`). Tracker test PART-1 (eyes). Written by a Sonnet agent for the coordinator, 2026-12-22.

## Owner's note and how the scope changed
Owner, 2026-12-22: "okey, now the eyes look too bulbous. what would you do to fix it? I've downloaded some eyes."
Later the same day, looking at the eyes page (antes | Codex | ahora): "eyes look definitely better in this version, good job". The "bulbous" remark was most likely about the OLD eyes still shown on the mouth review page. **The current eyes on main are approved in character; this round does not redesign them.**

## Reduced task (coordinator)
1. Measure references; add the rules `protrusion`, `part_width`, `stalk_tip` to `tools/eval/looks/eyes.json` / `eye_probe.py` as starting values citing `tools/eval/looks/eyes-measured.json`; report where the current eyes stand.
2. Correct only an eye that clearly fails by number AND by eye, keeping lids, colours, pupils, highlight and character; anything that passes stays byte-identical (mesh hashes).
3. Explain two oddities in `docs/evidence/merge/batch-2/cast.jpg`: Atalaya's eye low on its neck; a white ball by Acechalunas's front leg.
4. Page `build/parts-review/ojos-hundidos/index.html`: "ahora | ajustado" only for creatures that changed.

## Proof
Probe table before (= main) -> after over 52 cases; non-eye mesh hashes identical; position guard passes unchanged (13 creatures, both switches); the suites with switches off and `CPORE_NEW_MOUTH=1`; first-quest e2e hash 842cb0e89089d1c4 at tick 7398.

## Fixed rules of the round
Eye positions stay at the genome position (`eye_position_guard.py` untouched); no `core/`, no mouth files; draw calls not above main; triangles per eye <= 2,500 / 800; rest lid cover 10-25 %; specular .40.

Pillar: the creature must read as alive and its parts as believable (VISION.md); the owner's own eyes are the judge, the rules only flag.
