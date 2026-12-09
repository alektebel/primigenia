# Result: decision checker rejects duplicate ids

Branch tools/decisions-dup-ids. Tracker test DR-1.

## Changed
`tools/decisions/check.py`:
- New `design_check`: reads `docs/DESIGN.md` rows (`| A<n> |` at line start); errors on a duplicate id (with both line numbers), on a row with no register entry, and on a register entry with no row. Skipped when DESIGN.md is absent (fixture).
- `LEGACY_UNPAIRED` (empty set): ids listed there give a warning instead of an error. Any other id, including all above A214, is an error.
- Duplicate decision ids and duplicate rule ids in the register were already errors in `schema_check`; now covered by tests.

`tools/decisions/tests/test_check.py`: new `DuplicateAndPairingTests` (7 tests, temp copies only).

## Exceptions found
None. DESIGN.md has 214 unique rows A1..A214; the register has the same 214 ids. `LEGACY_UNPAIRED` is therefore empty.

## Output
See the commit message / final report for the last lines of `make decisions-check` and `make decisions-check-test`.
