# ALPHA-3 part B: result and handoff

## Handoff (stopped early, PC shutdown)
Done and tested (all in this branch):
- Cause of "Edición rechazada (-24)": VERIFIED. C `cp_stage_edit` returns CP_STAGE_ERR_NO_DNA (-24) for the first growth of a family nest while lifetime DNA < 100 (GL-0 S2), also when the cost exceeds the balance. The owner had 63. Done -> "Evolucionar" confirm panel offered an Evolve that could not succeed, then showed the raw code.
- Fix: `godot/studio/ui/studio.gd` `_nest_growth_gap()` and `_nest_refusal_text(rc)`: plain ES/EN text ("llevas 63 de 100 ADN en total"), no raw code (code only printed to console); Done shows only "keep editing / discard" when growth is blocked. No gameplay number changed.
- Eyes: INFERRED cause: `parts_db.defaults` gave every non-special part t=.62 (mid body), so a click/add placed eyes on the body. Now eyes (ojo, tallo, eye_triad) default to the head (t .9, ang .95) and `model.add_part/place_part` snap an eye dropped at t>=.7 onto the head band (.86 to .94). Eyes dropped on the tail stay put. The web studio rig.js defaults were not changed.
- Test: `godot/game/tests/nest_edit_test.gd` (`make godot-nest-edit-test`), 16 checks, 0 failures; 5 of them fail without the fix. It covers: refusal text ES/EN at 63 DNA, Done panel, free paint apply at 63, one legal evolve after reaching 103 lifetime DNA with the hand-back to the nest, and the eye placement.
- Changed existing assertion: `parts_nest_test.gd` line 38 (`contains("rechazada")` became "text is not empty and has no raw code"). Passing: parts_nest_test, editor_exit_test (37), studio test_interaction (202).
- test_stats_tile has 3 failures that also fail on the untouched code (4 there with a timing one); not mine.

Half done / not verified:
- A run of `test_studio.gd`, `node_check.js` and `nest_family_test.gd` was in progress when stopped; results not seen. `make godot-test`, first-quest-e2e, play-test and alpha-release-test were not run.
- Item 3: the "Grow with the spines" task needs 100 lifetime DNA by design (first.json). I did not change it; a new player below 100 now gets a clear message and the free apply works. Whether to lower the gate is the owner's call.
- Item 4 (report only, spine drawn as balls and lines, note 154616): not investigated. The spine nodes are drawn in `godot/studio/ui/studio.gd` / the studio view; making it continuous would mean a tube mesh along the node polyline.
- "Why is it including eyes?" (154703) is read as the same default-placement problem; unconfirmed.
- Nothing visual was captured.

Next step: run `make godot-nest-edit-test`, `godot-studio-test`, `godot-nest-family-test`, then `make godot-test` and the e2e suites the brief names; then report to the coordinator.
