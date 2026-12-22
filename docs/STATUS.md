# Status

Updated 2026-12-21 (evening, local session, work in flight). Rewritten at the end of every session; keep it to one page. **Not pushed since 2026-12-20 morning:** main after c4cdf7e1 and every branch below.

**No fixed day for the alpha (A241): private, the valley alone; it ships when the owner has finished the prologue in the package and says go.** Agent cap: 6 Claude implementation agents (`CLAUDE.md`); Codex runs are extra. The owner reviews 3D work as rotating videos and sheets in a web page (every page must be opened or its media paths checked before the owner is pointed at it: one shipped with all paths broken).

## Main (`claude/v0.1-restore`)
- DESIGN up to **A248** (cast redesigned for variety, pincer mouths, ambient octopus; owner "yes to all").
- Merged 2026-12-21 on the owner's "merge them": `fix/editor-pass-2` (ED-2) and `art/parts-all` at a770fa8d (twelve parts, proportion heuristic for head parts, seams, species looks, draw calls 381 vs 515, skull mouths present but off: `Exemplars.NEW_MOUTH`).
- Suites on that exact tree (run on the identical branch `integrate/all-fixes` by Codex, mouth off and on): godot-test 4848 / 4880, studio 56,577, nest-edit 20 + 16, editor-exit, play 251, first-quest 27 (tick 7398, hash 842cb0e89089d1c4), proof 13 stages: all exit 0.
- Package on disk is OLD: `cpore-wt/alpha-rest/build/ship/primigenia-linux/` (before the editor pass and the parts).

## In flight (restart the ones that died: each keeps a Handoff in its result note)
| Worktree `cpore-wt/…` (branch) | Who | Task | Owner's words it answers |
|---|---|---|---|
| `all-fixes` (`integrate/all-fixes`) | Sonnet | main + Codex's welded-mouth editor fix (anchor follows the skull, per-eye picking, jaw driven in bite/eat/sing: committed) + parts round 3 (size rules for every part family, 0aba40d9); run all suites mouth off/on; build two Linux packages: old mouth, and `primigenia-linux-bocas` with skull mouths on; result `all-fixes-result-2.md` | "puedes cargar todos los fixes en el siguiente juego?" |
| `mouth-teeth` (`art/mouth-teeth`) | Sonnet | Teeth, nose, lower jaw on the eight skull looks; generic look validator `make eval-teeth` (`tools/eval/eval_looks.py`, rules per family); page `build/parts-review/dientes/` | "I don't know if I like the teeth and nose of the merodeador"; "validation on how teeth should look"; Pastor "lower jaw needs a little work" |
| `ears` (`art/ears`) | Sonnet | `oreja` as a real ear, a family of looks, rules; page `orejas/` | "not have them just like two flaps" |
| `eyes` (`art/eyes`) | Codex (pid file `codex-eyes.pid` in the scratchpad; it cannot commit) | Orbit, lids, pupil kinds, stalk eyes, rules | "gpt can take a little care on the eyes" |
| `feet` (`art/feet`) | Sonnet | `zanca` running leg + three feet (ratite, paw, cloven), Reptante's finger edges only, limb rules; uses scans if they arrive; page `patas/` | "corredor feet doesn't look very good"; Reptante foot "good… more care on the edges of the fingers" |
| (no repo) | Sonnet research | CC0 / CC BY scans of claws, feet, hands, hooves to `~/Desarrollo/cpore-refs/scans/limbs/` + `SOURCES.md`; RESOURCES text in the scratchpad | "actual claws or hands in stl that we can deform" |
| `look-tuner` (`tools/look-tuner`) | Sonnet | "Taller de aspecto": sliders for mouth looks, per-species looks and proportion rules, saved to `godot/data/looks/overrides.json`; guide `docs/guides/taller-de-aspecto.md`; answers whether the nest editor can open a valley species | "how can I edit the blobs myself?" |
| `species-1` (`art/species-variety-1`) | Sonnet | SP-1: Rondo, Zanco (biped, approved: "zanco is cool"), Espinodo, Garfio as four different animals, look only; second lineup pending (Zanco beak sized to the head with its base buried; Rondo a real ball; Garfio a real hunchback); page `especies-nuevas/` | "we are repeating the same creature format… be more creative" |
| `spine-vertebrae` (`fix/spine-vertebrae`) | Codex (`codex-spine.pid`; cannot commit) | Many short vertebrae; no circular direction handle: drag a vertebra and the chain follows; thickness by scroll | "each column segment should have a small length"; "we shouldn't be able to change the direction of the spine with a circle cursor" |

