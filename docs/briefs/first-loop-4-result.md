# FL4 result — 2026-11-27

Implemented the three grazer beats, reeds and G gifting, deterministic calls, scatter/return, two bonds with full-slot waiting, brave nest companions, and Godot announcements/reed nodes. Event **36**; snapshot **18 unchanged**, including its FL2 layout (carried reed = `food_left` bit 2). No item added.

Passes:
- C nest, social and pack suites: 50-seed analytic-terrain reeds; all beat/failure cases; highest-trust bond; full slots and slot reuse; snapshot replay; nest Rondo fights while outside Rondo flees. Waiting creatures settle to idle. Legacy world and combat goldens are unchanged and pass.
- Headless `make godot-test`: **2752/0**; final rebuilt first-loop/valley subset **275/0**; check-only passes. Existing interpolation-format, corrupt-cache and teardown diagnostics remain in runner logs.
- Final headless e2e: **26/27 checks pass on each seed**, including all beats, non-leader friend, carried-reed counter, actual G-key gifting and deterministic replay; no debug operations.

| Seed | Beat 1 | Beat 2 | Beat 3 / friend |
|---|---:|---:|---:|
| 1 | 784 | 1141 | 1152 |
| 7 | 752 | 1058 | 1069 |
| 42 | 869 | 1272 | 1285 |

Left:
- **Pacing fails:** all first friends precede 1800–3600 ticks in this pre-FL3 harness. No artificial delay added.
- FL3 help remains the named `fl3_consume_grazer_help` stub, as ordered. FL7's absent disband/recruit verbs and siblings block the second-recruit timing e2e; its bond/wait/slot primitives pass in C. FL2 nest-break e2e remains print-only under A187.
- `make test`: sandbox rejects the 32-bit senses executable with **Bad system call**; UBSan/64-bit checks pass. `make -o senses-test test` finishes with only the accepted seed-7 **293/294 shard-2** failure; seeds 1 and 42 are **294/294**.
- Owner visual/play acceptance remains pending.

**Uncommitted**, no push or installs. All Godot runs used software GL, Dummy audio, headless mode, nice and timeout. Existing godot-cpp was copied to `/tmp` for sandbox-safe builds. Evidence: [fl4-validation.txt](../evidence/first-loop/fl4-validation.txt); full logs `/tmp/fl4-*.log`.
