# Cinematics for the prologue: brief

Branch `ui/cinematics`, on `ui/first-steps` (822a19c1). Owner, 2026-12-22: "Make animations as wellz cinemática for the events as the raider taking your egg, you learning how to attack, seeing the giant for the first time..."
Pillars served: 1 and 3 (the egg, the bite, the first friend are the two paths of the prologue), 4 (the giant is the first thing half-seen).
Tracker test: none exists yet; the coordinator adds "each cinematic reads without text, and is never in the way" with this branch. Numbers that prove it: `cine_test.gd` below.
On-screen text added by a cinematic: none. One settings row ("Cinematics: off / on"), needed to turn them off.

## How it works
- A cinematic is data (`godot/game/stage/cine/cine_shots.gd`): a list of shots. A shot has a length, a camera move (orbit angle, height angle and distance around an actor, start and end), a stretch of time to show, and cues (a pose, a sound) at given seconds.
- `cine_director.gd` listens to the world's events, plays the shots and gives everything back. `cine_bars.gd` draws the black bars. `cine_giant.gd` is the giant's body.
- **The sim is paused and never touched.** The director shows time, it does not make it:
  - *Past*: it keeps the last 45 states the world published and shows them again (the scout's real run, the real bite).
  - *Future*: it copies the world into a second one (snapshot, restore), steps the copy with no orders and shows that. The copy is thrown away. The real world does not get one tick, order or random number.
  - *Living still*: the present state with nobody moving; creatures breathe, look and do a gesture (existing cosmetic actions: sing, roar, notice, bond_hop, show_off).
- Pause is the same `stage.paused` the editor and the hatch use. While it plays nobody can be hurt: there are no ticks.
- **Start and end.** When the shot starts far away, or in another moment, the bars close like an eyelid (0.16 s), the change happens in the dark, and they open to the letterbox. When it starts beside the player the camera eases. The camera is never seen to jump. The end is the same and leaves the camera at the exact place it had.
- **Skip:** any key or click after 0.5 s (`SkipGate`, as in the hatch; the wheel does not count). **Once:** remembered in the save (`cine` in the scenario context). A cinematic that could not play (menu, editor, death) stays unseen and waits for the next time its event happens.
- Off in tests and bots unless `cinematics_in_tests` is set, off with the setting `cinematics`.
- Hidden while it plays: the HUD, ground marks, and the names and life bar over things (by camera layer).

## Storyboards (as built)
The numbers live in `cine_shots.gd`. Every camera is placed at run time from the bodies: their positions, their heights (H), the gap between them. No world coordinate is written in a shot, so new terrain does not break one. Before a shot starts the director tries both sides and seven turns, and keeps the view with the least ground, trunks, nests and bodies in the way.

### 1. The raider takes your egg (5.1 s + eyelids; past + future)
Trigger: event 35 move 1 (egg taken).
1. *Threat, 1.7 s:* over the nest with its eggs, the scout comes out of the grass at it. An aggressive cry.
2. *Grab, 1.4 s:* its head from the front side; the egg is in its jaws. A thud, a low cry.
3. *Loss, 2.0 s:* from the nest; it runs home with the egg, smaller and smaller.
Learn: who has it, and which way it went. New visual: the scout carries the egg in its mouth, also in play (until now the egg was not drawn while carried). Eggs are drawn in the nest only in this cinematic.

### 2. You learn to bite (3.4 s + hand-back; past, then living still)
Trigger: the player's bite that hurts (combat event 1, attacker 0, a mouth move, under 2.5 m; a dash does not count), with room around it; the third bite is shown wherever it lands.
1. *Lunge, 1.2 s:* side view of both. 2. *Snap, 0.6 s:* the same, nearer; the hit. 3. *Mine, 1.6 s:* the player in front of the foe, lifts its head and roars.
Learn: my mouth is a weapon.

### 3. The giant (8.0 s + eyelids; living still)
Trigger: one hook, `island.cine.play("giant")` (A257: the last moment before the end card). Until the quest step exists the director calls it itself when the player first comes within 45 m with a clear view (`by_sight`).
1. *Small, 2.0 s:* behind the player, who looks up at the pass. 2. *The feet, 1.7 s:* legs like trees; one step, dust. 3. *It looks, 2.4 s:* up to the head; it roars. 4. *The pass, 1.9 s:* one speck, one giant; the speck cowers.
In 1 and 4 the camera looks between the player and the giant with the longest lens that holds both (12 to 40 degrees), so the picture works from 30 m and from the overlook's 40-80 m.
Learn: it stands in the only way out (A167), and it is too big to bite.

### 4. First friend (4.0 s + hand-back; living still)
Trigger: event 36 move 6 (bond made). The camera goes to the friend, who hops; closer, it sings back to the player's call; the herd answers. The hand-back travels to the player.

### 5. The mound breaks (4.2 s + eyelids; past + future)
Trigger: event 34 move 1. In front of the mound it sinks in dust; then a slow rise over what is left. The player roars.

### Designed only
- **First death and the next egg:** the fog closes; one egg in the nest glows, rocks, opens (the shell of `hatch_anim.gd`); a sibling looks in. 4 s, at the respawn. Waits for `rules/review-batch`, which is changing deaths.
- **The new body:** the hatch (`hatch_sequence.gd`) already plays there. To add: one 1.5 s orbit of the new part at the end.
- **The end:** 5 s before the end card: from the nest, over the herd and the broken mound, to the giant in the pass. Belongs with the end card of `ui/review-feel`.

## Numbers
Every length, angle and distance above is a STARTING VALUE; `cine_test.gd` checks length (2-6 s, giant up to 8), framing (the actor inside the picture for 90 % of the frames), camera above the ground, no jump in view, and the hand back.

## Test (`godot/game/tests/cine_test.gd`)
A log of the player's inputs is recorded once per seed (1, 7, 42) by the goals bot, then replayed tick by tick with cinematics on: each plays once on its event, ends, skips, does not replay after save and load, leaves camera, HUD and input as they were, no health lost, and every tick's world hash equals the run with cinematics off.

# Round 2 (owner, 2026-12-23)
"take more care on the animations, the one where our creature hides from the merodeador is bad, more realistic or cinematic pls". Order of work now: **storyboard, owner approves, acting clips, rough clip, polish.** For the alpha only three cinematics: **egg theft, the giant, evolving**. Bite, friend and mound become a camera accent of 1 s or less (no bars, no pause, no loss of control); their long versions stay behind a flag for later.

## References (what is taken: timing and staging, never a shot)
Watched as frame sheets (`~/Desarrollo/cpore-refs/videos/`, never published): *W1* wildlife film, crocodile and wild pigs (`croc-wN1eQ9sfuk4`); *W2* a green heron catching a fish (`yt-LBL_zoihdew`, partly slow motion); *W3* crabs and a mantis shrimp at a burrow (`mantis-vGxq2ZEFpKk`). From memory, not measured: *M1* camera-trap footage of small animals when an elephant passes; *M2* people's footage of elephants walking by a parked car; *M3* nest-camera footage of a raid (a marten or a crow at a nest). Their timings below are estimates.

| Reference | Beat by beat | Time | Camera |
|---|---|---|---|
| W1 | big animal shown only in parts (eyes, back, a jaw); small one unaware, in its own frame; long quiet; one wide frame with both; burst | 3-5 s a frame while quiet, 1.5 s when it bursts | at the height of the animal, long lens, foreground leaves out of focus, still or a slow drift |
| W3 | the small one goes still in the hole's mouth, only its front showing; the big one passes the opening | 5-10 s still | on the sand, wide, does not move |
| M1 | everything stops; head up, ears turn; body goes down; does not run; still long after it has gone | stop 0.3 s, listen 1-2 s, down 0.5 s, still 5 s and more | knee height, fixed |
| M2 | the legs come first, the head is out of the picture; sound of feet is soft, then heavy; the head turns late; it loses interest | one step about 1 s, head turn 1.5-2 s, look 2-3 s | low, wide, from inside; tilts up because it has to |
| W2 | stalk, a full stop with the neck folded, strike, a hold with the prey | stop 2-3 s, strike under 1 s in slow footage, hold 2 s | side on, fixed |
| M3 | empty nest at rest; a head at the rim; one look round; grab; gone; the nest again, one fewer | rest 2 s, look 1 s, grab 0.3 s, gone 1 s, nest 2 s | fixed at the nest: the thief comes to the camera |

## Beat tables (STARTING VALUES; the blocking pass checks them)
**The giant, 12.0 s.** Lens: 24 to 35 mm look except 5. All cameras on one side of the line creature-giant.

| Still | Time | Beat | From | Camera |
|---|---|---|---|---|
| g1 | 0.0-1.7 | a step stops half way; pebbles jump | M1 stop, M2 soft feet | 0.3 m high, 38 deg, still |
| g2 | 1.7-3.0 | head up at the sound, body goes down behind the rock | M1 listen, down | 0.4 m, 38 deg, slow drift |
| g3 | 3.0-4.8 | a foot as tall as itself comes down beside the rock | M2 legs first | behind it, 0.4 m, 50 deg |
| g4 | 4.8-6.6 | the tilt: there is always more of it | M2 tilt | same place, eased tilt to 62 deg |
| g5 | 6.6-8.0 | the head comes round and stays. No sound | M2 head turn, look | from the ground, 40 deg, still |
| g6 | 8.0-9.2 | what it sees: a rock and a speck | W1 one wide frame with both | over its back, 11 m, 44 deg |
| g7 | 9.2-10.4 | it goes; the creature lets its breath out | M1 still after | 0.4 m, 42 deg, slow drift |
| g8 | 10.4-12.0 | small thing, big thing, the way out behind | release | 1.5 m, 48 deg, slow rise |

**Egg theft, 7.2 s.**

| Still | Time | Beat | From | Camera |
|---|---|---|---|---|
| e1 | 0.0-1.4 | three eggs; the parent walks off | M3 rest | at the eggs, 0.5 m, 40 deg, still |
| e2 | 1.4-2.6 | a head in the grass | W1 parts, M3 head at the rim | same height, 34 deg, slow push |
| e3 | 2.6-3.6 | it stops over them, mouth open | W2 full stop | side, 0.5 m, 40 deg |
| e4 | 3.6-4.2 | the snatch (0.3 s) and a hold | W2 strike and hold | nearer, 40 deg |
| e5 | 4.2-5.8 | it runs; two eggs and a gap | M3 the nest again | at the eggs, 38 deg, still |
| e6 | 5.8-7.2 | the parent sees which way it goes | hand back | behind the player, 1 m, 42 deg, eases to the game's camera |

The player is somewhere else when it happens, so e1 and e6 are staged: the real player is not moved, and the hand-back is behind the eyelid.

**Evolving, 7.0 s.** It takes the place of the hatch of today (3.6 s) for the first evolution only; a later change at the nest keeps the short one.

| Still | Time | Beat | Camera |
|---|---|---|---|
| v1 | 0.0-1.2 | the old body curls up in the nest | 0.5 m, 38 deg |
| v2 | 1.2-2.4 | an egg; the family leans in, still | 0.5 m, 38 deg, slow push |
| v3 | 2.4-3.4 | the first thing out is the new part | near, 36 deg, still |
| v4 | 3.4-4.6 | something bigger stands up, against the light | 0.3 m, 38 deg |
| v5 | 4.6-5.8 | the new body, whole; it calls | 0.35 m, 38 deg, short orbit |
| v6 | 5.8-7.0 | it looks at the pass: what comes next | behind it, 1 m, 42 deg, eases to the game's camera |

v3 shows the part just bought when it sticks out (spines, horns); otherwise the shell only cracks.

## Storyboard
Stills posed in the real valley: `cine_storyboard.gd` -> `docs/evidence/cinematics/storyboard-{giant,egg,evolve}.jpg`; owner page `build/parts-review/cinematicas/storyboard.html`. The giant's and the evolving stills are lit at 17:00 (`day_night.force_hour`, a picture setting: the world's clock is not touched), sun behind the giant. In play the hour is whatever it is, night included: to pin it for these shots is the owner's choice.
The staged giant scene in the code (`cine_shots.gd`, 4 shots) is an earlier draft, kept as the start of the blocking pass; it is not this storyboard yet.