**Follow-ups already owed:** vertebra size must NOT grow with thickness (owner: scrolling changes thickness "but it doesn't increase vertebra size": Claude's reading, unconfirmed; the Codex brief said the opposite) → second run on `fix/spine-vertebrae`. Every creature: a part's base and inner borders stay inside the body. Acechalunas keeps its `jaw_nipper` (no croc skull).

## Queued (briefs on main)
1. `docs/briefs/species-octopus.md` (OCT-1): ambient pond creature "Remansa", after SP-1 (A248.5); first step checks the greybox pond really holds water.
2. `docs/briefs/species-serpent.md` (SP-2): ambient snake "Sesgo" with follow-the-head motion (the game's legless gait only slides, pivots like a door and hovers: H5). Owner asked "can we have some worm or snake in alpha?"; four questions asked, not answered; Claude said it would start it with the recommended answers when a slot frees unless told otherwise.
3. Stage 2 of `docs/plans/species-variety.md` (the other species and starters A to D).
4. X clips: redo after the species change (`cpore-wt/parts-clip`, `tools/media/x_clips.py` uncommitted there).
5. When branches finish: merge order teeth → ears → eyes → feet → spine → species (all touch `godot/creature/`; expect conflicts in `creature.gd`, `part_proportions.gd`, `exemplars.gd`, `tools/eval/looks/`). Merging needs the owner's OK per batch.

## Review pages for the owner (local, not committed)
`cpore-wt/parts-all/build/parts-review/criaturas/index.html` (15 creatures; owner is commenting by number), `…/turntables/index.html`, `…/blender/criaturas.blend` (shapes only: no skin pattern), `cpore-wt/fixes-after/build/fixes-review/index.html` (before/after of the fixes; paths fixed), `cpore-wt/species-1/build/parts-review/sp1/lineup-side.jpg`.

## Waiting on the owner
- **GPU power cap**: RTX 5060 held at 15 W of 60 (`nvidia-powerd` disabled): `sudo systemctl enable --now nvidia-powerd`, then re-measure frame rate.
- Snake questions (SP-2). Which skull mouths to switch on, after the teeth rework. Per-creature comments (so far: Merodeador cranium good, teeth and nose not; Pastor good, lower jaw; Reptante cranium and foot good; Corredor feet bad; Acechalunas mouth as it was; Zanco new body good).
- Caldera (`island/isl-c-caldera`, do not merge): climbing costs stamina, or widen the grip gap, or accept the fence (`isl-c3-result.md`).
- Refuse a body without mouth or legs in the editor? A spine reference video if they have one.
- Older: starter two or four legs; what eyes give; raider mound without dashing (A243.5); first-loop pacing windows; design notes; repository public or private; `ci/actions` branch; menu images' origin; name in credits; itch account; Windows tester; feedback address; CBMC and rcedit installs.

## What nobody has checked
Nothing since 2026-12-19 has been judged on the GPU at full power; no new part, mouth or species body has been seen in the running game; no Windows PC has run the package.

## Leftovers to remove (`git worktree remove --force`)
`_ev3-pkg-dbc582f1`, `turn-base`, `prop-base`, `parts-all-base`, `parts-clip-main`, `fixes-before` (keep `fixes-after`, `parts-clip`, `parts-all` while their pages are in use).

## Next free ids
Decision **A255**. Events next free **44**; snapshot next free 27. CP_STAGE_VERSION 10 on `rules/espinodo-starter` (A251, SP-1). First-quest replay tick **8371**, hash `70589d78ff8dd7a9` (was 7398, `842cb0e89089d1c4`). Terrain version 5. Tracker tests to add: **ED-2, SP-1, SP-2, OCT-1**; results to write on PART-1/2, ISL-B/C, QA-1.

## Session gotchas
- Owner launch (only when asked), package: `cd <package dir> && DISPLAY=:0 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only ./primigenia.x86_64`.
- Two `make godot` builds at once break the shared godot-cpp build: use a private copy via `GODOT_CPP` (`all-fixes-result.md`).
- A suite failure under load is rerun alone before it counts; capture exit codes and the "checks, failures" line, not `tail`.
- Codex: `codex exec -m gpt-6.3-astra -s workspace-write --add-dir /home/diego/Desarrollo/cpore/.git "<brief>" < /dev/null`; it cannot commit (Claude commits) and cannot be messaged mid-run.
- Kill only recorded pids. Tracker slug `4cd80776-895d-4b53-b4ab-284c1e45bf6c`, collection `tests`. Run `python3 tools/decisions/check.py check` before committing the register.
