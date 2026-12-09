# Brief SHIP-1: the first Windows and Linux build

Deadline plan: `docs/plans/alpha.md` first section (A221): the alpha is live on itch.io by 2026-12-20; this build task is first because no export has ever been made. Pillar: none (shipping). Tracker test: **SHIP-1 A build that starts on Windows and Linux**. Pass: one command produces both builds from a clean checkout; each starts, reaches the island and runs 60 s without an error; sizes and start times reported.

## State today (checked 2026-12-07)
Godot 4.7.2.stable. Only `godot/bin/libcpore.linux.template_debug.x86_64.so` exists. No `godot/export_presets.cfg`. No export templates in `~/.local/share/godot/export_templates/`. No mingw (`pacman -Q mingw-w64-gcc`: not found; `sudo` needs a password, so you cannot use pacman). `wine-staging 11.21` is installed. No `butler`. Disk: 36 GB free (97 % full): check before each download and stop under 15 GB.

## Installs (owner approved these, A221.6; nothing else; all in the user's home, no sudo)
1. Godot **4.7.2-stable export templates** from the official Godot release (GitHub `godotengine/godot` releases, the `.tpz`), unpacked to `~/.local/share/godot/export_templates/4.7.2.stable/`. Verify the published checksum.
2. A Windows cross-compiler without sudo: if `x86_64-w64-mingw32-gcc` is on PATH, use it; otherwise download the official **llvm-mingw** release for Linux x86_64 (GitHub `mstorsjo/llvm-mingw`) into `~/.local/opt/llvm-mingw/` and use it by full path. Verify the checksum if one is published.
3. **butler** (itch.io's uploader) from itch's official download (`broth.itch.zone/butler/linux-amd64/LATEST`) into `~/.local/bin/`. Do **not** log in and do **not** upload anything: uploading needs the owner's go and the owner's account.
Record each download's URL, version, size and checksum in the result note. Use a generic User-Agent; send no personal data.

## Build
1. Release builds of the GDExtension for Linux and Windows x86_64 (`template_release`), including godot-cpp for each target (see how `make godot` builds it today; a codex note says godot-cpp may need a copy outside the repo). Update `godot/cpore.gdextension` with the release and Windows entries. Keep the debug Linux build working.
2. `godot/export_presets.cfg` with two presets, "Linux" and "Windows Desktop" (x86_64, embedded pck or pck beside the exe: choose and say why; exclude devtools tests, `docs/`, evidence and `feedback/` from the pack; keep whatever the game loads at run time, such as `data/`, lore, rule cards if the game reads them). No secrets, no personal names in the presets or the exe metadata (company and product name: "Primigenia", version `0.1.0-alpha`).
3. `make ship` (or `tools/ship/build.sh`): from a clean tree builds both extensions, exports both presets headless (`godot --headless --export-release`), and writes `build/ship/primigenia-linux/` and `build/ship/primigenia-windows/` plus a zip of each. `build/` stays untracked.
4. `tools/ship/upload.sh`: a butler push script with the channel names (`linux`, `windows`) and a `--dry-run` default; it refuses to run without an explicit `--yes-upload` and an itch target passed by the owner. Not executed in this task.

## Prove it
- Linux build: run the exported binary (not the editor) under software GL with `xvfb-run`, `--audio-driver Dummy`, `timeout`, `nice -n 10`; it must reach the island (use the game's own fast or test hooks if the export keeps them; otherwise a start-up log line) and run 60 s with no script error and no missing-resource error. Report start-up time and the log's error count.
- Windows build: the same under **wine** (owner: "use wine if needed"), with a fresh `WINEPREFIX` under the scratch dir, software rendering (`--rendering-driver opengl3`, and try `--rendering-method gl_compatibility`; say which renderer the shipped game will use on real hardware and whether wine could run it). Report what runs and what does not; a wine-only failure must be told apart from a build failure (for example by checking that the extension DLL loads and its entry symbol resolves).
- Determinism spot check: the same seed and scripted inputs give the same world hash on the Linux release build as on the debug build; try the same on the Windows build under wine and report the result (a difference is a serious finding: report it, do not hide it).
- Sizes of both zips; list of the 20 largest files in each pack.
- A clean-checkout run of `make ship` (fresh `git worktree` or `git clone` of your branch into the scratch dir) to prove nothing depends on files only on this machine, apart from the three installs above.

## Rules
`AGENTS.md` applies in full. Worktree `/home/diego/Desarrollo/cpore-wt/first-build`, branch `ship/first-build`. The GPU is the owner's: software GL only. Kill only by recorded pid; never `pkill`/`killall` (wine leaves `wineserver` and helper processes: record their pids, or run each wine session with its own `WINEPREFIX` and end it with `wineserver -k` **for that prefix only**). No pushes, no uploads, no logins, no installs beyond the three listed. Never commit build outputs, templates or toolchains. Commit WIP before stopping. Write `docs/briefs/ship-first-build-result.md`: what was installed, the commands, sizes, start times, what failed, what is unverified, and what the owner must do by hand. Do not merge.