## The giant's body
`godot/game/data/coloso.json`: the canon's Atalaya made heavier, classic head. Height over the forelegs 6.1 m, head 8.9 m; the starter: 0.65 m and 0.86 m. Shoulder to shoulder 9.4 times. The other candidate, the canon's Lanudo at 4.8 times its size: 5.9 m, head 6.6 m. Picture: `docs/evidence/cinematics/giant-bodies.jpg` (`cine_bodies.gd`).

## Cue list (nothing is rendered or heard yet)
Existing sounds only; gains are STARTING VALUES. Footfall gains follow the giant's real feet.

| Cinematic | Time | Sound | Gain, pitch |
|---|---|---|---|
| giant | every footfall 0.0-6.0 | step-0..2 | 0.3 rising to 1.0, 0.5 |
| giant | 5.6 | idle (breath) | 0.8, 0.5 |
| giant | 6.6-9.2 | silence, also the steps | 0 |
| giant | 9.2 | death (long breath out) | 0.6, 0.5 |
| giant | footfalls 9.6-12.0 | step-0..2 | 0.8 falling to 0.5, 0.5 |
| egg | 1.6 | grass-rustle | 0.4, 0.9 |
| egg | 2.6-3.6 | silence | 0 |
| egg | 3.7 | hit, then idle | 0.5, 0.7; 0.5, 0.6 |
| egg | 4.3 | grass-rustle | 0.7, 1.1 |
| egg | 6.0 | aggro (the parent) | 0.6, 1.15 |

