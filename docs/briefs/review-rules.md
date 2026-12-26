# review-rules: the rules half of the hostile playability review

Branch `rules/review-batch`, from `ui/first-steps` (822a19c1). Owner, 2026-12-22: "Fix em all" (the go for the batch, not for the merge).
Source: `docs/reviews/hostile-playability-2026-12-22.md` (on `claude/v0.1-restore`), items 1, 2, 3, 4, 7, and the stamina cap bug.
Pillar: the first loop of `docs/VISION.md`. Advances the alpha gate of `docs/plans/alpha.md` (a newcomer finishes the prologue unaided and wants to go on).

Every claim of the review was checked in the code first; all six were right.

| | The player's problem | The rule now | Where |
|---|---|---|---|
| R1 | 70 to 90 s of waiting before anything happens | The first scout stands 35 m from the nest at the hatch and sets out on tick 1 | `cp_stage_raid_open` |
| R2 | 100 s of carrying three reeds for 3 s of song | One reed, on the way. Two phrases a friend. The second friend walks up and sings for itself | `cp_stage_grazer_reset`, `herd_singer`, `cp_stage_grazer_motion` |
| R3 | One wrong key loses the herd for 40 s | A miss repeats the phrase at once. Only a bite, or running at a herd that has not taken the gift, scatters it | `missed`, `cp_stage_grazer_danger` |
| R4 | Kill the herd and wait up to an hour | All the missing roles walk in together after 20 s | `herd_walk_in` |
| R5 | Each death makes the next try harder; the third ends the game | While the mound stands: full adult health, and the last egg is never spent. The eggs left are drawn while down | `cp_stage_parts_death`, `ui/egg_row.gd` |
| R6 | Whoever enters a fight tired stays tired | The maximum stamina is the body's own | `enter_tired` |

## A156's three beats, and what is left of each
1. **Slow approach**: unchanged. Walk (Alt) within 12 m of the leader for 5 s; running at the herd before the gift still scatters it.
2. **Favourite food**: one reed, picked on the way in, given once.
3. **Mirror the call**: the long part now. First friend: 3 notes, then the same plus one. Second: 4, then 5.

## Tutorial (changes `first-steps.md`)
Start: **walk** (at the scout) → **bite** (scout at 18 m or carrying the egg). **Look** comes only when the place to go has been out of the picture for 2 s. Zoom, slow walk and goal card steps are gone: Alt is taught at the
herd, where it matters; the card and the mark speak for themselves; the wheel is in Settings.

## Text (A256: every line fights for its existence)
Gone: 6 tutorial lines, "A raider scout is coming for your egg!" (it is in sight, and the card says it), "The reed is growing back". Shorter: the reed, listen and answer goals.
New: "Grazer" (the name on the mark of the second friend; "Herd leader" would be false) and "More grazers are on their way to the herd." (it replaces the line about dawn, which would be false). The eggs left are a drawing.

## Numbers (all STARTING VALUES)
| Number | Value | Test |
|---|---|---|
| `CP_RAID_OPEN_M`, `CP_RAID_OPEN_T` | 35 m, tick 1 | `r1_opening`: egg gone by tick 150 with nobody at the keys |
| `CP_HERD_REED_M` | 18 m | `r2_song`, first-loop runs |
| `CP_HERD_PHRASES` | 2 | `r2_song` |
| `CP_HERD_COME_M`, `CP_HERD_BESIDE_M`, `CP_HERD_PACK_T` | 40 m, 4 m, 30 s | `r2_song` |
| `CP_HERD_TRIES`, `CP_HERD_AGAIN_T`, `CP_HERD_REST_T` | 5, 0.5 s, 5 s | `r3_missed`, `h_wrong_keys` |
| Running at the herd | 30°, 15 m from the leader, 8 m from the others | `test_nest.c` fl4 |
| `CP_HERD_ARRIVE_T` | 20 s | `h_kill_herd` |

Versions: stage 10 → 11, snapshot 26 → 27 (once for the batch; older saves are refused with the message there is). No new event id; beat event 36 has a new kind 7 (a note missed).

## Hostile reproductions, as tests (`make review-rules-test`)
40 wrong keys → a friend within 20 s of playing right. Four grazers killed → a leader and two grazers back within 40 s. Six deaths at the mound → up again after 2 s, full health, one egg left. Five minutes away → nothing lost.
