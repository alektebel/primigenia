# Creature creator: questions to the owner (grilling, started 2026-12-24)

The owner asked (2026-12-24): "put some agents to work in order to make the creature creator experience as smooth as possible, fixating on the reference and making as sure as possible to not have weird behaviours. grill me on the creature creator". Round 1 was put to the owner and is NOT answered yet. "Yes" accepts the recommendation. Later rounds depend on these answers and on the two agents' reports (`fix/creator-solid`, `plan/creator-ref`).

| # | Question | Claude's recommendation |
|---|---|---|
| Q1 | In the alpha the creator is opened once, to place one earned part and evolve. Aim the work at that one moment, not at a full free-form creator? | Yes |
| Q2 | "The reference" = the hand feel of Spore's creature creator (grab, follows the cursor, snaps, mirrors, handles), with our own rules (earned parts, DNA prices, function first) and our own look? | Yes |
| Q3 | Alpha player may only add, move and resize earned parts; no reshaping of the body itself? | Yes, parts only |
| Q4 | A silly placement slides to the nearest valid spot; never a placement that breaks walking or pokes through the body; harmless silliness allowed? | Yes |
| Q5 | Placement is looks only in the alpha (one fixed effect per part)? | Yes |
| Q6 | The world is fully paused while the creator is open? | Yes |
| Q7 | Closing without evolving cancels silently and returns the DNA; only the evolve button commits? | Yes |
| Q8 | No instructions written in the creator: it teaches by showing; part names and prices are the only words (A256)? | Yes |

Next rounds (to ask once round 1 and the reports are in): which handles a part gets; mirroring rules at the midline; what the camera does; undo depth and keys; what the creature does while being edited; price feedback when DNA is short; the evolve moment and the hand-over to the evolving cinematic; sound; the work packages from `docs/plans/creator-smooth.md`.

## Answers (2026-12-24)

After round 2 was put (Q9 to Q19, from `plan/creator-ref:docs/plans/creator-smooth.md`), the owner answered "yeah fix em". Claude reads this as yes to the recommendation of every question in rounds 1 and 2 and as the go-ahead to build the three packages; the owner did not answer question by question. Recorded as A260.

| # | Question | Answer taken |
|---|---|---|
| Q9 | Handles on a part | One thin arc to turn; the wheel for size |
| Q10 | First spike's size | Weapons about twice as big on small bodies (amends A73.1) |
| Q11 | Camera after an edit | Stays put unless the body leaves the view |
| Q12 | Palette after a drop | Stays open until the player works on the body |
| Q13 | Tabs | Open on click |
| Q14 | Entering and leaving | A fade of at most 0.2 s |
| Q15 | Middle line | A part near the middle becomes one centred part (as now) |
| Q16 | A part the player cannot pay for | Stays in the panel, shakes, price turns red; no sentence |
| Q17 | Taking a part off | The creature shivers for 0.3 s |
| Q18 | Sounds | Three of our own: take, place, remove |
| Q19 | Order | Package 1 first; all three are being built |

## Round 3 (2026-12-24): reshaping the body

The owner on Q3: "mmmmh but it would make sense that the alpha player can replay the body?" Q3's answer is reversed: the player reshapes the body (A261). Six questions, answered "yes, yes, yes, yes, tes, tes":

| # | Question | Answer |
|---|---|---|
| Q20 | Spine length and curve, thickness, leg length; head and number of legs fixed | Yes |
| Q21 | Reshaping is free | Yes |
| Q22 | Shape is looks only | Yes |
| Q23 | Handles stop where walking would break; no text | Yes |
| Q24 | Placed parts move with the skin | Yes |
| Q25 | Siblings and later eggs take the new shape | Yes |
