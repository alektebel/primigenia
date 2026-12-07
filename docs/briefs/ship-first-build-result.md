# SHIP-1 result: the first Windows and Linux build (2026-12-07)

Branch `ship/first-build`. Tracker test SHIP-1 stays open until the owner marks it (the owner must still run it on real hardware, see the last section). Not merged.

## Installed (owner-approved set, all in the user's home, no sudo)
| What | Source | Version | Size | Checksum |
|---|---|---|---|---|
| Godot export templates | `github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz` | 4.7.2.stable | 1 281 349 702 B download; only the x86_64 Linux and Windows templates (release and debug) plus `version.txt` and `icudt_godot.dat` unpacked, 348 MB, to `~/.local/share/godot/export_templates/4.7.2.stable/` | SHA-512 `ca4d71c4...ccb84079` matches the release's `SHA512-SUMS.txt` |
| llvm-mingw (clang 23.1.7, UCRT) | `github.com/mstorsjo/llvm-mingw/releases/download/20261202/llvm-mingw-20261202-ucrt-ubuntu-22.04-x86_64.tar.xz` | 20261202 | 84 052 328 B download, 621 MB unpacked in `~/.local/opt/llvm-mingw/` | SHA-256 `a6e2251b...2802b` matches the digest GitHub shows for the asset |
| butler | `broth.itch.zone/butler/linux-amd64/15.32.0/archive/default` | v15.32.0 | 10 734 695 B zip; `butler`, `7z.so`, `libc7zip.so` in `~/.local/bin/` | itch publishes none; zip SHA-256 `2335971394ef6596f95ded0833e85ee28755e13761716ef4c91d6b11f69162f5` recorded, **not verified against the publisher** |

Disk stayed at 35 GB free (the unpacked archives were removed). Downloads used a generic User-Agent. No login, no upload, no push. No mingw was on PATH and `pacman` needs sudo, hence llvm-mingw.

## The one command
`make ship` (runs `tools/ship/build.sh`, about 1 min warm, 1.5 min from a clean clone). It does:
1. Linux: `libcpore.a` (gcc, `-include tools/ship/glibc_compat.h`) then the GDExtension `template_release`.
2. Windows: `libcpore.a` with `x86_64-w64-mingw32-clang` (`make BUILD=build/ship/win CC=... AR=llvm-ar`) then the GDExtension `platform=windows use_mingw=yes use_llvm=yes`.
3. The debug Linux extension for the editor (the export parses scripts with it) and `--import`.
4. `godot --headless --export-release "Linux"` and `"Windows Desktop"`.
5. `build/ship/primigenia-linux/`, `build/ship/primigenia-windows/` and a zip of each (`tools/ship/zipdir.py`, keeps the exec bit; no `zip` binary on this machine).

Dependencies outside the repo (same as `make godot` had): godot-cpp at `/home/diego/Desarrollo/cpore-wt/_agent/godot-cpp` (copied to `build/ship/work/` so the shared tree is never written), the scons venv next to it, plus the three installs. Override with `GODOT`, `GODOT_CPP`, `SCONS`, `MINGW_BIN`.

Changes to existing files: `Makefile` (`ar` became `$(AR)`; `ship` target), `godot/extension/SConstruct` (env vars `CPORE_LIB`, `CPORE_FORCE_INCLUDE`, `CPORE_PREFIX_MAP`; the glibc shim), `godot/game/main.gd` (`--ship-check` hook). `godot/cpore.gdextension` already had the release and Windows entries; unchanged. The debug Linux build still works (`make godot`; step 3 builds it too).

## Findings that shaped the build
- **glibc.** A release `.so` built on this machine (glibc 2.43) imports `sqrtf`, `log10f`, `atan2f` at `GLIBC_2.43` and `strtoul(l)` at 2.38. It would fail to load on Ubuntu 22.04 and Debian 12. `tools/ship/glibc_compat.h` (force-included) pins them to `GLIBC_2.2.5`; `tools/ship/glibc_shim.c` supplies `__isoc23_strtoul` (it came from the static libstdc++). The shipped `.so` now needs at most **GLIBC 2.35**. Not run on any other distro: checked with `objdump -T` only.
- **Windows runtime.** The DLL imports only `KERNEL32` and the `api-ms-win-crt-*` UCRT forwarders (Windows 10+, no extra redistributable); libc++ is linked statically. Entry symbol `cpore_library_init` is exported.
- **Builder path.** The first binaries carried the builder's home path (`__FILE__` in godot-cpp asserts). `-ffile-prefix-map` fixes it; the build script warns if the home path reappears. The Godot templates and the pck contain no user name. The only `/home/` strings left in the DLL are llvm-mingw's CI paths.
- **Pck beside the exe, not embedded**, because the extension library must sit next to the exe anyway, the exe stays a byte-identical stock template (fewer antivirus surprises on Windows) and butler's patches stay small. The two pcks are byte-identical.
- **Pack filters.** `include_filter="*.json,*.isl,*.txt"` (the game reads those as plain files); `exclude_filter` drops `tests/`, `*/tests/*`, `*/test/*`, `*.py`, `*.mjs`, `*.js`, `*.md`, `*.log`, `*.cpstate`. `docs/`, evidence and `feedback/` are outside `godot/` and never enter the pack. `devtools/` stays because `Dev` is an autoload and `--fast` lives there. No test file is in the pck (checked by listing it). Release exports ignore `--script`, so the self-check is a `--ship-check` hook in `main.gd`.
- **Exe metadata not set.** Setting company, product name and version in the Windows exe needs `rcedit` (a Windows tool run under wine), which was not on the approved list. The preset holds the strings (`Primigenia`, `0.1.0-alpha`) with `modify_resources=false`; the exe still shows Godot's own metadata and icon. Owner decision if wanted.
- The game's user directory is `~/.local/share/primigenia` (`custom_user_dir_name`): an exported build run by the owner shares saves and the terrain cache with their dev runs. My runs used `XDG_DATA_HOME` in the scratch dir.

