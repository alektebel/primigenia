# Brief SW-1: the song duel in the open world (owner notes 20261130-191314-29c95e and 20261130-191402-b861af; A192, A193)

**Pillar:** 1 (befriend or kill, both fun). **Tracker test:** the song-world test (owner: B near a Zanco, it stays and you sing to it until it bonds). Builder: Sonnet 5.5. Worktree `/home/diego/Desarrollo/cpore-wt/song-world`, branch `game/song-world`.

## What the owner said
- "The zanco creature just gets farther even though I'm singing, it should feel like a combat."
- "There is no animation whatsoever for singing ... it should feel a little like guitar hero / synthesia ... as well as dancing and the others."
- The screenshot still showed the old 1-4 beat UI (sing, dance, charm, pose on a beat bar) in the open world.

## What changed
- **C (core/src/stage_song.c, reused, not copied).** Any species with a song is engaged by song mode: the nearest calm singer within 16 m stops, faces you and is drawn in to an 8 m ring; it holds there like a face-off and does not leave while the song is on. It is released when you walk 22 m away, run, bite, or three misses make it walk off. `singer_species` (Rondo only) became a species table: beat, phrase length, favourite lane and what it wants. The motif is a hash of (seed, species). Lanes 3 (dance step) and 4 (show-off) are judged like notes and pay the species' liking for dance / show-off. No snapshot or event change (the table is stateless): snapshot 21 and event 39 stay. Tests LT9a-e in `tests/test_song.c`.
- **Godot.** `ui/song_duel.gd` (keys, events, animation cues, voice), `ui/song_highway.gd` (the Guitar-Hero highway). B, Tab or a number key near a singer starts the duel; the old 1-4 petals and beat ring are hidden for it.
- **Animations** (`godot/actions/data`): `throat_pulse` (head up, mouth open, tail flick per note), `listen`, `dance_step`, `show_off`, plus the existing `sing_stance`, `mirror`, `bond_hop`. Bodies without a jaw, mouth, crest or tail fall back through variants.

## Species with a song, and the ones without
| Species | Beat | Notes | Wants |
|---|---|---|---|
| Rondo | 600 ms | 3 | song |
| Zanco | 400 ms | 4 (one dance gem) | dance |
| Espinodo | 500 ms | 3 (one show-off gem) | show-off |
| Garfio | 700 ms | 3 star gems | show-off only (hostile unless pacified, so not engaged) |
| Acechalunas | 900 ms | 4 | song |
| Babosa, Brujula, Corona | - | - | **no song: they keep the old 1-4 beat UI** (a slug, a star and a filter feeder have no voice) |

The nest leader's call (first-loop beat 3, "answer with 1-4") and own-species recruit stay as they were.

## Gates
`make test` (known: routes seed 7 shard-2), `make godot-test`, `make godot-devtools-test`, `make song-test`, first-loop e2e seeds 1/7/42. Evidence: `make godot-song-world-evidence` writes `docs/evidence/song-world/`.
