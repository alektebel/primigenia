# Brief: the decision checker rejects duplicate ids

On 2026-12-07 two sessions each added a row A211 and a row A212 to `docs/DESIGN.md`; `make decisions-check` did not notice. (Fixed by hand: the later two are now A213 and A214.)

Tracker test: DR-1 (decision register). Proof: the new unit tests pass and `make decisions-check` still ends `OK` on this branch.

## Change (`tools/decisions/check.py`, stdlib only)
`check` must fail (exit 1, one clear line per problem) when:
1. two table rows in `docs/DESIGN.md` have the same decision id (`| A<n> |` at line start);
2. two decisions in `docs/decisions/register.json` share an id, or two rules share a rule id;
3. a decision row exists in `docs/DESIGN.md` with no entry in the register, or the reverse. If today's data has old exceptions, list them in the result note and make this one a warning for exactly those ids, an error for any id above A214.

Add tests next to the existing ones in `tools/decisions/tests/` (use temp copies; never edit the real files in a test). Run `make decisions-check` and `make decisions-check-test`.

## Rules
`AGENTS.md` applies. Work only in `/home/diego/Desarrollo/cpore-wt/decisions-dup-ids` (branch `tools/decisions-dup-ids`). No Godot runs. Commit; write `docs/briefs/decisions-dup-ids-result.md` (what changed, test output, any exceptions found). Do not merge.