# Round 3 (owner, 2026-12-23): fixes, acting, rough pass

Owner: "tiene mejor pinta, pero cuida mas la mandibula del gigante. y que garfio coja bien el huevo, de forma que tenga sentido"; "put eyes on our creature btw".

## How Garfio takes an egg
It has no arms: it takes it with its jaws, as a hyena or a fox does. The egg is the game's, 0.46 m (`EGG_H`). It stands about a head's length back, the neck goes out and down, the shut muzzle smells the shell, opens short of it, and closes on its near end; the egg hangs out in front, about 29 % of it behind the teeth. Filmed near profile, 0.6 m to the front, so the foreleg is clear of the jaws. Only when the jaws are round it does the egg follow them.

## Files
`cine_scene.gd` the place, the cast, the eggs, the light; `cine_puppet.gd` one actor; `cine_acts.gd` the acting, reusable and filmed alone (`cine_acts_film.gd`); `cine_shots.gd` the three staged cinematics and the long versions of the other three. A staged scene cuts without a blink.

## Switches (each in one place)
| Decision | Where | Now |
|---|---|---|
| Late afternoon light, picture only | `cine_scene.gd` `LIGHT_HOUR` | 17.0; -1 = the hour of the world |
| The first evolution has a cinematic instead of the hatch | `cine_director.gd` `EVOLVE_FIRST` | true; later evolutions hatch as before |
| Bite, friend, mound: a camera nudge of 1 s or less | `cine_director.gd` `LONG`, `ACCENTS` | short |
| The starter's own eyes (A244 gave it none; the new order wins) | `eye_looks.gd` `NATIVE` | on; look only, gone when the player adds an eye |
| Skip | unchanged | any key after 0.5 s |

