# Licence and credits audit of what package 8 ships (2026-12-26)

Brief: `docs/briefs/licence-audit-package-8.md`. Tracker: AL-27, D-65, D-66. Made by a Sonnet agent, read only, on the tree of `integration/alpha-candidate-6` at 20668191. No export was run, so "what ships" comes from the export settings. Licences are as the repo and the audit of 2026-12-24 record them; nothing was checked on the web. Claude checked one finding by hand (the far-island file, below) and has not checked the rest.

**Counts: 17 groups. 12 are fine, 2 have a credit line that needs a small fix, 1 lacks a credit line, 1 is of unknown origin, and 1 (the fonts) is credited but under a licence outside the accepted list.** By the letter of that list the Godot engine (MIT) and the compiler libraries are outside it too.

| Group (path) | Count | Origin and evidence | Licence | Accepted? | Credit line |
|---|---|---|---|---|---|
| Downloaded sounds, `godot/audio/sounds/` | 15 | Kenney, Delta12 Studio, mikeask, Spring Spring and others; `CREDITS.txt` and the folder's own credits file | CC0 | Yes | Present |
| Creator sounds (`creator-*`), same folder | 3 | Ours, made by `tools/creator/make_sounds.py` | Ours | Yes | Not needed, but `CREDITS.txt` says "All files CC0" and does not mention them |
| Fonts, `godot/ui/fonts/` | 3 fonts, 2 licence texts | Alegreya and Alegreya Sans | SIL Open Font License 1.1 | **Not on the list** (it does allow bundling) | Present, with full text |
| Icons, `godot/ui/glyphs/` | 57 | Our own drawings, not Lucide (recorded as not installed); source table `docs/godot/ui-mockups/kit.js`; only a few compared | Ours | Yes | Not needed |
| Cliff textures, `godot/game/textures/photo/` | 2 | ambientCG, 8 materials | CC0 | Yes | Present |
| Ground and bark, `textures/ground/`, `textures/paint/` | 4 | Poly Haven | CC0 | Yes | Present |
| Planet and galaxy maps, `game/planet/tex/`, `game/menu/tex/` | 7 | Ours, `bake_planet.gd` and `bake_galaxy.gd` | Ours | Yes | Not needed |
| **Menu pictures, `godot/game/menu/art/`** | 6 | **Unknown.** A brief calls them "the owner's arc art"; added 2026-11-19 with the stage picker; no script or tool recorded | Unknown | **Cannot say** | Only the blanket "our art is CC BY 4.0" |
| App icons, `godot/icon.png`, `icon.ico`, `tools/ship/primigenia.png` | 3 | Ours, `tools/ship/icon/make.py` from a render of our creature | Ours | Yes | Not needed |
| Body part models, `godot/creature/assets/parts/*.glb` and their lists | 24 | Ours, `tools/blender-mcp/sample_parts.py` | Ours | Yes | Not needed |
| Baboon jaw sections and surface detail (`papio_*`) | 2 | Smithsonian scans | CC0 | Yes | Present |
| Dog upper jaw sections (`dog_sections.gd`) | 1 | NIH 3D scan 3DPX-000282 | Public domain | Yes | Present |
| Skull and jaw measurements (`craneo.gd`, `mouth_looks.gd`) | several tables | Scans listed below | CC BY and CC0 | Yes | Present, with small gaps |
| Heron proportions (`beak.gd`, Zanco) | 1 model | Pigcraft's grey heron | CC BY | Yes | Present; says only measurements were taken |
| Our data: creatures, islands, quests, moves, lab and scenario files | about 200 | Ours (inferred from location and history, not file by file) | Ours | Yes | Not needed |
| Godot 4.7.2 and godot-cpp | 2 | Engine and bindings | MIT | Not on the list (normal for software) | Present, but the engine's own third-party notices are only a web link |
| **Compiler libraries built into our game library** | at least 3 | The C++ and Windows runtime libraries from gcc and llvm-mingw (`ship-first-build-result.md`) | Their own software licences | Not on the list | **None** |

