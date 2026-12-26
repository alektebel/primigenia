# play-notes-1224: what the owner's first play on their own GPU showed

Pillar: a newcomer always knows the next thing to do, and can do it (`docs/VISION.md`, the prologue). Advances the tracker's first-loop playtest: "a first-time player finishes task 1".
Base: `integration/alpha-candidate-4` 1a940657 (package 7). Source: nine in-game notes of 2026-12-24 (seed 1), their scenarios and the play's event log. The owner's data stays out of git; tests build the same situation themselves.

Order of work, each with a test that fails first:
- **A, the stuck** (`7b8659`, `08fd22`, `f03021`): why nobody could break the mound with every guard dead. Then: a body that cannot do the current task is refused by the creator without words; a refused action shows what is missing; the first task never stalls for minutes without steering.
- **B, Suri** (`c08fa1`): what makes a friend follow; what the owner tried.
- **C, movement** (`eaa7df`, `c80a60`, `11641f`): cadence, limb length, hind legs on slopes, self-collision, in numbers. Locomotion files only.
- **D, floating bushes** (`fa00b5`, older `dfd5ec`): placement, and a test over every plant, rock and prop on several seeds.
- **E, darkness**: start time, clock speed, night brightness against `docs/decisions/holds/look.md`.

Proof: the note situations pass with real pointer input; a bot that plays as the owner did (loses the egg, opens the creator early, goes to the mound alone) finishes on seeds 1, 7, 42; goals x7, first-steps, first-quest e2e golden `4015 013f320e700c9997`, review-rules, nest-edit, nest-family, studio, social-any, trap sweep, proof.

Not touched: `godot/studio/**`, `godot/creature/creature.gd` (three other branches), balance, design. No text is added to the screen. Those are listed for the owner instead.