## Place
Every shot is placed from marks: the nest, the raider mound, the giant's post ("Pass guard"), and a rock the scene brings. No coordinates.

# Round 4 (critic of the rough pass, 2026-12-23)
Lengths now: egg 5 shots, 7.15 s; giant 8 shots, 12.3 s; evolve 5 shots, 6.6 s, without the eyelids. The shots themselves are in `cine_shots.gd`. What changed against the beat tables above: the egg film ends on the parent's call; the giant's "it goes" and "the pass" are one shot; the call of the evolved body is dropped and the film ends on the pass. The hatch is `cine_shell.gd`: a crack, one piece, the top, the body out of the lower half.

# Round 5 (owner, 2026-12-24): storyboards for the opening, the first friend, the giant from afar

Owner: "wasnt garfio the one that stole the egg? perhaps it should start with a cinematic of it stealing it. another cinematic for befriending other species?"; "there should be a
cinematic of the giant at the far, and the game should advice you to go there"; "hint from the start, mark it at the end". Storyboards only: nothing is animated until the owner approves
(A258). Pillars 1 (befriend or kill), 4 (exploration pulls you). Stills: `godot/game/tests/cine_boards.gd` + `cine_boards.json` on `integration/alpha-candidate-4` 1a940657, seed 1; sheets in
`docs/evidence/cinematics/storyboard2-*.jpg`. All times and lenses are STARTING VALUES; the rough pass and `cine_test.gd` check them. Line numbers below are of that integration commit.

## Who steals the egg
| Where | Body | Source |
|---|---|---|
| Play: the scout that takes it, and all five at the mound | Espinodo, at 0.455 / 0.52 / 0.726 of its size | `stage_setup.gd:466-468` (species 2), `stage_world.c:15` (2 = espinodo), `stage_nest.c:558-566`, `island.gd:766` |
| Play: Garfio | one, alone, in its den, 155 m from the nest | `stage_setup.gd:448-454` |
| The cinematic of round 3 | Garfio | `cine_scene.gd:75` (this branch) |

The cinematic is wrong, not the game. A159 made the raiders Espinodos on purpose: their spines are the weapon the mound gives. **Recommended: the thief is an Espinodo everywhere.**
- Changing the cinematic: one body, a new grip (its mouth is `jaw_nipper`, two tusks that close like tongs; the skull solver of `cine_puppet.gd` is for Garfio's jaws), a new render of the egg clip. No sim, no golden.
- Changing play to Garfio: species, voice and trust of five animals, their fights (spines, charge, the six bands of `test_nest`), the mound's dressing, the spine reward (A159), the lone Garfio stops being the
  valley's one dangerous animal (A188), new goldens. A repaint only (Garfio's body on the raiders' rules) gives an animal that shoots spines it does not have.

**Its size is the second problem.** The scout of play is drawn at 0.455: the egg (0.46 m) is bigger than its head and hides it (still o3s). The approved egg clip looks right because its Garfio is drawn at full size, not at the scout's: the
driver rewrites the body's basis every frame (`actor_driver.gd:313`) and `cine_puppet.gd` does not put the size back as `island.gd:945` does (read in the code; the same slip was measured in these boards before they were
fixed). The stills use 0.726, the size of the raiders' leader. STARTING VALUE. To have it in play: the drawing only is one line (`island.gd` base scale), and then the body sticks out of its 0.42 m circle by about 0.25 m; the circle
itself is a sim change with new bands and goldens, and 42 is also how the scout is recognised (`stage_nest.c:72,640`).

