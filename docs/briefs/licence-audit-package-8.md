# Licence and credits audit of what package 8 ships

Decisions: A249.3 (only CC0, public domain and CC BY; nothing taken from commercial games or films, not even as reference), A264 (the alpha is published privately, later), A276 (music). Tracker test: **AL-27** (the package's credits are complete). Pillar: none; this is a check before publishing, step 5 of the road in `docs/STATUS.md`.

**Read only. No worktree, no branch, no Godot run, no download, no web request.** Read the tree of `integration/alpha-candidate-6` at commit 20668191 through git from `/home/diego/Desarrollo/cpore` (`git ls-tree -r`, `git show <commit>:<path>`, `git log`): another agent is working in that branch's worktree, so do not read files from the worktree and write nothing anywhere. The report is your final message.

## The question
For every file the exported game would ship that is not code we wrote: where does it come from, under which licence, and does `tools/ship/CREDITS.txt` carry its line?

## Steps
1. **What ships.** From `godot/export_presets.cfg` (include and exclude filters), `tools/ship/build.sh` and `tools/ship/package.sh`: which folders and file kinds go into the package. Say what you could not determine without running the export.
2. **The assets.** Every shipped file that is not `.gd`, `.gdshader`, `.tscn`, `.tres`, `.cfg` or `.import`: sounds, pictures and textures, fonts, models, data tables that hold measurements (`craneo.gd` holds skull measurements: treat the measurement tables as assets), icons, the bundled libraries. Group by folder; do not list 500 files one by one where a folder has one origin.
3. **Origin of each group.** Evidence in this order: `tools/ship/CREDITS.txt`; `docs/RESOURCES.md`; the commit that added the file (`git log --diff-filter=A --format='%h %ad %s' -- <path>`); the brief or result note that mentions it; a script in the repo that generates it (then it is ours: name the script). Do not guess: "unknown" is an answer.
4. **Licence and credit line.** For each group: licence, whether it is one we accept, whether CREDITS has the author, the title, the source address and (for CC BY) the note that we changed it.
5. **The other direction.** Each entry of `tools/ship/CREDITS.txt`: is the thing it credits still in the tree? An entry for something that is gone is noted, not removed.
6. **Known to check by name:** the giant's head (caribou and moose skulls, a horse jaw, CC BY 4.0); the fifteen sounds in `godot/audio/sounds/` said to be CC0; the fonts; the icon set (Lucide); the skull measurements said to come from scans (tracker D-43 is open on whether measurements from scans we may not use can stay: list which measurement tables rest on which scan, and which of those scans are on the accepted list in `~/Desarrollo/cpore-refs/audit-2026-12-24/` if that folder's keep list says so; read only there).
7. **Privacy.** Any personal name or address that the package would carry (credits, README, metadata, test data): list where. The owner decides about their own name (tracker D-52).

## The report
- First line: how many groups, how many are fine, how many lack a credit line, how many are of unknown origin, how many carry a licence we do not accept.
- One table: group (path), count, origin and evidence, licence, accepted or not, credit line present or what is missing.
- Then three short lists: must be fixed before publishing; should be fixed; could not be determined and why.
- Plain words, no file dumps. State what you checked by reading and what you only inferred.
