# Blob lab: befriending with the mouse — copy, a gift that explains itself, the whole loop, and fights that tell you where you stand

Owner, 2026-12-11 (A233): "it does look good and feel good the attacking side. even if I died the feel was good. fights should also tell you (i should get stronger) and are much needed. I liek the copy skill as well, it trains memory. singing is cool but I need it better designed, Ill do it on claude design. I dont understand hwo gift works but it looks a good mechanic."

Pillar: befriend and fight are the core loop (VISION, A218, A227). Tracker test: LAB-3. Naive visuals (A229).
Worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`, branch `lab/blobs`, GDScript in `godot/lab/blobs/` only. No C, no game code, no merge. Read the README, `bonds/mirror.gd`, `bonds/gift.gd`, `core/bonding.gd`, `styles/pointer.gd`, and the move-dash and scenarios result notes first. **Do not touch `bonds/song.gd` or `bonds/playfight.gd`** (song waits for the owner's own design; play-fight is dropped but stays in the tree).

Everything here runs in the `pointer` style, layout 1 (left click moves or acts on what is clicked, right click dashes), impact on.

## 1. Copy with the mouse (`bonds/copy.gd`, new; `mirror` stays as it is)
The creature shows a sequence of gestures; the player repeats it from memory with the same mouse verbs the fight uses. No number keys.
- **Gestures (five, each readable as a blob move with a 0.5 s tell and a sound of its own):**
  - `step left` / `step right`: the creature hops to its side → the player left-clicks the ground on that side of their own blob (left = the player's left as they face it; show two faint pads beside the player during their turn).
  - `dash`: a short dart forward and back → right click.
  - `bow`: sinks and holds → hold the left button on your own blob 0.4 s and release.
  - `spin`: turns once → drag the cursor in a circle around your blob (any direction; ¾ of a turn is enough), or middle-click as a fallback (say which you kept after trying both with simulated input).
- **Start:** left click on a calm wild blob (or a yielded foe) → the player walks to bonding distance and the attempt starts ("click a creature to greet it"). No `J` needed (it still works).
- **Flow:** it shows the sequence → "YOUR TURN" → the player repeats in order, each gesture within a window (tunable, start 2.5 s). Sequence lengths 2, 3, 4 (tunable; the old 1-2-3 as a preset). Each finished sequence shows as a filled pip of trust; the creature celebrates (hop, chime).
- **Mistake:** wrong or late → it shakes its head, shows the same sequence again, a miss is counted; three misses in one sequence and it walks off (not hostile by default). A "show again" on a click on the creature costs nothing the first time per sequence.
- **Memory, not reflex:** during the player's turn no hint of the next gesture is shown; after two misses the first gesture is hinted.
- **Readable:** each gesture has an icon; the shown sequence appears as blank slots that fill as the player gets them right.
- Tunables in `data/tunables/copy.json` (starting values). Marks record `bond: copy`.

## 2. Gift that explains itself (`bonds/gift.gd`, reworked in place; keep the old rules behind `gift.classic` 1)
The owner could not tell how it works. Make the default version three visible steps, mouse only:
1. **Fetch:** food props lie in the arena (fruit circles, 3 of them, glowing softly). Left click on one: the blob walks there and picks it up (shown carried).
2. **Approach calmly:** the creature's comfort ring is on the ground. A meter over the creature shows calm ↔ scared. Moving fast inside the outer zone scares it; walking does not. Since click-to-move has one speed, **inside the zone the blob walks when the cursor is held near it and runs when the cursor is far** (hold-to-follow already scales; make the walk band obvious with a small footprint icon), and a right-click dash inside the zone always scares it. Drop the head-on / side-on rule from the default version.
3. **Offer and back off:** left click the ground near the creature while carrying: the food is placed there (a marker shows the valid area while carrying). Then move away past the back-off distance (shown as a second ring that appears once the food is down): the creature comes, eats, trust jumps. Two gifts bond (tunable).
- **On-screen coach:** one line at a time with a 1-2-3 step indicator ("1 Pick up fruit: click it" → "2 Walk closer slowly" → "3 Put it down near, then step back"), plus a pop over the creature saying why trust dropped ("too fast", "too close").
- It no longer auto-starts at 12 m unless the player carries food; clicking the creature with food in hand also starts it.
- Marks record `bond: gift`.

## 3. Fights tell you where you stand
- **Before:** every foe shows a strength mark over it (1–5 pips or a skull for "far above you"), computed from its health × damage against the player's and friends' (one formula, in the note). The cursor over a foe shows "even", "tough", "deadly".
- **After a loss:** the result card leads with one plain line and one reason, chosen from the fight's numbers: "You need to get stronger" + e.g. "They hit for 3× your bite: bring friends" / "You fought alone against four: befriend first" / "You never dashed out: right click to escape" / "Close: 12 % of its health left". Then two buttons: retry, or "get stronger" (see the loop). Wins get one line too ("your friends did 40 % of the damage").
- Lower the Pack preset's `impact.foe_dmg_k` from 2.75 to a value where a player taking 7–8 hits in 30 s survives (owner lost twice at 7–8 hits); report the bot table as it lands, do not chase the mash target again.

## 4. The loop scenario (`loop`, added to the picker as the first entry)
One arena, three steps, so the owner plays befriend → fight in one go:
1. A foe guards the way (strength "deadly" for the player alone). Two calm wild blobs and fruit are nearby.
2. The player befriends one or both (copy by default; `N` switches copy / gift) — or fights alone and most likely loses, and the loss card says to befriend first.
3. With friends the same foe is "tough": winnable. Win card: "With friends you beat what you could not alone."
Also: a foe beaten down to the yield threshold can be befriended instead of finished (existing yield rule), with copy starting at a head start.
State carries across retries inside the scenario (friends stay). Fight cards record `scenario: loop`, friends at start, and bond attempts are appended to a new `user://blob_lab/bonds.jsonl` (bond, bonded, seconds, misses, reason) — the lab has no bond log today.

## Bots and numbers
- Copy bots: perfect, forgetful (20 % wrong), idle. Gift bots: calm, rusher, idle. Table: bonded %, seconds, misses. Targets: perfect/calm bond in 25–60 s; forgetful bonds ≥ 60 %; rusher and idle never bond.
- Loop: careful bot alone loses ≥ 80 %; with two friends wins ≥ 70 %.
- One tuning round; report misses as they are.

## Proof
- Lab tests + `run_devtools_tests` + `run_m0_tests` counts (run the Godot scripts directly; `make` rebuilds the C extension). New tests: each copy gesture is recognised from simulated mouse input and not confused with another; wrong order counts a miss; three misses end it; gift's three steps with simulated clicks bond; dash in the zone scares; loss card picks the right reason for four fixture fights; strength pips formula; loop state carries friends; `bonds.jsonl` row written.
- JPG stills in `docs/evidence/lab/blobs/befriend/`: copy (showing, your turn), gift (each step), strength pips, loss card.
- `docs/briefs/blob-lab-befriend-result.md`.

## Rules
AGENTS.md. Software GL or headless only, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never pkill/killall. The owner may have a lab window open: do not touch it. No installs. Commit after each of the four parts; clean tree at the end.
