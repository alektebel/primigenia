# Brief: rule cards, decisions confirmed live in the arena (DR-2a)

Owner, 2026-12-06, after accepting A211: "I want to see them live, and confirm each thing live as well if possible. What about the attack/social arena?"

**Tracker test:** DR-2a. **Pillar:** none (process); it lets the owner confirm accepted decisions in the running game.

## Idea
The loop lab (`godot/devtools/arena/`) already walks cards (matrix, gallery, grid) on the real C world and has a "did it read?" checklist (`arena_checks.gd`, key K) saved to a file an agent reads. Add one more deck: **rule cards**. Each card is one rule of `docs/decisions/register.json`, staged so the owner sees it happen, with keys to mark it.

## What gets built (Sonnet, branch `devtools/rule-cards`)
1. **Deck data:** `data/rule-cards/cards.json`. One card:
   ```json
   {"rule": "A211.14", "text": "The far spit lob reaches 18 m.",
    "stage": "matrix:<scenario id> | gallery:<attack> | grid:<attack>:<creature> | fight | song | island:<scenario name> | none",
    "look_for": "Stand at the 18 m ring and spit: it lands. Step back to 20 m: it falls short.",
    "probe": "spit_reach_m", "expect": 18, "state": "live | not_built | differs"}
   ```
   - `text` is copied from the register; a test fails if a card's rule id is missing, not `active`, or its text differs from the register.
   - `state: not_built` means the game does not do this yet (the card shows NOT BUILT, like the gallery does); `differs` means the game does something else today (the card says what). These cards cannot be marked "holds".
2. **Arena mode `--arena=rules`** (and G cycles to it from matrix/gallery/grid): Tab and Shift+Tab walk the cards; a card loads its stage through the existing matrix/gallery/grid/preset loaders, no new set-up code where one exists. The card panel shows the rule id, the text, `look_for`, and the probe's live value next to the expected one when it has a probe.
   - `island:<scenario>` cards cannot run inside the arena: the card shows the exact command to open that scenario and still takes a mark.
   - Filter with `--arena=rules:<area or decision id>`, for example `rules:A211` or `rules:combat`.
3. **Marks:** Y = holds, X = does not hold, N = note (the existing in-game note card, with the rule id in its meta). Saved to `user://rule_checks.json` as `{rule: {"mark": "holds|no", "date": "YYYY-MM-DD", "build": "<git short hash if known>"}}` and printed as one line `RULE_CHECK <rule> <mark>`. Follow the UI motion rules in AGENTS.md (no animation on keyboard actions).
4. **Probes** (read-only, from the running C world through the existing extension API; no new C): start with what the first deck needs and is already exposed. If a value is not exposed, the card has no probe; list those in the result note. Do not change `core/`.
5. **Import:** `python3 tools/decisions/check.py owner-marks <path to rule_checks.json>` sets the rule's `check` to `{"type": "owner", "ref": "", "note": "live <date> <build>"}` for "holds", and prints the "no" marks as a list (those reopen the rule; it does not edit them). Keep the register's formatting (`json.dump(..., indent=1, ensure_ascii=False)` plus a final newline). Extend the checker's tests.
6. **First deck:** the 14 rules of A211, then the active `combat` and `social` rules that an existing matrix scenario, gallery card or grid cell already stages (map them by reading `data/fight-matrix/scenarios.json` and the gallery/grid data; aim for 30 to 50 cards, each one honestly staged). Starting guesses for A211, to verify against the code, not to trust:
   - live in the arena: A211.1 (3 friends), A211.9 (momentum only on far charges), A211.10 (far lob by distance), A211.13 (2 / 6 / 9 m/s), A211.14 (18 m lob);
   - live on the island: A211.6 (3 siblings at the hatch, first-loop mode), A211.11 (the look; RTX only);
   - differs: A211.4 (`edit_anywhere` defaults to true in `godot/game/game.gd`), A211.5 (4-move kit outside first-loop mode);
   - not built: A211.2 (the `primigenia` island in the game), A211.3 (oil gland), A211.7 (Globo's ride), A211.8 (old ones);
   - A211.12 is a process rule: no card.

## Numbers that prove it
- Deck test: every card's rule exists, is active and matches the register text; every `stage` resolves to a real scenario, card, cell or preset.
- Headless arena test: walk all cards, each loads without script errors; Y and X write the file; the printed line appears.
- `owner-marks` round trip on a fixture; `make decisions-check` still passes.
- Result note `docs/briefs/rule-cards-result.md`: cards by state, cards with a probe, values that have no probe, stills of 3 cards (JPG, `docs/evidence/rule-cards/`).

## Limits
No changes to `core/` or to gameplay scripts; devtools, data, tools and tests only. Agent Godot runs: `timeout`, `nice -n 10`, `xvfb-run -a` or headless, `LIBGL_ALWAYS_SOFTWARE=1`, `--rendering-driver opengl3`, `--audio-driver Dummy`, `--check-only` first for new scripts. Kill only by recorded pid. No installs, no pushes. Commit before stopping.
