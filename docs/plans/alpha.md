# Alpha plan

## Ship plan to Sunday 2026-12-20 (owner 2026-12-16, A240; this section wins over everything below)
**Ships:** the valley prologue with the pointer fight (old duel if it is not balanced by Friday), the song duel the game already has, an end card, Linux and Windows builds (Windows marked untested unless someone runs it). **Out:** copy, gift, new song, angry titan, sound organs.

| Day | Work | Owner |
|---|---|---|
| Wed 16 | `game/pointer-3` merged to main; ALPHA-1 pointer fight on in the prologue, bots and bands; ALPHA-2 release clean-up | play the calm raid |
| Thu 17 | review and merge both; first package | play the prologue start to end |
| Fri 18 | fixes from that play; **content closed**; go / no-go on the pointer fight | say if it is fun |
| Sat 19 | release packages, frame rate, page text, licence and AI-use notes | second play, with the package; Windows tester |
| Sun 20 | private upload, download and test | go to upload |

## Ship plan to about 2026-12-23 (owner 2026-12-09, A227; replaced by A240)
**Ships:** the valley prologue with a goal and an end card; one fight style and one bonding style picked in the blob lab (A226), built in C (bite only); Linux and Windows builds; tester notes.
**Rule:** the core loop is minimally playable first. Polish, extra attacks, movement modes and looks come after.
An Opus review (2026-12-09) found the old plan needed about 12 agent-days of game code in 6 days and that only song-world had reached main since 30 Nov; the dates below assume at most 2 game-code tasks land per day.

| Dates | Work | Owner |
|---|---|---|
| 9-10 Dec | blob lab stage 1 (fight styles, 15 attacks); jaw fix; merge bite-beat-1 + eval fix; start bringing first-loop-5 up to main (26 conflicted files) | 20 min in the lab |
| 11-12 Dec | lab stage 3 (bonding styles), stage 2 (movement modes) if an agent is free; first-loop-5 merged; old-save message, free editing off, dev keys off in release | 30 min a day in the lab; **pick the fight style by the 12th** |
| 13-16 Dec | the picked fight style in C for the bite, with hit pause, pushback and sound; balance of the prologue fights redone | 15 min a day on the real fight; **pick the bonding style by the 14th** |
| 15-18 Dec | the picked bonding style in the game; both wired into the prologue; end card | 15 min a day |
| **19 Dec** | **Feature freeze**; full playthrough | play start to end; is the loop playable |
| 20 Dec | fixes from the playthrough only; frame rate; first-run time | |
| 21 Dec | release candidate; page text, screenshots, licence and AI-use notes; a real Windows PC if one can be found | second playthrough; itch account |
| 22 Dec | private upload; download and test | upload go-ahead |
| 23 Dec | live | publish |

Fallbacks: no fight pick by the 12th -> the style marked best so far; if that needs a core rewrite that is not green by the 17th -> today's duel with the 600 ms wind-up and the mouth fix ships. No bonding pick by the 14th -> reeds plus the existing song duel.

