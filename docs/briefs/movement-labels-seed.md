# Brief: seed the movement label set from what the owner already said

Branch `data/movement-labels`, worktree `/home/diego/Desarrollo/cpore-wt/movement-labels`, from main.
Pillar: creatures must read as alive (VISION). Tracker test: **M10.1**.
This is a data task. No code in `core/` or `godot/`. One small Python script is allowed (see "Check").

## Why
The movement eval counts geometric faults, but nothing ties its checks to what the owner finds off or good. The owner will label clips in a new tool (next task). Before that, collect every judgement of movement the owner has already given, so the label set does not start empty and the tool's categories come from real words.

## Sources (read all of them; all local, nothing leaves the machine)
1. In-game notes: `python3 /home/diego/Desarrollo/cpore/tools/feedback/notes.py list --all` and `show <id> --json` (notes live in `/home/diego/Desarrollo/cpore/feedback/notes`; each has meta: build, creature, mode, tick, seed, and a screenshot). Read only; do not mark anything done.
2. In-game answers: `/home/diego/Desarrollo/cpore/feedback/questions/answers.jsonl` and `pending.json` (for the question each answer belongs to).
3. `docs/DESIGN.md` and `docs/decisions/register.json`: rows where the owner judged movement, a gait, a pose, a bite, a turn, a climb, a dig, a picker variant.
4. `docs/STATUS.md`, `docs/evidence/loco/**/*.md`, `docs/evidence/beats/**`, `docs/briefs/*result*.md`: owner verdicts quoted there.
5. Lab picks: `web/gaitlab/*.html` picks that were recorded in DESIGN.md (the pages themselves hold no saved picks; do not invent any).
6. Session transcripts, the owner's own messages only: `~/.claude/projects/-home-diego-Desarrollo-cpore/*.jsonl`, `~/.claude/projects/-home-diego-orca-workspaces-cpore-merman/*.jsonl`, `~/.claude/projects/-home-diego-orca-workspaces-cpore-afanc/*.jsonl`. They are large (gigabytes): never load a whole file. Stream line by line with Python, keep only entries of type user whose content is typed text (skip tool results, system reminders, summaries, pasted logs), then filter for movement words in English and Spanish (walk, run, gait, trot, gallop, leg, foot, feet, knee, slide, float, turn, climb, dig, jump, bite, lunge, dodge, stiff, weird, unstable, natural, good, better, worse, anda, pata, pierna, camina, gira, raro, bien, mal ...) and read the hits with the assistant message just before each for context.
7. The tracker export if one is in the repo (`docs/` or `tools/`); do not call any network service.

## Output
`docs/evidence/loco/labels/seed.jsonl`, one judgement per line:
```
{"id": "L0001", "date": "2026-11-23", "source": {"kind": "note|answer|design|transcript|evidence", "ref": "<note id, decision id, file:line, or session file + line number>"},
 "verdict": "good|off|mixed", "where": ["feet|legs|body|head|turn|start_stop|timing|contact|pose|other"],
 "action": "walk|run|turn|slope|climb|jump|dig|bite|dodge|idle|hatch|other", "creature": "<name or null>",
 "quote": "<the owner's words, at most 200 characters, verbatim>", "build": "<commit if known, else null>",
 "replay": "<a --zoo-case=<body>:<course> that shows the same thing, or null>", "replay_confidence": "exact|close|none",
 "still_true": "yes|no|unknown", "note": "<one line: why this mapping, what was fixed since>"}
```
Rules:
- Only what the owner said or picked. An agent's opinion is never a label. If unsure who spoke, leave it out.
- Verbatim quotes, no paraphrase. Strip any name, email, path with a user name, token or key. The owner's name and email never appear in the file.
- `still_true` is "yes" or "no" only if a later owner statement or a decision says so; otherwise "unknown". Do not judge the movement yourself.
- `replay` only when a body and course in `godot/devtools/zoo/motion_courses.gd` / the zoo body list really match; otherwise null. Do not run Godot for this task.
- One judgement, one line. A message with three complaints is three lines.
- Duplicates (the same complaint in a note and in a transcript) become one line with the earliest source in `source` and the others listed in `note`.

`docs/evidence/loco/labels/README.md` (one page): the schema, the counts by verdict / where / action / source, the ten complaints that come up most, what the owner called good and when, which eval checks have a matching complaint and which complaints have no check, and a proposed short list of "where" keys for the labelling tool (at most six, in the owner's words).

## Check
`tools/loco/labels_check.py`: validates every line against the schema above (keys, enums, quote length, no `@`, no `/home/`), fails on duplicate ids, prints the counts. Run it and paste its output.

## Report
Counts, the top findings, sources you could not read and why, and what is uncertain. If a source is empty, say so; do not pad.

## Rules
Work only in this worktree. Read-only on everything outside it. No Godot runs, no installs, no pushes, no network. Do not copy screenshots or raw note files into the repo. Kill only processes you started, by recorded pid. Commit to this branch before stopping (message ends with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`).
