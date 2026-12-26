# Candidates for the owner's ear (A266.2, tracker AL-15)

Not used by the game: `.gdignore` keeps this folder out of the import and of the packages. Every file is synthesised by
`tools/media/sound_ear/make_candidates.py` (sines and filtered noise, fixed seed); no recording and no download. CC0 1.0 like the rest.

| Files | Instead of |
|---|---|
| `bite-b.ogg`, `bite-c.ogg` | `../hit.ogg` |
| `note-b-0..3`, `note-b-wrong`, `note-c-0..3`, `note-c-wrong` | the notes that `call_notes.gd` makes with code |
| `giant-b.ogg`, `giant-c.ogg` | `../aggro.ogg` at half speed |

What each one is and which letter it has on the page: `docs/briefs/sound-ear-result.md`. The ones that are not chosen are deleted when the choice is applied.
