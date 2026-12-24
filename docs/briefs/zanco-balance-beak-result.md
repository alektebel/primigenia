# SP-1b result: Zanco balance, head proposals, part symmetry (branch art/zanco-balance)

## Balance (A254.3)
- Rule `balance` (`tools/eval/eval_balance.py`, probe `godot/devtools/collide/balance_probe.gd`): centre of mass = volume integral of the posed skin meshes at
  uniform density; support = ground contact of the planted feet. Rest margin >= 0.05 leg lengths; mean fore-aft offset in walk and run within 0.20.
  All three limits are **starting values**. Source for "mass over the foot": Allen et al. 2013, Nature 497:104 (doi:10.1038/nature12059), and the grey heron
  scan below, whose centre of mass sits over the middle of its foot.
- The brief said Zanco's mass was ahead of the feet. Measured, it was **behind**: the legs hung from the base of the neck and the whole body sat behind them.
- Zanco: rest margin -0.08 -> +0.08; walk mean -0.10 -> +0.01; run mean -0.10 -> -0.11.
- Body change (`zanco.json`): longer, more level trunk with volume behind the hip, gentler neck S, hip `t` .50 -> .37, knee `k` z/y adjusted. Head height unchanged (3.70).
  The sim reads nothing from this file (wild Zanco's profile is the C species table), so no sim number moved.
- Legs: probe only (`probe_legs.gd`) on the final body: foot contact area unchanged, slip ~0. The full `eval_legs.py` rules were not re-run on it.
- Self-collision: `review:zanco` 5 faults, same count as the baseline
  (different pairs: two of them are the shin under the ground in `bite_far`, plus one neck fold each in `bite_gallop` and `eat`); `review:zanco:horse` under its
  baseline of 1146.
- Fixtures: mesh hash `species:zanco` 8904bb4c... -> ff7e07a2...; eye centres moved 32 mm (head moved back), `eye_positions_base.json` re-recorded for zanco only.

## Head proposals (off by default; `godot/creature/beak.gd`, `BeakProposals.form`)
- Zanco: A `garza` (heron proportions: beak 3.75 head radii past the head, base half depth .55; head radius .12 -> .15), B `ancho` (broad cropping bill, .16),
  C `casco` (short hooked with casque, .17).
- Corredor (A254.7): A `lanza`, B `cuna`, C `quilla`; `BeakProposals.ears = "fins"` adds swept-back ears. The options also level the head
  (last two nodes y .88/.98 -> .90/.945, z .44/.58 -> .45/.60) and move the eyes to `t` .9, `ang` 1.05.
- Base rings start inside the head (beaks) or on the head's own last ring (face forms), by construction.

## Part symmetry
- `tools/eval/eval_symmetry.py` (+ `symmetry_probe.gd`): 13 asymmetric parts before, 0 after. Cause: paired parts got identical, unmirrored geometry
  (horn splay, lean and worn edge; quill spiral), and midline quills had unequal side quills, a seeded yaw and odd ring counts at low detail.
  The COLL-1 horn move was applied to both sides (one `ang`, used as +/-).
- Horn pairs take the shape that side -1 had (it splays outward). Copying side +1 instead made `review:garfio` and `a_grazer:horse` collide more.
- Fix in the builders (`creature.gd` `_mirror_x`, `pua.gd`, `exemplars.gd` horn); no creature data changed. No asymmetry looked intended; none declared.

## Self-collision on the creatures this touches
Bodies run: merodeador, espinodo, a_grazer, zanco, zanco:horse (together 3299 faults, baseline 3359, none over its own), garfio and a_grazer:horse.
The last two are over `collide-baseline.json` on main too: garfio 4661 on main, 4601 here (baseline 4068); a_grazer:horse 1534 on main and here (baseline 1465).
So this branch makes no body worse than main; the stale baseline is main's to fix.

## Alpha and later
- In the alpha: balance, symmetry, and the Zanco head once the owner picks one (**recommended: A `garza`**; reads at game distance, proportions measured on a heron).
- Later (after the alpha): Corredor jet head and ears (A254.7, proposals only), Zanco head curl when moving, mouth interior for open beaks.

## Handoff
- Not merged, not pushed. Owner page: `build/parts-review/zanco-equilibrio/index.html` (not committed).
- Open: the owner picks a Zanco head and a Corredor head (then: put the form in the species look / a `pico` field, raise head radius, re-record fixtures;
  fins need an `oreja` style; open beaks have no mouth interior).
- Open: Zanco's head curls nose-down when moving (head tangent -37° idle, -84° run on the old body; -42° / -91° with the new one). Locomotion head
  stabilisation on a long upright neck; separate task.
- Grey heron (Pigcraft, CC BY 4.0): measured only, credit in `tools/ship/CREDITS.txt`; script `build/zb/heron_measure.py`.