## The opening, 11.8 s: main line with the giant in it
References looked at: W1 (parts first: spines before the animal), M3 (fixed at the nest; the thief comes to the lens).

| Still | Time | Beat | Camera (height, lens, move) |
|---|---|---|---|
| o1 | 0.0-1.1 | three eggs, one bigger in the middle; a sibling asleep on the rim | 0.95 m, 42 deg, still |
| o2 | 1.1-2.3 | striped spines come up behind the rim, then an eye; it looks at the eggs | 0.5 m, 36 deg, still |
| o3 | 2.3-3.8 | the tusks open round the end egg, close, lift | 1.0 m, 36 deg, still |
| o4 | 3.8-4.8 | it goes out of the picture with it; a gap in the straw | 1.0 m, 40 deg, pan 20 deg after it |
| o5 | 4.8-5.9 | over the ridge with the egg | 1.75 m, 40 deg, backs off before it |
| o6 | 5.9-7.3 | the camera stops at the crest and lets it go: stream, mound, the others | rises 2 to 7.5 m, 32 deg |
| g1 | 7.3-8.1 | the same camera lifts and turns left: mound at one side, the pass at the other | 7.5 to 25 m, 48 deg, 60 deg of turn |
| g2, g3 | 8.1-10.1 | far off, something enormous crosses the light between the cliffs and raises its neck | 20-25 m, lens closes to 12 deg |
| o7 | 10.1-10.9 | cut: the big egg cracks | 0.95 m, 30 deg, still |
| o8 | 10.9-11.8 | it stands, looking the way the thief went; the thief is still in sight. Control | eases into the game's camera |

Without g1-g3 (if the glimpse is refused) it is 9.0 s.