## Old ship plan to 2026-12-20 (replaced by A227)
**Ships:** hatch and the valley (today's island), bite-only fights with feel, two-note repeat-the-song befriending, the prologue around them, Windows and Linux builds, tester notes. About 20-30 min.
**Cut:** pass giant and beyond, growth system, build limits, part upgrades, oil gland, Globo's ride, old ones, death ragdoll, body-first movement, swimming, final song lane look, more notes, other attacks, extra species.

| Dates | Work | Owner |
|---|---|---|
| 8-9 Dec | SHIP-1 first Windows and Linux build from main; merge song-world and movement-eval; settle the wind-up length (BITE-1) | 10 min on the wind-up card |
| 10-12 Dec | BITE-2 lunge, BITE-3 dodge, BITE-4 punish, each with impact and sound; SONG2-1 call as falling notes, SONG2-2 delay correction; merge first-loop-3 and first-loop-5 | a short session per beat; the prologue once in fast mode |
| 13-14 Dec | bite flee or kill, eat, siblings join; SONG2-5 bond by the whole song; both wired into the prologue | a short session per beat |
| **15 Dec** | **Feature freeze**; full playthrough | play start to end; is it fun |
| 16-17 Dec | fixes from the playthrough only; frame rate, save and load, ES/EN, start screen; Windows under wine | |
| 18 Dec | release candidate; page text, screenshots, AI-use and licence notes | second playthrough; approve the page |
| 19 Dec | private upload with butler; download and smoke test on both systems; buffer | upload go-ahead |
| 20 Dec | live | publish |

Rules: a skipped owner session means the agent's recommended variant ships (A221.5). Every merge runs the movement-eval gate when it touches movement (A216). Risks: the Windows build has never been made (first task); the owner's play time; frame rate (last number 45 fps bare valley, old); the weekly Claude quota (Codex carries coding at 95 %).

---
## Earlier plan (owner 2026-11-27, A177), kept for reference

**Goal:** an alpha test as soon as possible: the prologue on the dressed valley, then the first biome past the pass, about 45-60 min, no blockers, 60 fps on the RTX, as a private itch.io build for Windows and Linux (A178; Steam later, a few months before the real release, for wishlists). Pillars: `docs/VISION.md`. The grey box stays as the playability test map (A177).

**Owner gate before itch.io:** the owner plays the alpha two or three times in fast mode (A0) and says it is fun. Nothing is uploaded before that.

## Areas, in priority order (each one tracker test)
| Id | Area | Pass if | State |
|---|---|---|---|
| AL-0 | **Fast playtest mode** | `--fast` (or console `fast`): time scale 2x for travel, skip-to-step scenarios for every prologue beat (F2/D3), a timer per beat on screen; the whole prologue plays in under 10 min | new, small |
| AL-1 | **Prologue end to end** | FL2-FL7 and FL6 (giant) merged; one bot run plays hatch → raiders → grazers → recruit → giant → pass on seeds 1, 7, 42 with no stuck state; median time 15-25 min at 1x | FL1, FL6a merged; FL2 running; FL3-7, FL6 queued |
| AL-2 | **Fight and movement feel** | speeds 2/6/9 m/s and face-off 1-4 merged together; longer spit and charge (A174); starter vs Garfio and vs a spitter back in the 40-75 % band; owner: "fights read as fights" | speeds running; faceoff-2..4 queued |
| AL-3 | **Pack** | hatch and every evolution start with 3 allies of your species; portraits with health on the right; slots fill by befriending (A174, A136) | queued, next free slot |
| AL-4 | **Look in the game** | I1 Forward+ high tier merged; the alpha valley dressed as meadow and forest from the forest round; creature notes fixed (texture, spine beads, unstable walk, legs uphill) | forest round 2 near done; I1 queued |
| AL-5 | **Frame rate** | a bench fly-through the owner runs once on the RTX (`make bench`, prints avg / p95 per spot); ≥ 60 fps avg and p95 ≤ 20 ms at 1440p in the valley with AL-4 on; today 45 fps / p95 32 ms on bare grey | new, small |
| AL-6 | **Reliability and first minutes** | all suites green (7 failing today); save/load mid-prologue; task hints; ES/EN; start screen merged within its 40 MB texture budget; no crash in 3 full bot runs | partly built |
| AL-7 | **Ship build** | Windows build of the C core (mingw cross-compile) and Godot export presets for Windows and Linux; tested on one Windows PC; build size and first load < 10 s | new; only a Linux debug .so exists |
| AL-8 | **itch.io alpha** | private itch.io page (password or download keys, testers in waves), Windows and Linux builds uploaded with butler (script by Claude), feedback path (F8 note bundle the tester sends, or a form link), AI use and CC0/asset licences listed on the page; linked from the owner's website | after the owner's fun gate; owner creates the free itch account |

## Not in the alpha
Other biomes beyond the first; legendary organs (placeholder only); giants except the pass giant; Ojal, artillery, spitter and other strategy species beyond the prologue's; flying polish; the cell stage beyond what is merged.

## Steam, later (before the real release; kept for reference)
1. **Steamworks partner account** (owner): identity, bank and tax forms; Steam Direct fee US$100 per app (recoupable after US$1,000 gross revenue).
2. **Create the app**, fill the store page (capsule art, screenshots, a short trailer, description in ES/EN), the content survey including **AI disclosure** (agent-written code and any generated art must be declared), and the age-rating questionnaire. Valve reviews the store page and the build (a few business days each).
3. **Steam Playtest**: a free, separate sign-up app attached to the main app; players request access from the store page, we let in waves (for example 50, then 500). It keeps the alpha off the main reviews. The main page must exist ("coming soon"); Valve asks for it to be public about 2 weeks before a paid release, not before a Playtest.
4. **Builds**: Godot export for Windows and Linux (Steam Deck runs the Linux or Windows build); upload with SteamPipe (`steamcmd` + app/depot build scripts, which Claude writes); branches `playtest` and `default`.
5. **Optional later**: GodotSteam for achievements and overlay; crash reports to a feedback folder through the existing F8 notes.
Claude never pushes or uploads without the owner's go; the Steam credentials stay with the owner.

## Order of work
Now: AL-0 and AL-5 tools (Codex, small), AL-1 and AL-2 continue. Next free Claude slots: AL-3 pack, then I1 (AL-4), then AL-6 fixes; AL-7 Windows build only after the owner's fun gate (A181). AL-6 fixes run beside each merge. AL-8 (itch.io) starts only after the alpha is finished and the owner has played fast mode and said it is fun (A178: finish the alpha first).

## Queue and timeline (estimate 2026-11-27; day 0 = 2026-11-27)
Three Claude lanes plus Codex. A task is about 1 agent-day including review; the owner's tries set the real pace.
- **Lane A, the fight (C core, serial: shared ids):** speeds (running) → faceoff-2 → faceoff-3 → faceoff-4 with the longer spit and charge (A174). Speeds and face-off merge together, **about day 4-5**.
- **Lane B, the prologue:** FL2 (running) → FL4 grazers → FL7 siblings and slots, extended with AL-3 (3 allies on every evolution, portraits on the right) → FL3 raid (after faceoff-3: its telegraph comes from there) → FL5 quest, bar, timed loop → FL6 giant (after faceoff-4). **About day 8-10.**
- **Lane C, look and ship:** forest round 2 (running) → I1 Opus brief, then build → dress the valley + creature notes → frame-rate fixes → AL-6 suites. **After the owner's fun gate on Linux (A181):** AL-7 Windows build (needs the owner to install mingw-w64-gcc and the Godot 4.7.2 export templates) → frame-rate fixes from the owner's bench → AL-6 suites. **About day 9-11.**
- **Codex:** fast mode and bench (running), mesa lab (running, not alpha), then the prologue bot run, the failing suites, the export and butler scripts.
- **Alpha feature-complete on Linux about day 9-11; owner fun gate and fixes 2-3 days; then AL-7 Windows build (1-2 days) and itch.io; alpha out about 2026-12-11..15.** The owner plays it on Linux first; nothing is cross-compiled before he says it is fun (A181).
- **Full creature stage after the alpha (rough):** 7 more biome looks (~2 days each), ~10 giants (~2-3 days each), 10 legendary organs (~2 days each), the hand-drawn continent, the strategy species (spitter, Ojal) and the evolution/resettle loop: about **3-4 months** of agent work, owner reviews included.
