# FL7 + AL-3 result — 2026-11-27

Implemented in `sim/first-loop-7`, uncommitted. Tracker FL7 still needs owner confirmation. STATUS.md is unchanged; main is already an ancestor of this branch.

A174/AL-3 supersedes FL7's older two-followers/one-free-slot arrangement: **three active companions** hatch with the player. Befriended grazers wait until death or disband frees a slot.

## Implementation

- Opt-in C family setup: three authored positions from `stage_setup.gd`, after the island roster, inside the HOME nest's 11 m circle. Same player profile/body and logical lineage; bonded from birth, nearest first in the shared slots. No family means no legacy hash changes. Family uses existing AI only as a behavior projection; it gets the player's combat loadout and no template discovery, kill/progression credit or template weapons.
- Evolution creates the new generation's three allies in the family reserve, leaving the cousin budget available. A death removes the live HOME member and slot permanently within that generation; evolution creates new-generation allies in the reserved indices. Names depend on seed, index and generation.
- `CP_STAGE_RECRUIT` **22** toggles recruitment/disband within 15 m, with full/range/bond/fight refusals; disband preserves the bond and returns the companion home. Existing events **32/33**, new leave reason **7**, new error **-29**. FL3's named integration hook remains a stub.
- Right-side Godot panel: actual creature portraits, C health bars, named siblings, three shared slots, empty-slot guidance and send-home buttons. Recruit verb on **U** (camera C and future gifts 5–8 remain available). ES/EN copy and key legend included. Pointer press scale 0.97, 120 ms ease-out; keyboard changes are immediate. The old loop retains `family.gd`.
- The nest e2e is a gate again: break, pua, the specific +25 DNA reward event, and every survivor gone. It distinguishes the nest reward from kill/exploration DNA and allows the existing 900-tick survivor limit. The bot brings the enemy toward its allies during the unchanged A108 join delay. The second four-note grazer call now tests waiting, panel disband, recruit into the freed slot, and HOME recall, through replayable inputs.
- **Snapshot 18 is extended while still unreleased**, as authorized; `CP_STAGE_VERSION` remains 4. All ten bundled `.cpstate` fixtures and their layout metadata were refreshed; their gameplay hashes are unchanged. The Python setup ABI now includes nests and family (18,920 bytes), with smoke coverage for the actual family/reset/disband path.
- The legacy soak explicitly selects `first_loop=false` on Star massif and waits for worker startup by wall time; the old frame-count wait expired before startup in headless mode.

## Validation

Tests began red on the missing C API. Later regressions caught expanded-setup RNG consumption, family/template progression contamination, and the stale ctypes allocation. Final evidence: [fl7-validation.txt](../evidence/first-loop/fl7-validation.txt).

| Gate | Result |
|---|---|
| C pack and nest | Pass; no-family main fuzz hashes; 10,000-tick invariants; three occupied slots; actual companion hits; full/range/bond/fight refusals; disband/HOME recall; evolve/cousin capacity; permanent death over 20,000 ticks; snapshots every 50 ticks through disband and recruit |
| Headless `make godot-test` | **2,824 checks, 0 failures** |
| Devtools / actions / play | **1,885 / 478 / 247 checks, 0 failures** |
| Legacy first-quest e2e, seed 1 | **31 checks, 0 failures**, tick 4667, hash `0c0487e5ca922b1a` |
| Headless five-minute soak | **33 checks, 0 failures**, final tick 3024; 109 s wall; median frame 11 ms |
| Python world / social / lineage smoke | Pass, including family allocation, three slots and disband |
| `make test` | Initial run blocked on 32-bit senses; continuation `make -o senses-test test` completes with **only the accepted seed-7 shard-2 failure**. Routes: **294/294, 293/294, 294/294**; every trajectory replayed identically. All other native suites pass |

| First-loop seed | Siblings at tick 0 | Second recruit | Mound broken | pua / nest +25 / survivors gone | Siblings lost | Replay |
|---|---:|---:|---:|---|---:|---|
| 1 | 3 | 1173 | 8110 | Pass / Pass / 5 of 5 | 0 | Same final hash |
| 7 | 3 | 1090 | 6226 | Pass / Pass / 5 of 5 | 0 | Same final hash |
| 42 | 3 | 1306 | 8119 | Pass / Pass / 5 of 5 | 0 | Same final hash |

Each first-loop run is **38/39**, retaining FL4's existing **first-friend pacing** failure: 1152 / 1069 / 1285 ticks, earlier than 1800–3600. FL3 is absent and its hook remains a stub; no artificial delay or removed pacing assertion. All FL7/AL-3/nest/recruit checks pass. These three functional runs do not establish the historical 50–75% population balance band, which assumed two companions.

The initial `make test` hit the same sandbox failure as FL4 when executing the 32-bit senses binary (empty `-m32` hash). Native senses reported 973,122 checks without failure, and gcc O0/O2 hashes matched; the completed continuation uses `make -o senses-test test`. A direct repeat of the 32-bit executable exits **159 (SIGSYS / Bad system call)**. No test was changed to suppress this platform failure.

The software-GL xvfb JPG attempt failed because X11 was unavailable in this sandbox. No `fl7-slots.jpg` was fabricated. The panel still needs visual inspection and owner tracker acceptance. Headless runs retain existing interpolation, camera look-at and teardown diagnostics.

No commits, installs or pushes; no GPU. Changes remain in this tree for Claude review/commit. No STATUS.md edit.