**Two endings, two games.**
| | A, recommended: it has the egg and you can still catch it | B: it is coming (today's rule) |
|---|---|---|
| Last picture | o8: the thief 14 m away, the egg in its mouth | v1: the hatchling is up, the thief at 18 m |
| First thing to do | run after it, bite it, the egg drops, pick it up; if it gets away, the mound | bite it before it reaches the nest |
| Sim | `cp_stage_raid_open` opens in the state RETURN, one egg held, scout on the straight line to its mound; everything after exists (`cp_stage_raid_hit`, the drop, the mound) | none |
| Eggs (lives) | 2 in the nest until you get it back | 3 |
| Tutorial | "move" stays first, then "bite" (`egg_scout` must wait for 14 m as `egg_coming` does, `first_steps.gd` `_wanted`) | none |
| Bot, golden | first-quest golden changes (now 4015 `013f320e700c9997`), `first_steps_test`, `goals_test`, `test_nest`, `test_first_loop` opening, pacing table (egg task 15.7 s today) | none |
| Weak side | a slow player loses the first chase | o3-o6 cannot be shown: no theft, no trip to the mound, so it does not answer the owner |

A third ending, the egg already inside the mound, is not proposed: the first task would be five raiders, and a lone starter loses to them (A187).

Hooks: `cine.play("opening")` before the first tick (sim paused; the state is the same if it is skipped); it replaces the hatch of a new game only; the egg clip of round 3 is not played as well.
Sounds (all exist): grass-rustle 0.9 and 4.0; idle low (the thief sniffs) 2.4; hit soft 3.2; step 4.8-7.0; **giant step, one, 0.6 s after its foot lands** 9.2; hit x2 (shell) 10.2, 10.6; idle (first breath) 11.2.
Risks: 11.8 s before the first control is long (skip after 0.5 s, once per save); the tail club looks like an egg from behind, so o4 and o5 are seen from the side and the front; the camera's climb passes near tree crowns;
the sibling asleep is the only reason nobody defends the nest.

## The giant from afar
**What there is today.** Nothing from afar. `cine.by_sight` is off during the first quest (`first_quest.gd:110-111`), the giant stands still when the camera is over 140 m away (`cine_giant.gd` `AWAKE_M`).
Share of its 8.9 m over the land (measured, terrain only) and its height on a 720 px picture at 48 deg:

| From | To the giant | Seen at 2.5 m / 5 m up | Height |
|---|---|---|---|
| nest | 174 m | 0 / 0 % (all of it needs 26 m) | 41 px |
| ridge to the mound | 162 m | 0 / 0 % | 44 px |
| stream before the mound | 154 m | 0 / 0 % | 46 px |
| ridge to the herd | 160 m | 0 / 5-10 % | 45 px |
| rise behind the herd | 125 m | 60 / 100 %, but trees cover it in the stills | 57 px |
| rise before the overlook, 37 m short of it | 77 m | 45 / 100 % | 93 px |
| overlook | 40 m | 100 % | 179 px |

The **notch of the pass** is in the sky from the nest already (g4). It is the landmark; it only needs life in it.

**Placement A, in the opening (decided: "hint from the start").** g1-g3 above, 2.8 s. No face, no foot: the rise in front of it hides the legs, haze flattens it, the step arrives late (174 m / 343 m/s = 0.5 s).
The 12 s encounter at the overlook keeps the hoof, the jaw and the look.

**Standing hints, no text, no mark, never on the card:**
| Hint | Needs | Cost |
|---|---|---|
| The notch, seen from the nest | keep trees out of that line (`greybox_landmarks.gd` routes) | nothing |
| Birds circle in it (g4, g5) | one flock of `flier_flock.gd` with its home at the pass | small |
| Its call from there, every 60-90 s, never in a fight or a song | a timer and `Audio.play_at` with a far range | small |
| A sibling looks that way and back after the call (g5) | `family.gd` look target for 2 s | small |
| Dust over the pass | a far particle that reads at 174 m | medium, not needed |

The mark, the distance and the title stay as they are: only the last task, after evolving.

**Placement B, a reminder of 3 s, optional (the framing of g5, with the new body).** When the last task opens: the camera is behind the new body, the call, the head turns to the notch, the birds go up. Not a second sight of the giant. Recommended only if a
playtest shows that people have forgotten the pass by then; the call may be enough.

Hooks: haze nearer than its constant (`look.gdshaderinc` `AIR_START` 140 m; stills use 95 m) as a shader global that only the cinematic moves; the giant awake beyond 140 m while its shot lasts; it walks 4 m at its post.
Risks: at low quality the far trees change; the giant takes the same light as the near ones, so without the haze it melts into the rock.

## The first friend, 7.4 s
Only the first bond; later ones keep the camera accent of 1 s. References: W1 (herd and lens at the animal's height); the ethogram of Torres Borda et al. 2024 (affiliative approach with ears forward, nose to nose,
light touch with the nose; the approached one holds its place) and the facial ethogram in PeerJ 19309 (nose forward is the commonest head movement in friendly contacts); both read as search extracts, not whole. No footage of a greeting is on disk: find some before animating.

**In play the leader never becomes the friend** (`stage_nest.c:301,309`): it judges, another of the herd comes. The storyboard tells that.

| Still | Time | Beat | Acting | Camera |
|---|---|---|---|---|
| f1 | 0.0-1.1 | 4.8 m apart; the whole herd looks | leader: head high, weight back, ears at the player; player: low, still | 1.0 m, 46 deg, still |
| f2 | 1.1-2.1 | the last phrase | chest fills first, then neck, then jaw; the eyes stay on the leader | 0.75 m, 30 deg, still |
| f3 | 2.1-3.1 | it has heard | one ear turns, then the other; a blink; the lids drop a little; the head tips; last the breath goes out | 1.0 m, 30 deg, slow push |
| f4 | 3.1-4.1 | it steps out of the nest, head low | one step, stop, one step; the player does not move, only its eyes | 0.8 m, 36 deg, still |
| f5 | 4.1-5.2 | its nose on the leader's brow | the small one stretches, the big one stoops; both shut their eyes; 0.4 s with nothing moving | 0.75 m, 30 deg, still |
| f6 | 5.2-6.3 | the leader looks back; another comes; the rest go back to grazing | heads go down one after the other | 1.25 m, 42 deg, still |
| f7 | 6.3-7.4 | they walk off side by side; each looks once at the other | steps not in time with each other | 1.5 m, 46 deg, eases into the game's camera |

Sounds: the player's last phrase (the song's own notes) 1.2; silence 2.1-3.0; idle low (the leader's breath) 3.0; grass-rustle 3.2; idle soft, two together 4.6; the herd's three notes, quiet 5.6; steps 6.3.
Hooks: at `CP_STAGE_EV_BOND_MADE` when it is the first one; sim paused; doubles for the leader and the friend, the friend's real place given back behind it at the cut; the wild ones hidden meanwhile.
Risks: **today the friend does not follow.** After the bond the player must send a sibling home (the pack of 3 is full) and press U (`goal_guide.gd` `friend_slot`, `friend_join`); a film that ends walking together would lie.
The heads differ in size and height (nose to nose does not fit; nose to brow does): contact has to be solved, not posed. Rondo has slit pupils and hard brows: if the lids do not soften it looks angry.

## Questions for the owner
1. The thief: an Espinodo everywhere? **Recommended: yes.** And drawn bigger, about the size of their leader? **Recommended: yes, in play too, tried first as a drawing.**
2. After the opening, is the egg already in its mouth and you run after it (A), or is it still coming (B)? **Recommended: A.**
3. The first friend joins at once, and if the pack is full a sibling goes home by itself? **Recommended: yes, the first time only.** If not, the film ends at f6.
4. The reminder of the pass after evolving (B, 3 s)? **Recommended: not yet; the call first.**

# Round 6 (owner, 2026-12-24, A263: "yes to all"): the opening, the first friend and the hints, animated

Pillars 1 and 4. Tracker test advanced: the first-loop play test (the opening reads; the first task is a chase). Data in `cine_shots.gd`, acting in `cine_acts.gd`. All numbers marked S are STARTING VALUES checked by
`cine_film.gd` (measures every frame) and `cine_test.gd`.

## What play calls
| Call | When | Ends |
|---|---|---|
| `island.cine.play("opening")` | a new game, before the first tick, with the egg already stolen (`opening-rules.md` 1). **Nothing calls it yet** (place below) | eases (0.9 s) into the player's own camera; the thief is where the world has it |
| `island.cine.play("first_friend", {friend, leader, sent_home})` | `first_quest.gd` calls it already; here also at `BOND_MADE` (event 36, 6) | behind the eyelid; the bodies in the film are doubles, the real ones are untouched |
| `island.cine.hints.hint()` | proposed: 20 s after the egg is home, then every 60-90 s with no fight, song, menu or cinematic, until the last task. It refuses to repeat within 25 s | the far call, the birds rise, 0.55 s later the nearest brother looks at the pass for 1.9 s |
| `hints.call_out()`, `hints.glance(i)`, signal `called(from)` | the same in parts, for play or a real sting | |

- **The cut from the opening to play, measured** on the trial merge with candidate 5 (4b379ce4; nothing later there changes the game's code), `cine_film.gd -- id=opening check`, HANDOVER lines: tick 0 before and after; player 0.000 m and
  0.0 degrees apart (candidate 5 already starts it facing the thief); thief 0.046 m and 0.0 degrees apart, same size 0.726, 14.00 m from the nest with its back straight to it; the egg in its tusks 0.078 m.
- Where play calls it: `island.gd`, the line after `stage.paused = _stage_was_paused` at the end of the build; new games only (tick 0, no save, no scenario).
- `tusk_grip.gd` (candidate 5) and `cine_tusks.gd` are the same solver with the same numbers. **Keep `tusk_grip.gd`**, because play needs it: add `face_from_head`, `now` and `put` from `cine_tusks.gd`, change the preload in `cine_puppet.gd`, delete `cine_tusks.gd`.
- `craneo.gd` at the merge: candidate 5's file (licence), **plus** this branch's `"coloso"` entry (in DEFAULT_ON, V3_BY_NAME, the list in `applies`, and its table) and `mouth_dark`: without them the giant loses the head the owner approved. Its
  sources are CC BY 4.0. That is how the trial merge the clips are filmed on was resolved.
- **The giant's face in play must be the approved one (owner, 2026-12-25: "remember that the giant face should be updated", "to the one we said ok").** Today it is only on `ui/cinematics`; every play branch, candidate 5 included, still has the
  old one. It is three things together: `coloso.json`, the `"coloso"` entry of `craneo.gd`, `mouth_dark`. After the merge, put a still of the giant in play beside `docs/evidence/cinematics/giant-head.jpg`; its caribou and moose skulls and horse jaw (CC BY 4.0) need their credit lines.
- The thief's head flew up twice in a second in the peep: the action solver's ground rule answers each step of a small low body with the whole neck. The doubles of the films use a solver without that rule; play still has it (worth a look when an Espinodo walks).
- One shot alone, for the trailer: `cine_film.gd -- id=<film> shots=<from 0> size=1920x1080 every=2 out=<dir>`, with a virtual screen of that size (`xvfb-run -s "-screen 0 1920x1080x24"`). Not tried at that size yet.
- The old camera nudge for a friend is gone: the first one has its film, later ones nothing.
- The birds are always over the pass and are not in the sim: nine Alariz, drawn 1.7 times their size, led round circles of 9 to 14 m at 30 to 50 m (their own flight needs 37 m to turn and leaves the gap).

## Light
The opening is lit as play is at that minute (10:00): no fixed hour, no other sun, so there is nothing to jump at the hand-over. Only two shots change anything and both are cut away from before the end: the giant's (sun off the bodies,
ambient 0.45, depth fog 168 to 300 m) and nothing global stays changed. The other films keep the late afternoon behind an eyelid. The first friend has the sun on the bodies at 0.55 to 0.65: at full the whites burn out in the new valley light.

## The grip
`cine_tusks.gd` finds where the egg sits between the two tusks from the mouth's own meshes, and the angle at which both touch it. Neck solver as for the jaws. A small body now walks in a world blown up by 1/size, so its feet stand still.

## References and what has none
No footage of a greeting was found and none was downloaded. From the written notes of round 5: ears and head to the caller, the approach with a low head, nose to nose, the one approached holding its place.
**Without any reference, invented:** the head tipping to one side, both animals shutting their eyes at the touch, the held stillness, the leader looking back to pick a companion, the last glance as they walk. The storyboard's nose on the brow
became nose on nose: with Rondo's long muzzle the small one had to stand on it to reach the brow.

## The closing image (A266.1): `island.cine.play("beyond")`
Pillar 4. The giant goes on through its pass; the camera follows, rises between the cliffs and over them, and the outside is there for the first time: 7.4 s. Option A of three; stills of all three on the owner's page
(B: the pack at the overlook at dusk, the giant settling; C: the giant looks and blinks once, which repeats the shot the giant's film already has as its best one).

- **What is out there is the island of the plan, not scenery for the shot**: `data/islands/primigenia.island.draft.json` (A211.2) baked by the game's own terrain code to 40 m cells (`godot/devtools/bake_far_island.gd` -> `far_island.bin`, 64 KB),
  with the valley at its middle: heights and biomes are its own; colours and the fine grain (noise) are by eye, S. The needle is the greybox's own. The alpha's valley does not have this land: behind the pass there is only sea today.
- **What moves** is the sand plume of the dune sea, on Tragarenas' own loop (`world-atlas.md` 2a). The worm has no body yet, so none is shown. 60 m/s, S: at a creature's speed nobody sees it move from 3 km.
- No creature species is promised, no text.
- **Hook for play:** in `_meet_giant()`, after `await cine.finished`, call `cine.play("beyond")` and await again, then `_end_soon(0.0)`. It returns false in a fight (A265.4); then go on to the card.
- **Before the card, and its last picture behind the card.** `cine.kept` holds that picture (without the bars), for `end_card` to use as its backdrop; null when it was skipped or nothing is drawn. As a backdrop only, the rise is lost under text;
  as a film only, the card opens on the valley floor again and the promise is gone.

## Owner's words on 2026-12-25, for the coordinator to register (DESIGN.md, tracker; no ids taken here)
**Trailer.** Owner: "so its just going to be a straight trailer of the gameplay? shouldnt we make it a bit more epic? I mean it can be cool but can it be cooler?" Proposed: open on the giant's footstep; low cinema cameras with the screen hidden for
the chase, the mound and the spines fight; one rhythm from heartbeat to drums to silence; quick cuts of many evolved bodies as the high point; end on the island behind the pass; about 50 s; a new storyboard first. Asked: may it show the island,
and music or only the game's sounds. Answer: "yeah. only sounds, and for the notes and drums for the befriending ok." Read as: yes to the new cut and to the island (his "yeah" was one word for all of it; confirm the island on the new storyboard), no composed music.

**Songs, difficulty and the giant.** Owner: "make more complex melodies maybe. perhpas you need to get a singing organ in order to unlock another note. there should be an easy to befriend species and hard. same with killing. easy to kill species
and harder one. then the giant, you need some kind of strategy either to kill it or to befriend it."
- Agrees with what is accepted: A192, A220.1 (voice grows 2, 3, 5, 8 notes), A234, A235 (an organ adds notes); A165, A166 (easy and strategy species); A167 (the giant is beaten by luring it into a pit or dropping rocks), A204 (or led away without a fight).
- New: the giant can be **befriended**, by strategy, as the other way to beat it.
- Not said: whether any of it goes in the alpha, where the giant is only seen. Asked of the owner; nothing built.

**Upgrades and a stress test of the fight.** Owner, after the answer above: "ok. Ill make a single upgrade for attacking (spitting gland/ spikes) and another single upgrade for befriending. perhaps we can make a stress test on the attacking core loop to see if we can improve it".
- Read as: the alpha has two upgrades, one for fighting and one for befriending (the singing organ and its third note). Open: spit or spikes. The spikes are already in the combat pass (A265.4); a spit is a new attack, which A265 leaves for after the alpha.
- The stress test was proposed, not started: it belongs on `fix/combat-pass` once its changes are in.

## Where the films stand (stopped 2026-12-25, on the owner's stop recorded in STATUS)
Finished frames in `cinematics-trial/build/cine/S-<id>/`: opening, beyond, first_friend and egg, every shot. Not done: pass_hint, the check of every frame, sound and encoding (`build/enc2.sh`), the egg clip for `build/web/`, the owner page. `build/seg.sh <id> <shots>` skips finished shots.