## Sizes
| | Linux | Windows |
|---|---|---|
| zip | 141.4 MB | 151.1 MB |
| folder | 189 MB | 223 MB |
| exe (stock template) | 73.5 MB | 109.3 MB |
| `primigenia.pck` | 122.8 MB (same file) | 122.8 MB |
| extension | 1.26 MB `.so` | 1.43 MB `.dll` |

Largest files (pck, 951 files; the same list for both, plus the exe and extension above): ground_nr 44.74 MB and ground_ah 44.74 MB (BPTC texture arrays), rock_pack 5.59, rock_albedo 5.59, planet_cloud 2.31, meadow.ogg 1.91, planet_geo 1.43, bark_pine 1.40, bark_broad 1.40, primigenia-3d-05-industry 0.97, planet_lights 0.96, primigenia-3d-04-realm 0.89, -03-band 0.89, -02-creature 0.87, -06-space 0.84, -01-cell 0.82, planet_normal 0.65, planet_cover 0.51, planet_detail 0.49, Alegreya-Italic 0.25. The two ground arrays are 73 % of the pck and do not compress further; they dominate the download.

## Proof
All runs: software GL (llvmpipe), `--audio-driver Dummy`, `timeout`, `nice -n 10`, a private `Xvfb`, user dir in the scratch folder. The machine was loaded by other agents, so times are slow and noisy. `--fast` after `--` skips the menu straight to the island.
- **Linux exported binary** (`primigenia.x86_64 --rendering-driver opengl3 -- --fast`): fresh user dir (terrain cache built) reached the island, first lit frame at 39 s after launch, `island entry` 19.8 s after `goto_island`; warm cache 28-35 s (island entry 17.7-18.9 s). Ran 100 s (a 180 s run earlier too), the screenshots at 60-175 s show the valley with the task card, the pack and the nest, 0 lines matching error/script/missing in its stdout and `--log-file`. The only warning is "Could not set V-Sync mode" (software GL). Not run with a human at the controls: nothing moved on screen, only the idle scene.
- **Windows exported exe under wine 11.21 staging** (private prefix in the scratch dir, closed with `WINEPREFIX=<it> wineserver -k`; `--rendering-driver opengl3 --rendering-method gl_compatibility`): started, the extension DLL loaded and `CporeWorld` ran (so the entry symbol resolved), OpenGL 4.6 Mesa llvmpipe, island at 38 s, `island entry` 17.0-18.6 s, ran 110-200 s, 0 error lines. One wine-only warning: "Failed to get SDR white level" (wine has no monitor HDR info). A first attempt shared an X display number with someone else's Xvfb; I switched to a free one and nothing of theirs was touched.
- **Renderer on real hardware:** project default is `gl_compatibility`; `game/render_choice.gd` relaunches once with `forward_plus` + Vulkan when it sees a discrete GPU. Under llvmpipe it correctly stays on compatibility. The relaunch path was **not** exercised (no GPU use allowed), on neither OS.
- **Determinism spot check** (`-- --ship-check`: terrain n=256 seed 1, stage seed 7, 300 ticks of scripted input, same as `test_session.gd`): identical on all three builds, h1 `d27df152dc604167`, h100 `99bb9b84f0812cfd`, h300 `47e0a886f56f6a71`, SHA-256 over all 300 hashes `b8459a4f991aa49be65b86179d78c59e7995194fc4f3e77498f1d01d70e8aa39`: Linux debug (editor + gcc `.so`), Linux release export (gcc, glibc pinned), Windows export under wine (llvm-mingw clang, UCRT libm). Limits: 256-cell terrain and one scripted opening, not a full run; wine runs the real UCRT but not a real Windows kernel.
- **Clean checkout:** `git clone --branch ship/first-build` into the scratch dir, `make ship` from there: success in 88 s, same file list, pck content identical except the `.godot/exported/<hash>` folder names that derive from the project path. Nothing depended on files only in this worktree besides the three installs and godot-cpp. (That clone was at 30f3d6ea; the later prefix-map commit was only re-run in this worktree.)

## Unverified
- No real Windows machine: wine starting is not proof. Not tested: Windows Defender or SmartScreen on an unsigned exe, a real GPU (D3D/OpenGL drivers, the forward_plus relaunch), audio, input, window mode, fullscreen, save and load.
- No real second Linux distro (glibc floor checked by symbol table only), no Wayland, no real GPU.
- Frame rate (software GL says nothing), play beyond the idle island, 60 s of actual play.
- `tools/ship/upload.sh` was syntax-checked and its usage message run; butler itself was only started with `-V`. Its `--dry-run` was not run (it may need a login).
- butler download not checksum-verified (none published).

## Owner by hand
1. Copy `build/ship/primigenia-windows.zip` to a Windows PC (or a friend's), unzip, run `primigenia.exe`; check it reaches the island, runs a few minutes, sound works, and tell me what SmartScreen shows. Same for Linux on one other distro if easy. Then mark SHIP-1.
2. Decide on the exe metadata and icon (needs `rcedit` via wine: one more install) and on code signing (none planned).
3. Create the itch.io account and game page; run `butler login` yourself; then `tools/ship/upload.sh <user/game>` (dry run), and with `--yes-upload` only when you say go. Channels are `windows` and `linux`.
