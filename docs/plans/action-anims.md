# Plan: an animation for every attack, status and social move (Opus, 2026-11-30)

Status: **plan, 2026-11-30. Nothing here is approved to build.** Opus planner, Markdown only. Pillars: **1** (befriend or kill, both fun: the social moves must feel as good as the attacks), **2** (some creatures need a strategy: you can only out-think a foe whose tell you can read), **6** (your body, your rules: every move works on any creator body), **7** (real biology, bent a little).

Owner ask (2026-11-30): "we need also animations for every other attack and befriending patterns that we dont have still". The owner's rule for taste-heavy animation (memory, A60): **design first, then one action at a time, 3-4 versions, the owner picks.**

Reads with: `.claude/skills/cpore-motion` and `docs/canon/MOTION.md` (A34; its §5 failure table is the review checklist), `docs/godot/PLAN-actions.md` (the action layer, G77), `docs/plans/combat-roles.md` §2-4 (roles, statuses, attack list), `docs/plans/loop-lab.md` §4-5 and §8 (song, A192), `docs/plans/befriend-port.md` (S7, S8), `docs/plans/world-atlas.md` §4-5 (species, organs).

Number tags: **[code]** read from main 65ad7740; **[A..]** an owner decision; **[src]** an outside source (each round's brief also proposes 2-3 public reference clips for the owner to approve, A60); **[C]** computed here; **[S]** a starting value, checked by the test named next to it.

## 0. Summary
1. **The catalogue has 73 actions:** 15 attacks in C, 31 planned attacks, 13 statuses and 14 social moves. On top come 12 role moves (kite, pant, scoop, brace, stoop and the like).
   - **23 exist** in Godot today: 10 of the 15 C attacks, 10 of the 14 social moves and 3 of the 13 statuses.
   - **50 are missing**: 5 C attacks, 4 social moves, 10 statuses and all 31 planned attacks.
   - The owner picked versions only for bite, pounce, roar, spit and the context variants (A63-A75). **Every social action in Godot is the older generic version**: the A77 picks and the 16 accepted body cells (A80) were never ported (befriend-port S7). Sing notes (A80) do not exist in Godot (befriend-port S8). That is why singing looks missing.
2. **C attacks with no animation at all:** `claw_swipe`, `stomp`, `quill_volley`, `spine_volley` and `curl_up` have move rows [code combat.c:63-74] but no action file, so they play only the shared `windup` crouch. The gallery marks them BUILT anyway (`data/combat-grid/attacks.json`).
3. **Four gaps in the action layer** block about half the list:
   - the **legs stepper** (PLAN-actions step 13: `gesture`, `hop`, `pivot`, `brace`): the validator accepts these leg modes, but nothing implements them [code: no `action_legs.gd`];
   - **one scalar for the arms** (`arms` turns `h.arm.rotation.x`) [code action_rig.gd:37];
   - **emitters only at the mouth**: A124 wants "the coating wherever the gland is";
   - **no status layer**: the feed carries `fear` and stagger, not burn, slow, bleed or knockdown [code action_feed.gd].
4. **Pipeline:** an **in-Godot action lab** renders 4 variants (plain action JSON, no code per variant) on the real creator bodies, with live meters. A **clip page** exported from it (`web/gaitlab/actions.html`) gives the owner the same star and "Copy choices" flow as the gaitlab pickers, on any screen. The pick becomes `data/<action>.json` and is checked on 5 body plans: starter B, biped, hexapod, legless, big quadruped.
5. **Order:**
   - Infrastructure first: the lab, then the stepper in parallel.
   - Then the **social moves**: sing first. It starts from the parallel `game/song-world` agent's basic sing, dance and pose, which become variant A of each round.
   - Then the **5 C attacks with no animation**, then polish of the other C attacks, then statuses.
   - Then the planned attacks brief by brief as CR-2..8 bring their creatures.
   - **About 67 agent-days in all (plus about 6 later); about 32 before the first planned attack; the social block alone is about 19.5.**
6. **Gates on every action:**
   - **telegraph:** the readable wind-up pose is reached within 100 ms of C's wind-up start, so it shows for at least W − 100 ms before the hit; a move meant to be dodged on its tell shows for at least 400 ms;
   - **planted feet** slip under 1 cm (p95);
   - **hit sync:** visual contact lands within ±33 ms of the C hit tick;
   - **readable at 30 m:** the silhouette changes by at least 15 % at the default camera;
   - **no canon §5 failure** on any of the 5 bodies.

## 1. What the action layer can do today [code]
- **Data-driven:** an action is a JSON file (`cpore.action/1`) of tracks on about 24 semantic channels: `root.*`, `head.*`, `neck.coil`, `jaw.*`, `tail.*`, `body.inflate`, `display`, `arms`, `lids`, `sacs`, `still`. Variants carry `has`/`lacks` caps: `jaw`, `pinch`, `beak`, `fauces`, `proboscis`, `tail`, `arms`, `wings`, `crest`, `sacs`, `horns`, `plates`, `legless`, `biped`, `upright`, `quadruped`, `multi`, `graviportal`, `long_neck`, `rigid_head`. **A new variant is a data file, not code.** That is what makes 3-4 versions per action cheap.
- **Timing:** time is in C ticks, `w`/`a`/`r`/`s` segments. The layer stretches each segment to the **observed C phase length** (`action_clock.gd`). So when a part tier adds a wind-up tick [code combat.c:891-893] the tell stretches with it. The impact event sits at `a:0`, the C hit tick. Dash moves (charge, peck, pounce) take their impact from the C HIT event.
- **Context variants** (A72-A75) exist for bite, pounce, spit and roar: `_walk`, `_gallop`, `_far`, and set B `_b`.
- **Effects today:**
  - `action_fx.gd`: spit blob and shot (jet, glob, lob, charged lob), acid sizzle, acid puddle, roar ring, food crumbs;
  - `impact_fx.gd`: hit-pause 60-90 ms, flinch, dust, sparks, flash, shake;
  - `game/actors/flame_fx.gd`: flame cone and burn on the body.
- **Legs:** `free` and `plant` work. The reach guard keeps planted soles fixed (< 0.5 mm in `run_tests.gd`). `gesture`, `hop`, `pivot` and `brace` do nothing yet, so `bond_hop` (legs `hop`) never leaves the ground.
- **Browser labs with takes the owner never picked** can become variant sets without a new round:
  - `oil.html`: oil vomit, ignition, flamethrower, 4 takes each;
  - `ice.html`: ice spike, frost breath, ice bridge, 4 each;
  - `engulf.html`: 4 swallows (A84);
  - `lab/artillery`: throws (A104, A125);
  - `signature.html`: A94 kept flamethrower, boiling spray, sonic snap, blinding spit, electric discharge, water jet, stink cloud, blood squirt, quill storm, ground pound and tail club.

## 2. The catalogue
Each entry gives, in this order: **today** (quality) · **missing** · **phases** (W wind-up = the tell, A action, R recovery, with C ticks at 10 Hz; for social moves, the beat) · **reference** · **needs → fallback** (the body parts used, and what a body without them does) · **granted by** (the part or organ).

"Quality" scale: **picked** = owner-picked and ported; **v1** = a generic first pass, never judged; **stand-in** = another action plays; **none**.

### 2.1 Social moves (14; first in the order)
Timing rules for all of them [code, A192]:
- Social actions are `cosmetic` and keyed to the C action or event.
- The beat is 12 ticks (1.2 s), with a rhythm window of ±2 ticks read at the end of the wind-up.
- In song mode each note is a C event 39. Its visible accent (throat swell, jaw open, note glyph) lands within ±1 render frame of that event [S, AN-S1].

**sing** (befriend verb and the song duel)
- **Today:** v1, generic (`sing.json` 2/8/2: head up, jaw oscillation at 2.2 Hz, sacs on the beat). The A77 pick (**bird trill**) is not ported, and there are no note glyphs. In the open world only the old verb-11 path triggers it [code stage_ui.gd:920]. The owner flagged it as missing.
- **Missing:**
  - the trill pick, and the per-body cells of `befriend_bodies.html` (armed: chest-beat; bird: puffed throat and wing flicks; octopus: siphon hum; snake: hiss and rattle);
  - one throat pulse per note, tied to the note event;
  - sing notes (A80: own glyphs, one per pulse, rise about 1 s, sway, species tint, cracked when wrong).
- **Phases:**
  - W (2 ticks): inhale, the chest lifts, the head rises toward `sky_target`;
  - A: per note, a throat swell plus jaw open of 80-120 ms; a higher lane lifts the head higher (≥ 5 % of hip height between lanes 1 and 5, LT11);
  - R: exhale and settle.
- **Reference:** the trill of a singing songbird [src: throat and syrinx pulse; the A77 lab]. For frogs, the vocal sac inflating once per call [src].
- **Needs → fallback:**
  - jaw → beak gape; no jaw (trompa, snout_trumpet) → a trunk weave (as in `sing.json`); no mouth hook → a hum (inflate plus sacs);
  - legless → rear up and sway;
  - sacs → chest inflate only.
- **Granted by:** any mouth (3 notes); voice organs (`cresta`, `snout_trumpet`, `trompa`, `beak_crusher`, throat sac) give 5 or 8 notes (loop-lab §4.1). Voice organs also change the pose: crest resonator bob, trunk lift.

**song mode stance and pulse** (`sing_stance`, `throat_pulse`)
- **Today:** v1, built in LL-1 (head up, neck long, jaw a little open; one swell per note). Used by the song arena only.
- **Missing:** a pick round with the same 4 variants as sing (they are its sustained form), and wiring it in the open world. **The `game/song-world` agent is doing the wiring now; this plan does the look.**
- **Phases:** the stance is held as long as Tab is on. A pulse is 1/3/2 ticks around each note event.
- **Reference, needs, granted by:** as for sing.

**listen** (the player's creature while the wild one sings its phrase; the wild one while you answer)
- **Today:** none. The `attend` stance (head turned to the target) is the stand-in.
- **Missing:** a listening pose that reads at a glance: head cocked toward the singer, still body, ears or crest forward. On a liked phrase, a small sway on the singer's beat.
- **Phases:** no wind-up. A pose held over the phrase. A one-tick "got it" settle when the count-in starts.
- **Reference:** the head-cock of dogs and birds localising a sound [src: head tilt in dogs, Sommese et al. 2022, Animal Cognition, recall, verify]; birds turning one eye or ear toward a call [src].
- **Needs → fallback:** neck → head roll (`head.roll` exists); rigid head → a body yaw; legless → raise the front third.
- **Granted by:** everyone. Sensory parts (`oreja`, `antena`) get a twitch on each note.

**mirror** (the listener bobs on a Perfect note)
- **Today:** v1 (`mirror.json`: head bob, tail flick). Fine as is.
- **Missing:** amplitude by mood (a bigger bob near bond). It joins the listen round.
- **Phases:** 1/3/2, accent on the judged note ±1 frame.
- **Reference:** call matching between duetting birds [src: duet coordination in wrens, Mann et al. 2006, recall, verify].
- **Needs:** head. **Fallback:** a body bounce.
- **Granted by:** everyone.

**dance** (befriend verb; in song mode WASD gives 4 steps, LL-4)
- **Today:** v1 generic (`dance.json`: root sway, roll, display). The A77 pick (**bob-and-weave**) is not ported. No dance steps.
- **Missing:**
  - the pick and the body cells (armed: diagonal stomps and claps; bird: wing-flap hop; octopus: arm wave; snake: cobra sway);
  - the 4 steps of LL-4: bob, step left, step right, stomp;
  - **real foot lifts, which need the stepper** (§4.1).
- **Phases:** each step is W 1 tick (the weight shifts to the support side) · A 2-3 ticks (lift and place, the stomp lands on the beat tick) · R 1-2 ticks. A held dance loops on the 12-tick beat.
- **Reference:** courtship dances that are rhythmic stepping:
  - sharp-tailed grouse foot stamping [src];
  - blue-footed booby high-stepping (the feet lifted high, one at a time) [src];
  - peacock spiders as the extreme [src: Girard et al. 2011, recall, verify].
- **Needs:** legs (stepper `gesture: stomp`), tail sway, arms wave.
- **Fallback:** legless → weave (S-curve sway); no arms → no waving; multi → front pair only.
- **Granted by:** everyone. `foot_spring` or `foot_hoof` widen the window and add a hop.

**pose / show-off** (befriend verb; Space on a star gem, LL-4)
- **Today:** v1 generic (`pose.json`). The A77 pick (**crest display**) is not ported. The rule "pose only with a display organ" (A77) is not enforced by the animation.
- **Missing:** one show-off per display part (loop-lab §4.5), each a variant set:
  - `frill_fan`: fan flare;
  - `cresta`: crest bob;
  - horns (`cuerno`, `horn_crown`): horn toss;
  - tail: tail flag;
  - wings: wing spread;
  - `lure_lantern`: glow pulse;
  - colour-change skin: a skin wave (octopus cell).
- **Phases:**
  - W (4 ticks): gather and lift (rise to full height);
  - A (8 ticks): the flare hits on the beat and is held still (`still`: 1, so the idle is frozen);
  - R (2 ticks): fold.
- **Reference:**
  - the frill-necked lizard's frill (Shine 1990, Biol. J. Linn. Soc.) [src];
  - the peacock train rattle [src];
  - the bird-of-paradise wing and cape display [src].
- **Needs:** a display part (this is the only animated channel; `display` already drives `sway` and `wing` hooks).
- **Fallback:** none by rule (A77). No display part means no show-off, and the key is greyed.
- **Granted by:** `frill_fan`, `cresta`, horns, tail, wings, `lure_lantern`, mimic skin.

**charm** (befriend verb)
- **Today:** v1 generic (`charm.json`: head reach, head roll, lids, tail wag). The A77 pick (**preen/show-off**) and the body cells are not ported (armed: offer food with both hands; bird: preen, then offer a feather; octopus: offer a shell; snake: coil-and-nuzzle).
- **Missing:** the picks; the offer variants need the arm channels (§4.2).
- **Phases:** W 1 tick (head lowers, eyes half shut) · A 6 ticks (preen strokes or a low approach with the head turned aside: an appeasement signal) · R 2 ticks.
- **Reference:** allopreening in parrots [src]; play bows and head-lowering appeasement in canids (Bekoff 1977) [src].
- **Needs → fallback:** neck → body bow; arms → offer with the mouth (as `gift`); legless → nuzzle.
- **Granted by:** everyone.

**gift** (offer food)
- **Today:** v1 (`gift.json`, 2/1/3). The mouth carries it; the variant for bodies with arms exists.
- **Missing:** it joins the charm round; a real hand offer needs §4.2.
- **Phases:** W: lower the head, push the item forward · A: release · R: step back.
- **Reference:** courtship feeding in birds [src].
- **Needs:** mouth or arms. **Fallback:** a snout push.
- **Granted by:** everyone.

**bond hop** (the moment of bonding)
- **Today:** v1 (`bond_hop.json`: head and tail). **Legs `hop` is not built, so it does not hop.**
- **Missing:** a real hop (stepper `hop`); a pick between a hop, a spin or a run-around circle.
- **Phases:** W 2 ticks (crouch) · A 4 ticks (leave the ground, peak 0.12 body heights [S]) · R 3 ticks (land, wag).
- **Reference:** "pronking" or stotting in springbok (a vertical bound with stiff legs) [src]; play hops in young goats [src].
- **Needs:** legs. **Fallback:** legless → a coil bounce; graviportal → a front-feet hop only.
- **Granted by:** everyone.

**recruit trot**
- **Today:** v1 (head up, tail wag; the loco does the trot).
- **Missing:** a check on 5 bodies; a variant with a glance back at you.
- **Phases:** cosmetic over C's follow move: a 1-tick start, then a loop, then a 3-tick settle beside you.
- **Reference:** a dog joining its owner's side ("heel") [src].
- **Needs → fallback:** tail and head carry it; no tail → head only.
- **Granted by:** everyone.

**send home**
- **Today:** v1 (head low, turn away).
- **Missing:** as for recruit trot. A variant that looks back once.
- **Phases:** over C's disband move: W 2 ticks (head down) · A loop · R 4 ticks.
- **Reference:** submissive departure: lowered head and tail [src: canid body language].
- **Needs, fallback, granted by:** as for recruit trot.

**calm** (a free-melody motif of LL-5: the listener's response; also the `calmed` status, §2.4)
- **Today:** none.
- **Missing:** the response: the crest droops, a slow blink (`lids`), the body lowers, a sigh (one inflate cycle). A calmed foe in a fight stops at once, even mid-wind-up.
- **Phases:** a 4-tick ease-in starting at the motif's last note, held, a 6-tick ease-out.
- **Reference:** relaxation signals: slow blinks in cats (Humphrey et al. 2020, Sci. Rep.) [src]; lowered posture [src].
- **Needs → fallback:** lids → a head drop; crest → a body drop.
- **Granted by:** the singer's voice (calm motif).

**lure** (a motif: the listener follows for 10 s)
- **Today:** none.
- **Missing:** an "intrigued" orient (ears and head up, a step toward you), then a follow gait with the head held toward you.
- **Phases:** a 3-tick orient on the last note, then a C-driven follow loop.
- **Reference:** cattle and sheep following a herder's call [src].
- **Needs:** head. **Fallback:** body yaw.
- **Granted by:** the singer's voice (lure motif); *Low step* for grazers.

**rally** (a motif and the pack call, pack-roles §6)
- **Today:** none.
- **Missing:**
  - the caller: chest up, a sharp call;
  - each member: a head snap toward the caller, then a sprint to it (staggered start, 0-3 ticks per member [S], so the pack does not move like an assembly line, A124).
- **Phases:** caller W 2 / A 3 / R 2. Members: 1-tick head snap, then C's regroup move.
- **Reference:** wolf rally howls and group convergence [src].
- **Needs:** throat. **Fallback:** a head toss.
- **Granted by:** the voice (rally key).

### 2.2 Attacks with a move row in C (15)
C ticks [code combat.c:56-76]. Face-off rules: bite and claw step 0.8 m in their active tick; peck gathers 6 [code CP_FACEOFF_MOVES]. The **telegraph lead** column is the minimum time the readable pose must show before the hit: W − 100 ms (AN-T2), and never under 400 ms for a standing move with W ≥ 6 ticks (AN-T3, §6).

| Move | W/A/R ticks | Telegraph lead [C] | Today |
|---|---|---|---|
| bite | 3/1/2 | ≥ 200 ms | **picked** (A64 lunge+peck, A71 compressed; A74/A75 contexts) |
| charge | 10/5/2 | ≥ 900 ms | **picked** for the far bite (A74 embestida); `charge.json` v1 for the horn move |
| guard | 1/14/2 | n/a (defence) | v1 |
| spit | 6/1/4 | ≥ 500 ms | **picked** (A69 all four; A74/A75 contexts) |
| tail_strike | 3/2/4 | ≥ 200 ms | v1 (plant only; the pivot v2 needs the stepper) |
| dodge | 1/3/2 | n/a | v1 (the hop v2 needs the stepper) |
| claw_swipe | 3/1/3 | ≥ 200 ms | **none** |
| peck | 3/3/3 (face-off 6) | ≥ 500 ms (face-off) | **picked** (A65 galloping strike, A64 chain) |
| pounce | 8/4/4 (walk 6, gallop and far 3; face-off far 6) | ≥ 700 ms standing; ≥ 200 ms from the gallop | **picked** (A67 cat pounce; A74/A75 contexts) |
| quill_volley | 6/1/5 | ≥ 500 ms | **none** |
| roar | 6/1/6 | ≥ 500 ms | **picked** (A68 rear-up; A74 contexts) |
| stomp | 7/1/6 | ≥ 600 ms | **none** |
| curl_up | 1/14/2 | n/a | **none** |
| spine_volley | 5/1/3 | ≥ 400 ms | **none** |
| flame | 6/6/5 | ≥ 500 ms | v1 (`flame.json`: 6 tracks, the head and throat only) plus the flame cone |

**claw swipe**
- **Today:** none. The `windup` crouch plays, then nothing.
- **Missing:** the whole action, with 4 body forms.
- **Phases:**
  - W (3 ticks): the striking limb cocks back and up; the weight shifts onto the other side; the head turns away from the swing;
  - A (1 tick): a sideways rake across the facing cone (C arc 1.4 rad); contact at `a:0`;
  - R (3 ticks): follow-through past the midline, then the limb returns to its planted point.
- **Reference:** the cat paw swat and the bear forelimb swipe [src: felid forelimb strike]; the mantis or crab claw sweep for pincers [src].
- **Needs → fallback**, by the part that grants it [code stage_parts.c:62]:
  - `arm_grasper` → an arm rake (arm channels, §4.2);
  - `excavadora` (digging claws on the front feet) → a foreleg swat (stepper `gesture`, §4.1). The leg leaves its stance point and returns exactly to it;
  - `pinzas` → a pincer snap with a head sweep;
  - `mandible_shear` → a scissor bite with a head sweep;
  - legless with claws → a head and body sweep.
- **Granted by:** `arm_grasper`, `excavadora`, `pinzas`, `mandible_shear`.

**stomp**
- **Today:** none.
- **Missing:** the whole action and a ground ring effect.
- **Phases:**
  - W (7 ticks): front rises, one or two front legs lift high (0.15-0.3 h [S]), weight back;
  - A (1 tick): the slam, contact on the hit tick with dust ring radius 2.5 m (= the C reach), camera shake by size;
  - R (6 ticks): the body settles and the leg returns to its stance point.
- **Reference:**
  - the elephant foot stamp, and its mock charge before it [src];
  - the secretary bird's kick-stomp: contact about 15 ms (Portugal et al. 2016, Current Biology) [src];
  - for bipeds, the cassowary kick [src].
- **Needs:** legs (stepper `stomp`).
- **Fallback:**
  - biped → a single-leg stomp;
  - multi → the front pair;
  - legless → a body slam (rear the front third up and drop it).
- **Granted by:** `pezuna`, `foot_hoof`.

**quill volley**
- **Today:** none, and no quill projectile effect.
- **Missing:** the action, plus quill projectiles in a fan of 5-9 [S].
- **Phases:**
  - W (6 ticks): the body turns side- or rear-on to the target; the quills raise and **quiver** (a 12 Hz tremor of the `display` channel [S]); a rattle;
  - A (1 tick): a shudder that launches the fan from the quill sockets;
  - R (5 ticks): the quills lie flat, the body turns back.
- **Reference:**
  - the crested porcupine: quill raise, rattle, then a backward lunge [src];
  - real quills are not thrown, so the launch is the A91 stretch;
  - tarantulas flick urticating hairs off with the hind legs (Cooke et al. 1972) [src, recall, verify].
- **Needs:** a socket at the quills (§4.3). **Fallback:** no part, no move (C gate).
- **Granted by:** `pua`, `aguijon` [code stage_parts.c:65].

**spine volley** (Espinodo, signature, calcium cost 20)
- **Today:** none.
- **Missing:** the action; the spines leave **empty sockets** for its cooldown (the counter "empty sockets" in combat-roles §4).
- **Phases:**
  - W (5 ticks): **shimmer**: a rippling wave along the back spines, back to front, and the back arches;
  - A (1 tick): a whip of the spine, launching 2 spines (`max_targets` 2);
  - R (3 ticks): settle; the sockets show empty.
- **Reference:** the "porcupine fish" spine erection [src]; for the arching body, the hedgehog defensive arch [src].
- **Needs:** a back socket line. **Fallback:** a carnivore mouth with no spines (C allows it, `mouth==2` [code stage_parts.c:184]) → spit the spines from the mouth, with the spit look.
- **Granted by:** `espinas_dorsales`.

**curl-up** (rock armour; guard for every hit except the charge)
- **Today:** none.
- **Missing:** the action and its fallbacks.
- **Phases:**
  - W (1 tick): a snap down;
  - A (14 ticks): a ball or a crouch with the plates up; legs tucked; a 6 Hz tremor;
  - R (2 ticks): unroll.
- **Reference:** the pangolin, the three-banded armadillo and the pill bug roll [src].
- **Needs:** a flexible spine. **Fallback:** a rigid body or a big quadruped → a turtle crouch (legs fold, head pulled in).
- **Granted by:** rock armour (G68).

**charge** (horn move)
- **Today:** v1 (head down, the shoulder variant).
- **Missing:**
  - the **paw** in the wind-up (stepper `paw`: one foreleg scrapes the ground twice);
  - a pick between head-low and shoulder-first.
- **Phases:** W 10 (lower the head 0-0.25, paw 0.25-0.85, coil 0.85-1) · A 5 (dash, toss on HIT) · R 2 (skid). As in PLAN-actions §2.1.
- **Reference:** the bull's paw and charge; bighorn sheep clashes [src].
- **Needs:** horns. **Fallback:** shoulder-first.
- **Granted by:** horn parts (`cuerno`, `asta`, `horn_crown`).

**tail strike**
- **Today:** v1, plant only.
- **Missing:** the v2 hind-swing pivot (stepper `pivot`), so the tail really crosses the front cone. A pick between a whip and a club swing.
- **Phases:** W 3 (yaw away, load the tail) · A 2 (swing; the tip cracks late with `lag` 0.7) · R 4.
- **Reference:** a monitor lizard's tail whip [src]; ankylosaur tail club mechanics (Arbour 2009, PLoS ONE) [src]; A94 kept the tail club.
- **Needs:** a tail. **Fallback:** legless → U-curl; no tail → a rump swing.
- **Granted by:** tail parts (`tail_spike`, `maza`).

**guard** and **dodge**
- **Today:** v1.
- **Missing:** `brace` (guard: stance 15 % wider) and `hop` (dodge: all feet leave the ground). Both come from the stepper; no pick round, just a check on the 5 bodies.

**flame**
- **Today:** v1 (head and throat; the cone).
- **Missing:**
  - the throat **glow** tell (an emissive sac that ramps over W);
  - a recoil brace;
  - a pick between a short burst and a sweep.
- **Phases:** W 6 (inhale, glow ramps) · A 6 (the cone held, the head sweeps ±0.15 rad [S]) · R 5 (smoke from the mouth).
- **Reference:** the bombardier beetle's pulsed spray (Arndt et al. 2015, Science: about 500 pulses per second) [src]; A94 kept the flamethrower.
- **Needs:** a throat socket. **Fallback:** none (C gate).
- **Granted by:** `fire_gland`.

**bite, pounce, roar, spit, peck** (picked)
- **Today:** picked and ported.
- **Missing:** only the **5-body check** (§3.4) and per-body fixes. No new round.

### 2.3 Planned attacks (31): each lands with its C brief
None of these has an animation in Godot. Their phases follow the tell in combat-roles §4. The **lab** column says where 4 takes already exist, so the round is a pick, not a build.

| Attack (brief) | Lab takes | Phases: W tell → A → R | Reference [src] | Needs → fallback | Granted by | Effects |
|---|---|---|---|---|---|---|
| **flamethrower** (CR-5) | `oil_flame.js` ×4; A94 kept | glow and an oil drip at the lips → a long jet, the head sweeps → smoke, a lick | fulmar oil (A89), bombardier beetle | throat socket → none | fire + oil gland (A90) | lit jet, heat haze, drips that burn |
| **oil vomit** (CR-5) | `oil_vomit.js` ×4 | gag heave: the belly pumps 2-3 times → an arc from the mouth → wipe | fulmar chicks' projectile oil (Warham 1977) | belly socket → the mouth | stomach oil gland | amber arc, oily sheen, puddle decal |
| **acid spray** (CR-4) | none (a stand-in in spit) | tail or abdomen raised, aimed → a fine mist from the rear → lower | vinegaroon acetic spray, aimed by raising the abdomen (Eisner et al. 1961) | tail socket → the mouth | Vinagrón's acid gland | mist cone, etched steam on the target |
| **hot chemical jet** (CR-5) | `signature` boiling spray (A94 kept) | brace against the recoil → a pulsed jet → steam | bombardier beetle (Arndt 2015) | abdomen socket → the mouth | Tizón gland | pulsed spray, steam |
| **frost breath** (CR-5) | `ice_breath.js` ×4 looks | cold mist leaks from the mouth → a cone held, the target frosts over → exhale | stretch (A199); ice-nucleation proteins | throat socket → none | cryo gland (legendary) | mist cone, frost creep, ice block |
| **ice spike** (CR-5) | `ice_spike.js` ×4 | crystal grows in the mouth or from the ground → launch → recoil | stretch (A85) | mouth → ground spike | cryo gland | icicle, shards, frost decal |
| **sling throw** (CR-3) | `lab/artillery` | scoop (1.2 s) → braced wind-up, arms back (0.8 s) → release → follow-through, flank open | chimp overarm throws; Egyptian vulture stone throwing (van Lawick-Goodall 1966, Nature) | arms (§4.2) → a head toss (vulture) | sling arm | stone, landing shadow for lobs, dust |
| **rock drop** (CR-5) | none | a shove at the ledge → the rock falls → step back | (environment) | head or forelegs | anyone on a ledge | dust trickle (the tell), falling rock |
| **spine ammo throw** (CR-3) | none | pluck a spine with the mouth → wind-up → throw | stretch | mouth → none | porcupine spines | spine projectile |
| **bio bomb** (after CR-5) | none | a lit load in the hand or mouth → throw | stretch (A104) | arms → mouth | oil + fire load | burning arc |
| **web shot** (CR-5) | none | abdomen lifts 0.6 s, silk glints → a zigzag glue jet → reel | spitting spider *Scytodes* zigzags its glue (Suter and Stratton 2009) | abdomen socket → the mouth | silk gland, Tejedora | silk strand, pinned wrap |
| **web trap / strand** (CR-5) | none | walks a line, the abdomen touches anchors → strand laid | orb-weaver anchor lines [src] | abdomen → the mouth | silk gland | low-contrast strand, glint |
| **sticky lash** (CR-5) | none (stand-in: tail strike) | arm cocks → slime whip → retract | velvet worm slime jets (Concha et al. 2015, Nat. Commun.) | arms → the tail | Corona | slime line |
| **silk bind, swarm** (pack-roles-4) | none | cloud gathers → surrounds → wraps | social spiders [src] | a swarm (many small bodies) | Alfombrilla | silk cloud |
| **venom sting** (CR-4) | none | litter twitch, tail tip flash → arched strike → withdraw | scorpion tail strike (van der Meijden and Kleinteich 2017, J. Anat., recall, verify) | tail with `aguijon` → a bite with green drip | venom sting | the gland's colour, green veins |
| **venom harpoon** (CR-6) | none | neck cocks back → harpoon fires on a tether → reel in | cone snail radular harpoon (Schulz et al. 2004, Biol. Bull.) | proboscis → the mouth | Arponera | tether line, a ring in the murk |
| **drop and tuck** (CR-6) | Ojal concept demo | creak, leaf shower, a growing shadow (0.5-0.8 s) → fall with arms tucked → land and pin | gibbon brachiation (A176) | Ojal rig (pores and arms) | Ojal | leaves, shadow decal |
| **tripod hold + slurp** (CR-6) | Ojal demo | arms lock on → pump-slurp loop → let go | octopus wrap; external digestion in spiders (A176) | arms in pores → none | Ojal | acid drip, a pulsing mouth |
| **swarm pin** (CR-6) | none | the first drop → others drop in turn | Ojal swarm (A183) | as drop and tuck | Ojal swarm | as above |
| **lee pounce** (CR-6) | stand-in: pounce | grass parts → pounce from cover | felid ambush [src] | as pounce | Merodeador | parting grass |
| **stoop / dive** (CR-7) | `flight.html` dive row (no pick) | mark cry, ring tightens → wings fold, a committed line → strike → pull-out flare, laboured climb | peregrine stoop and pull-out (Tucker 1998, J. Exp. Biol.) | wings → a glide membrane | Cegacima, Aceitera | converging shadow, air streaks |
| **talon grab and lift** (CR-8) | none | low pass → grab → carry (the prey dangles) → drop | osprey and eagle grabs [src] | legs with talons → the mouth | Cegacima | dust at the grab |
| **tentacle lift** (CR-8) | none | tentacle shadow sweeps → tentacles coil → slow lift (2 s) → release on a jerk | Portuguese man o' war tentacles contract to lift prey [src] | Globo rig | Globo | tentacle shadow, dangling prey |
| **swallow** (giants) | `engulf.html` ×4 (A84) | ground ripples converge → the jaws rise from the sand → swallow → sink | sandfish sand-swimming (Maladen et al. 2009, Science); the snake jaw-walk | fauces → none | Tragarenas; fauces (player) | sand plume, ripples, belly bulge |
| **breach** (giants) | none | ripples converge → bursts out → crashes down | white shark breach (Martin et al. 2005) | big body | Tragarenas | sand burst, shock ring |
| **tremor drum** (CR-3) | none | settle → foot drumming in rhythm → stop | kangaroo rat foot drumming (Randall 2001, Am. Zool.) | a hind foot (stepper) → a tail thump | Zanco | dust rings on the beat |
| **stomp-dance** (giants) | none | rhythmic stamps → the ledge drops rocks | elephant stamp [src] | legs (stepper) | Atalaya | dust, falling rocks |
| **hum** (CR-3) | none | the throat vibrates (a 9 Hz tremor of `sacs`) | frog vocal sac [src] | sacs → inflate | Rondo | faint ripples, low notes |
| **display / taunt** (CR-2) | `display.json` v1 (the intimidate verb, A68 low bellow) | rise and spread → bellow or shell rattle → fold | frill-neck lizard (Shine 1990); porcupine rattle | display part → a bellow | crest, shell | dust puff, a sound ring |
| **mucus coat, autotomy** (CR-4) | none | a shudder → a slime sheen spreads, or the tail drops and wriggles | slug mucus; lizard tail autotomy [src] | skin → none | Babosa, Brujula | wet sheen, a dropped tail |
| **rolling ram** (after CR-5) | none | curl → roll in a line → uncurl | wheel spider *Carparachne* (A90) | flexible spine | segmented armour | dust trail |

Deferred: siphon jet (movement, water work); the legendary signatures (lasing beam, storm shock, rocket hop, hypnotic display). Each gets a round with its legendary brief. A94's three redos also wait for their briefs: smash punch (Patek et al. 2004, Nature), death roll (Fish et al. 2007, J. Exp. Biol.) and tongue snatch (de Groot and van Leeuwen 2004, Proc. R. Soc. B).

### 2.4 Statuses (13 from combat-roles §3.1)
A status is a **looping overlay** (a low-priority action plus a body shader parameter) driven by the C status timer. It never blocks a C move: a stunned creature's pose yields when C lets it act. **The C feed has to carry the timers** (CR-4 adds `st_t[]`). Until then only fear, stun and burn can be shown [code].

| Status | Today | Missing | Animation (loop) | Body and effects | Reference [src] |
|---|---|---|---|---|---|
| **pinned** | none | all | struggle: 3 jerks per second against the binding, the head thrashes; on a struggle press (3 dodges in 1.5 s) a bigger jerk | silk wrap, arms or tentacles drawn round the body | an insect in a web |
| **burning** | burn on the body (flame_fx, first-quest) | a body reaction | flinch-shake at 2-3 Hz, the head away from the flames; ends on wet with a steam hiss | flames, char tint | (stretch) |
| **chilled → frozen** | none | all | chilled: slowed loco, shivers (8 Hz, small); frozen: **pose freeze** (the layer holds its last frame), no idle | frost creep, then an ice block shader; shatter shards | ice lab A85 |
| **stunned** | `stun.json` v1 (limp head, sway) | stars or a dizzy ring; legs splay a little | a limp head, a figure-eight sway | small orbiting sparks (not cartoon stars) [S, owner Q5] | concussion stagger |
| **frightened** | `fear_cower.json` v1 (flinch) | a flee posture | ears and crest flat, the tail tucked, a glance back while fleeing | none | prey flight posture |
| bleed | none | all | none (the body is fine) | drips from the wound side every 0.6 s; never blood pools (A71 keeps sparks, not blood) | n/a |
| slow | none | all | heavy steps: loco cadence ×0.8 and a lower head [S] | a sticky residue on the feet | n/a |
| knockdown | none (stagger plays) | all | onto its side (or its belly if legless), legs paddle, scramble up at the end; 6 ticks | dust | a fallen ungulate getting up |
| oiled | none | all | none | an amber oily sheen; drips | fulmar oil |
| poisoned I-III | none | all | wobble: amplitude ×1, ×2, ×3 by level | 1-3 pulses of green veins | snakebite symptoms |
| corroded | none | all | none | etched shell, steam puffs | acid on shell |
| calmed | none | all | the **calm** response (§2.1), held | a slow blink | cat slow-blink |
| wet | none | all | one shake-off when it ends (`fidget_shake` exists) | dripping, darker skin | a dog shaking off water |

Fliers add **lifted** (dangling: the legs hang, slow struggle) and **grounded** (a flier on the ground for 2 s: wings half open, stumbling) with CR-7 and CR-8.

### 2.5 Role moves (12; with CR-2..7)
None is built. Each is a small round (2-3 variants) inside its CR brief:
- **flank circle-step** (melee): faceoff-4 legs exist; the look only;
- **turn-and-bolt** and **winded pant** (spitter-kiter, A165);
- **braced shuffle** and **shell lift** (defender);
- **scoop a stone** (thrower);
- **clean / groom** (support, 2 s channel with a glow on the patient; A124 medic);
- **laying strands** (trapper);
- **brachiation** (Ojal; the concept demo exists);
- **circle glide**, **mark cry**, **laboured climb**, **carry pose** (flier, A56/A57 flight look).

## 3. Pipeline: one action at a time, 4 versions, the owner picks
### 3.1 Why an in-Godot lab, with a browser page for picking
The browser pickers worked well for taste (A56-A94), but the picks were on hand-built JS rigs of starter B. Each port then lost something (A71 squeezed the 0.76 s lab bite into 0.3 s), and none of it showed how the move looks on a hexapod. The action layer is now data-driven and runs on any creator body. So:
- **Variants are action JSON files** (`godot/actions/data/variants/<action>/a.json` … `d.json`). An agent writes 4 files, with no code per variant. What the owner picks is exactly what ships, on the real rigs and at C timing.
- **The action lab** (`godot/devtools/actionlab/`, launched with `-- --arena=actionlab:<action>`):
  - Layout: a 2×2 grid of the 4 variants on one body. **Tab** cycles the body (§3.4); **1-4** enlarges a variant.
  - Each cell runs the same scripted C feed (`godot/actions/test/scripted_feed.gd`) with the real move timings, a dummy target and its reaction.
  - A bar under each cell shows W/A/R with a marker on the C hit tick. Live meters: telegraph lead, foot slip, hit sync, silhouette change at 30 m (§6).
  - Shared lab keys: **T** slow motion 0.25/0.5/1, **P** pause, **.** frame step, **D** the 30 m camera, **L** labels, **N** note.
  - **S** stars a cell. **C** copies the choices to the clipboard and writes `user://actionlab_picks.json`.
- **The clip page** (`make action-clips ACTION=<id>`):
  - It runs the lab under xvfb with software GL (AGENTS machine rules: `--audio-driver Dummy`, `nice`, `timeout`).
  - It writes JPG frame sheets for each variant × body × camera (close, 30 m) to `docs/evidence/action-anims/<id>/`.
  - `web/gaitlab/actions.html?a=<id>` loops them, with the same star and "Copy choices" flow as `styles4.html`. The owner can pick on the phone (as A94 was) or in the Godot lab on the RTX. Colour is judged on the RTX only (STATUS gotcha).
- **Browser JS first only for new rigs** the action layer cannot express yet: the Ojal pores and arms, Globo's tentacles, the wing fold of a stoop. The JS prototype (as `engulf.html`) is picked first, then ported to channels plus a rig adapter.

### 3.2 One round
1. **Brief:** the action, its tracker test, the pillar, the C timing, 2-3 public reference clips for the owner to approve (A60), and the 4 variant ideas. Variant A is the current file (or `game/song-world`'s for sing, dance and pose); B-D are new.
2. **Build** (Sonnet 5.5 or Codex in a worktree): the 4 JSON files, any new effect, and lab metrics that pass the hard gates (§6) on starter B. A variant failing a gate shows red in the picker.
3. **Owner picks** one, or "none, try again", in the lab or on the clip page.
4. **Finalize:**
   - The pick becomes `data/<id>.json`. A runner-up the owner also likes becomes set B (as A75).
   - Body variants (`has`/`lacks`) are tuned until the pick passes the gates on all 5 bodies.
   - Context variants (`_walk`, `_gallop`) are generated by the A74 recipe: the standing action at 0.3-0.5 of the root lunge, with the legs keeping the gait. Head, neck and throat moves do this (A72 (1)).
5. **Record:** the pick goes into DESIGN with its date and the tracker id; the tracker test is marked.

### 3.3 Cost
A round with no new rig or effect takes about 1 agent-day of building plus 0.5 to finalize [S, from the A63-A75 rounds]. A new effect adds 0.5-1. A new rig (Ojal, Globo, wings) adds 1.5-2 for the JS prototype.

### 3.4 The 5 check bodies
| Body | Source | What it catches |
|---|---|---|
| **starter B** | zoo `startB` (no arms, beak `pico`, crest) | the default; every round is picked on it |
| **biped** | zoo `mite`, or Garfio for a big biped | balance on 2 legs; `upright` variants |
| **hexapod** | zoo `hexapod` | leg gestures with 6 legs; `multi` variants |
| **legless** | Babosa (in `run_tests.gd` BODIES) | every `legless` fallback |
| **big quadruped** | zoo `giant` | size and timing (A60: big = slow wind-up), `graviportal` |
| armed (when the action uses arms) | starter B + `arm_grasper` (A60 test body) | arm channels |
| winged (when it uses wings) | starter B + wings | `display` on wings |

The lab's "all bodies" view (**B**) shows the picked variant on all 5 side by side: this is the sheet the owner sees at finalize.

## 4. Engine work the rounds need (Sonnet 5.5 or Codex)
### 4.1 Legs stepper (PLAN-actions step 13), 3 days
`actions/action_legs.gd` plus `loco_controller.adopt_feet()`, as specified in PLAN-actions step 13:
- `gesture`: paw, stomp, hold_up, limp;
- `hop`;
- `pivot`;
- `brace`.

**Acceptance (as written there):** a foot in contact moves < 2 mm; a lifted foot returns within 2 mm; the centre of mass stays inside the support polygon through a gesture; `godot-loco-test` stays at 192.

**Unblocks:** dance steps, bond hop, the stomp, the claw swipe for bodies without arms, the charge paw, the tail pivot, dodge hop, guard brace, tremor drum, stomp-dance, knockdown.

### 4.2 Arm channels, 1.5 days
Replace the single `arms` scalar with `arm.l.*` and `arm.r.*`:
- `reach` with a goal (target surface, item, mouth);
- `raise`;
- `swing`.

A two-bone IK per arm, on the `arm_grasper` and `arm_smasher` hooks. It follows the arms rule of the motion skill: an arm that walks is taken from the gait only while the action holds it. The old `arms` channel maps to both arms, so no existing file breaks.

**Unblocks:** claw swipe (armed), charm and gift offers, dance claps, sling throw, sticky lash.

### 4.3 Emitter sockets, 1.5 days
Add `emit` events with a `socket`:
- `mouth`, `throat`;
- `tail_tip`, `abdomen`;
- `back_line` (spines);
- `quills`;
- `belly`;
- `part:<type>`.

Each resolves from the body map to the bone of that part. Projectiles and cones in `action_fx.gd` take a socket in place of the mouth. This is the A124 rule: "the coating comes out wherever the gland is". A missing socket falls back to the mouth.

**Unblocks:** the volleys, acid spray, web, venom, flame glow.

### 4.4 Status layer, 1.5 days (after CR-4 has the timers in the feed)
`status_layer.gd`: one loop action and one shader parameter per status, by priority. At most 2 visible at once: the newest and the strongest [S]. Fear, stun and burn move onto it now; the rest come with CR-4.

### 4.5 Effects library, added per round
- **notes:** A80 glyphs, an atlas baked in code, pooled `Sprite3D`; befriend-port S8;
- **quills and spines:** instanced meshes on a ballistic path;
- **cone:** flame, frost, mist, with one shader and three palettes;
- **strand:** web, tether, slime, as a ribbon mesh;
- **ground ring:** stomp, drum, roar exists;
- **glow:** an emissive ramp on a part, for the tell;
- **sheen and decal:** oil, acid, wet, frost.

Budget: ≤ 0.3 ms per frame for every effect with 8 fighters on screen [S, AN-P].

## 5. Order and rough agent-days
Agent-days are for a Sonnet 5.5 or Codex builder, from the §3.3 costs. "Owner" marks a pick round; the owner's pace (about one pick per session) is the real limit, not the build.

| # | Step | Days | Owner | Needs |
|---|---|---|---|---|
| **AN-0** | Action lab, clip page, meters (§3.1, §6) | 2.5 | tries the lab once | none |
| AN-L | Legs stepper (§4.1), **in parallel with the social rounds** | 3 | none | none |
| AN-A | Arm channels (§4.2) | 1.5 | none | none |
| **Social (owner: social first)** | | | | |
| 1 | **sing** + song-mode stance and pulse + **sing notes** (S7 and S8 of befriend-port) | 2.5 | pick | AN-0; `game/song-world` merged (its version is variant A) |
| 2 | **listen + mirror** | 1 | pick | AN-0 |
| 3 | **dance** (pick + the 4 LL-4 steps) | 2 | pick | AN-L |
| 4 | **pose / show-off** (7 part forms) | 2.5 | pick | AN-0 |
| 5 | **charm + gift** | 1.5 | pick | AN-A |
| 6 | **bond hop, recruit trot, send home** | 1.5 | pick | AN-L |
| 7 | **calm, lure, rally** responses | 1.5 | pick | LL-5 motifs in C (their look can be picked earlier on the scripted feed) |
| **C attacks with no animation** | | | | |
| 8 | **claw swipe** (4 body forms) | 2 | pick | AN-L, AN-A |
| 9 | **stomp** + ground ring | 1.5 | pick | AN-L |
| 10 | **quill volley** + quills + sockets (§4.3) | 2.5 | pick | none |
| 11 | **spine volley** + empty sockets | 1.5 | pick | 10 |
| 12 | **curl-up** | 1 | pick | none |
| **Polish of the other C attacks** | | | | |
| 13 | charge paw, tail pivot, guard brace, dodge hop | 2 | pick tail only | AN-L |
| 14 | flame glow and brace | 1 | pick | §4.3 |
| 15 | 5-body pass on bite, pounce, roar, spit, peck | 1 | sheet only | AN-0 |
| **Statuses** | | | | |
| 16 | status layer + stun, fear, burn, knockdown | 2.5 | pick knockdown | AN-L |
| 17 | the 9 new statuses | 2.5 | one sheet | CR-4 |
| **Planned attacks, as the creatures arrive** | | | | |
| 18 | CR-2: display/taunt, turn-and-bolt, pant, shuffle, shell lift | 2.5 | pick display | CR-2 |
| 19 | CR-3: sling throw + scoop, tremor drum, hum, clean, Harmony pose | 4 | pick sling, drum | CR-3, AN-A |
| 20 | CR-4: acid spray, venom sting, mucus/autotomy | 3 | pick | CR-4 |
| 21 | CR-5: oil vomit, flamethrower, web shot, strand, frost breath, ice spike, rock drop (picks from the existing labs) | 6 | pick ×6 | CR-5 |
| 22 | CR-6: Ojal rig, drop and tuck, tripod hold, slurp, swarm, harpoon, lee pounce | 5 | pick | CR-6 |
| 23 | CR-7: stoop, circle, mark cry, pull-out, climb | 3 | pick | CR-7 |
| 24 | CR-8: talon grab, Globo rig, tentacle lift, carry, drop | 3.5 | pick | CR-8 |
| 25 | giants: swallow (engulf picks), breach, stomp-dance | 3 | pick | the giant briefs |
| later | rolling ram, bio bomb, spine ammo, silk bind, legendaries, A94 redos | about 6 | | their briefs |

**Totals [C]:**
- infrastructure: 7 days;
- social: 12.5;
- C attacks: 8.5;
- polish: 4;
- statuses: 5;
- planned: 30, plus about 6 later.

**About 67 agent-days, plus 6 later.**
- **Before the first planned attack** (AN-0 to step 15): about 32 days.
- **The social block alone** (AN-0, the stepper, the arms, steps 1-7): about 19.5 days, about 9 owner picks.

Two rounds can run at once (one building while the owner picks the other). This is under the 3-agent cap. The rounds also follow the WIP rule: a round whose pick has not been made does not count as a finished branch waiting to merge.

## 6. Tracker tests (ids AN-*, free as of this plan)
Every round's test (AN-1 … AN-25, one per row of §5) passes when **the owner marks the pick and the pick passes the hard gates below on the 5 bodies**. The gates are measured by the lab (AN-0) and written to `docs/evidence/action-anims/<id>/metrics.json`.

| Id | Gate | Number | Why |
|---|---|---|---|
| **AN-T1** | wind-up starts with C | the first visible change ≤ 1 render frame after C's first wind-up tick (plus alpha) | the body is the tell (combat-roles §1.5) |
| **AN-T2** | readable pose early | the readable pose (AN-R1) is reached within **min(100 ms, 0.4 W)** of the wind-up start, so it shows for **≥ W − 100 ms** before the hit: bite and claw ≥ 200 ms, spit ≥ 500 ms, charge ≥ 900 ms [C from combat.c] | the whole C wind-up tau is a readable tell |
| **AN-T3** | dodge-on-tell moves | for any move with W ≥ 6 ticks (charge, spit, pounce standing, roar, stomp, quill volley, flame, sling, web shot): the lead is ≥ **400 ms** | choice reaction 0.35-0.5 s [src: Hick-Hyman, as combat-roles §1.5] |
| **AN-H1** | hit sync | the visual contact (mouth, claw, tail tip, foot, or projectile arrival) lands within **±33 ms** of the C hit tick | the hit you see is the hit C counts |
| **AN-S1** | no foot slide, standing | the p95 slip of planted soles is **< 1 cm** for `plant` actions | the canon target is 3 cm (MOTION §5); an action on a planted body must do better |
| **AN-S2** | no foot slide, moving | p95 **< 3 cm** for `free` actions (canon) | MOTION §5 |
| **AN-S3** | stepper legs | a gestured foot returns within **2 mm** of its stance point | PLAN-actions step 13 |
| **AN-R1** | readable at 30 m | at the default camera (fov 48°, 1080p: about 40 px per metre at 30 m [C]): **silhouette pixels changed between rest and peak wind-up ≥ 15 % of the rest silhouette** [S], or a tell effect ≥ 6 px with ≥ 3:1 luminance contrast | a 1 m creature is about 40 px tall at 30 m [C], so a small head dip is invisible |
| **AN-R2** | named at 30 m | from 30 m clips, the owner (pre-checked by a vision-model audit) names the action out of 4 choices in **≥ 80 %** of cases, once per block of rounds | readability is a human judgement |
| **AN-B1** | 5 bodies | zero canon §5 failures (knee flip 0, ground penetration < 1 cm, head pitch within limits) on all 5 bodies | pillar 6 |
| **AN-P** | cost | action layer ≤ **0.05 ms** mean per creature; effects ≤ **0.3 ms** per frame at 8 fighters [S] | 30 creatures at 30 fps (L6) |
| **AN-S** | song sync | throat pulse and note glyph within **±1 frame** of each C note event; the glyph count equals the note count; every glyph is gone by 1.2 s | A80; befriend-port S8 |

Rows to add to the tracker: AN-0 (the lab works: 4 cells × 5 bodies render, Copy choices round-trips, meters match a hand measure within 10 %), AN-1 sing, AN-2 listen and mirror, AN-3 dance, AN-4 show-off, AN-5 charm, AN-6 bond trio, AN-8 claw swipe, AN-9 stomp, AN-10 quill volley. The rest are added when their round starts.

## 7. Risks
1. **Variant fatigue.** 4 versions of every one of 73 actions is too many owner sessions. Mitigations:
   - the 10 planned attacks with existing lab takes or demos are picks, not builds;
   - polish rows (13, 15) are sheets, not rounds;
   - statuses are one sheet per block.
2. **Generic data cannot express a body-specific move.** Claw swipe has 4 forms; the lab shows all 4 with body tabs, and the pick is per form when they differ (owner question 4).
3. **The stepper is the critical path** for dance, stomp and claw. It runs in parallel from day 1, and sing, listen, show-off and charm do not need it.
4. **Collision with `game/song-world`.** This plan does not touch its files until it merges. Its sing, dance and pose become variant A.
5. **Readability versus realism.** A real tell is often tiny. AN-R1 forces the A34 "slightly exaggerated" level, and a glow or effect tell is allowed where the body cannot show it.
6. **Statuses are blocked on CR-4.** Only stun, fear, burn and knockdown can be shown before it.

## 8. Owner questions (recommended default in bold)
1. **Picker:** **the in-Godot action lab on the real bodies, plus an exported clip page with the same star and "Copy choices" flow**? The alternative is more browser JS rigs, faster to iterate but ported afterwards.
2. **Variants per round:** **4 variants on starter B; the pick is then shown on all 5 bodies as one sheet, and you flag only a body that looks wrong**? The alternative is 4 variants × 5 bodies, 20 cells per round.
3. **Existing labs:** for oil vomit, flamethrower, frost breath, ice spike, swallow and boiling spray, **pick from the takes already in `oil.html`, `ice.html`, `engulf.html` and `signature.html` when their brief arrives**, with no new round?
4. **Claw swipe without arms** (digging claws, pincers, mandibles): **each part gets its own form (foreleg swat, pincer snap, scissor bite), picked once in the same round**?
5. **Status look:** **on the body only (silk, frost, sheen, veins, small orbiting sparks for stun); no icons over the head**? The exception is one small icon for poison level II-III.
6. **Social order:** **sing, listen and mirror, dance, show-off, charm and gift, the bond trio, then calm, lure and rally**; the sing round starts as soon as `game/song-world` merges?
7. **After the social block:** **the 5 C attacks with no animation (claw, stomp, quill, spine, curl-up) before any polish or statuses**?
8. **Context variants for new attacks** (walking, galloping): **generated by the A74 recipe and checked on a sheet, not picked**?
9. **Pack variety** (A124 "behave as individuals"): **each creature gets a seeded ±8 % amplitude and ±1 frame offset on keys C does not lock (never on the hit frame)**?
10. **Show-off without a display part:** **greyed out (A77 rule)**, or a weak generic rear-up?