## Skull measurement tables (for tracker D-43)
Every scan below is on the keep list of the audit of 2026-12-24 with an accepted licence.

| Look | Skull outline from | Lower jaw from |
|---|---|---|
| Cat | Auckland Museum lion | Ranges from the hyena, standing in |
| Hyena | Dundee brown hyena | Same scan |
| Omnivore | Norgeot bear | Same bear |
| Horse | Horse skeleton (the Sketchfab author named in `CREDITS.txt`) | Same skeleton |
| Big grazer (Rondo) | Norgeot young elk | Horse, marked as temporary |
| High browser | Norgeot moose | Horse |
| Giant | Norgeot caribou and moose | Horse |
| Ape | Smithsonian gorilla | Ranges from the omnivore scans |
| Lizard | Smithsonian Komodo and Purussaurus | Komodo and T. rex ranges |
| Boar | Smithsonian babirusa and Archaeotherium | Babirusa |
| Rodent | Norgeot beaver | Horse ranges |

The jaws removed on 2026-12-23 have not come back: the picture is gone and the corrected jaw numbers are in place.

## Credits for things that are gone
Every credited asset checked is still in the tree, with one exception: the "Creature Creator mesh port" line, while `docs/CREATOR_ATTRIBUTION.md` says that code is not part of the Godot game.

## Privacy
- The owner's full name is in `tools/ship/CREDITS.txt`, in the MIT copyright line; the only place found in what ships (tracker D-52).
- Other personal names are authors' credits, including artist tags inside the sound files.
- No email address found. Home folder paths appear only in build files that do not ship. The built binaries were not checked.

## Must be fixed before publishing
1. **Menu pictures:** say how they were made and with what outside material, or take them out [D-65]. Three of the six were looked at (cell, creature, space): they look like 3D renders of our own creatures, which does not show where textures or other elements came from.
2. **Fonts and software:** accept the Open Font License, MIT and the compiler libraries' licences as exceptions in writing, or replace the fonts [D-66].
3. **Compiler libraries:** add their notices to `CREDITS.txt`, at least the mingw-w64 one for Windows. That this one requires it is the auditor's own knowledge, not checked.

## Should be fixed
1. Ship Godot's third-party notices in the package instead of only a link.
2. Give the Archaeotherium skull its source address and institution (the keep list says Smithsonian).
3. Add badger and skunk to the Norgeot line: `mouth_looks.gd` names them as measured references for the omnivore mouth.
4. Mention the three creator sounds as our own; reword the mesh-port line.
5. Add a Copernicus attribution line, as the earlier audit suggested: its elevation data was used to calibrate terrain; no file of it ships.
6. `docs/PART_INSPIRATION.md` says the part designs drew on Spore wiki and guide pages. No Spore file was imported; whether that reading counts as "reference" under A249.3 is the owner's call.
7. Seen on the way, not licence matters:
   - Both readmes still say "TO DO / PENDIENTE" where the feedback address goes (waits on D-52, D-46).
   - **`godot/game/stage/cine/far_island.bin` is not exported.** Confirmed by Claude: both export presets include only `*.json,*.isl,*.txt` beside the resources, and `cine_far.gd` reads the file with `FileAccess.open`. The closing image would lack the far island in the package. Passed to the package 8 agent on 2026-12-26 with a request for a ship check that catches any such path.

## Could not be determined
- **Exact package contents:** no export was run; the last recorded file list predates the cinematics.
- **Licences on the authors' pages:** no web access. The Kenney footstep sounds came through third-party mirrors. Some sound files are tagged with another name than the credited studio.
- **Right to license some uploads:** the earlier audit questions whether the low-poly skulls' author could license skulls scanned at a university, and whether the T. rex and heron uploaders own their models (D-43).
- **Hand-set numbers:** `tools/eval/looks/skull-base.json` holds palate and jaw widths "shaped by hand" before the measured skulls; what they were judged against is not recorded.
- **Borrowed shader techniques:** comments cite two shader authors; they read as ideas rather than copied code, but were not compared with the originals.
