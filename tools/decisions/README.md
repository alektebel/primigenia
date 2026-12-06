# Decision register checker

Reads `docs/decisions/register.json` (schema: `docs/briefs/decision-register.md`). Python 3, standard library only.

```
make decisions-check            # schema + citation checks (not part of `make test`)
make decisions-check-test       # fixture tests in tools/decisions/tests/
python3 tools/decisions/check.py impact A174.1   # every file:line citing the rule (and the whole decision A174)
python3 tools/decisions/check.py holds           # writes docs/decisions/holds/<area>.md (active rules)
python3 tools/decisions/check.py coverage        # writes docs/decisions/COVERAGE.md (test / owner / none, gap list)
```

Options: `--register <path>` (default `docs/decisions/register.json`), `--root <path>` (default: the repo).

Exit codes: 0 clean; 1 schema error or a stale citation in `core/ godot/ tests/ tools/`; 2 register missing or unreadable.

Citations: tokens `A<n>` / `A<n>.<m>` where `A<n>` is a known decision id, scanned in `core/ godot/ tests/ tools/` (errors) and `docs/briefs/ docs/plans/ lore/` (warnings). A citation is stale when the decision or rule is `replaced` or `retired`; a bare `A174` of a `partly_replaced` decision is a warning. Lines read `path:line: A174.1 replaced by A190.2: <rule text>`. Not matched: `#A174FF`, `BA174`, `A174.100`, unknown ids, task ids like `W11-A3`. Skipped: `docs/DESIGN.md`, `docs/decisions/`, `docs/evidence/`, `tools/decisions/tests/`, `build`, `.git`, `.godot`, `node_modules`, `godot/bin`, `art/reference`, binary files.

`holds` and `coverage` output is sorted by id (natural order) and has no timestamps, so reruns give identical files.
