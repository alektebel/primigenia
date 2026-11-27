# Brief painted-6: biome rounds, one biome per round (PW-6.n)

**Tracker:** PW-6.n "Biome look n" (one row per round, plan §8); round 1 also advances AL-4 (the first biome past the pass is in the alpha).
Pillars 5 and 4. Plan: `docs/plans/painted-world.md` §5 (the biome table is the spec of each round), §3.1 (archetypes), §6 (budget).
**Where:** one branch and worktree per round, `look/painted-biome-<name>` under `/home/diego/Desarrollo/cpore-wt/`, from main after painted-4 is merged.
Sonnet 5.5 or Codex (terrain shader = critical code). One round = one launch; do not start round n+1 before round n is merged or closed (48 h rule).
**Pass if (every round):** the owner recognises the biome from 1 km in a 2-second glance on the RTX; its landmarks are half-seen from the approach
(A154); the frame stays inside the valley's budget (plan §6 total, same bench); no new texture set; heights and the sim unchanged.

## Order
1. **The first biome past the pass** (plan Q1; default **desert / badlands with the mesa strata**). Alpha.
2. Then A173's order mapped to A86: jungle / forest → cliffs / coast → mountain range → tundra → Caribbean shallow sea (with the queued underwater work) →
   volcano → swamp → abyssal trench (only after gills, W7).

## Steps of a round (one commit each)
1. **Recipe:** add the biome to `godot/game/data/biome_looks.json`: zone colours, rock ramp, water steps, `paint_sun` / `paint_shadow` / `paint_air` values, the
   accent colour, flower and prop lists, the vegetation set with densities. All from the biome's row in plan §5; every value marked as a starting value.
2. **Archetypes:** the generators the biome needs that do not exist yet (table below), with palettes of plan §3.7, 3 variants, the LOD caps of plan §3.5.
3. **Ground, rock, water specials** of the row (for example mesa strata ramp and sand ripples; snow lip; ice plates; lava crack lines; duckweed).
4. **Look weights and blending:** the biome's look group baked into `look_tex` from `biome_tex` + `veg_tex`; palette blend 60-150 m across the border with
   the painted edge; globals blended by the camera's look weights so light and air change as you walk in.
5. **Landmarks (visual only unless the exploration plan gives them a sim record):** the 1-2 of the row, placed with `plan/explore` rules: in or beside a
   hollow, never on a summit, half hidden from the main approach; listed with positions in the evidence README for the owner to accept or move.
6. **Evidence:** stills at eye 0.8 m, 30 m, 1 km approach, aerial 150 m; a border still (biome edge); counts and the software-GL frame ratio.

| Round | New archetypes | Specials |
|---|---|---|
| Desert / badlands + canyon | D1, D2, S2 (X1 exists) | 5-step strata ramp on the generator's bands, pale cap, talus dabs, sand ripples across the wind, violet `paint_shadow`, teal canyon pools; input shapes from `lab/biome-look-1` |
| Jungle / forest | J1, J2, B2, vines | dark floor, light-shaft ground patches, mist at falls, red accent crowns |
| Cliffs / coast | C1 (if sheltered), wind-leaned B1 | banded cliff with dark base, hard green cap edge, sea swell, two foam lines, spray cards, cliff waterfall ribbon |
| Mountain range | P2, T1 | cut-paper ridge light, scree fans, snow with painted lip and blue shadow, tarns |
| Tundra | T1, tussocks | rust moss patches, lee-side drifts, ice plates |
| Caribbean shallow sea | C1, C2, corals, sea grass, kelp | 3-step turquoise, bright bed cells, reef patches seen from land, underwater `paint_air` by depth |
| Volcano | burnt X1 | emissive crack lines, sulphur rims, plume and its tint on the air, night underglow |
| Swamp | W1 (flared B1 with moss cards), reeds | opaque olive water with duckweed, hummocks, height mist, motes |
| Abyssal trench | glow stalks, fans, tube clusters | no sun: emissive plants as the light, marine snow, vent chimneys |

## Checks (every round)
- **Recognition, measurable part:** from the 1 km approach still, the mean colour of the biome's area differs from each neighbouring biome's by ΔE ≥ 18, and its
  ground vs vegetation value contrast is ≥ 20 %.
- Palette by pixel: six patches (the row's six colours) within ΔE ≤ 8 at midday.
- **Something unseen in view (A154):** at 12 sample points on the approach, at least one landmark is partly occluded (10-70 % of its silhouette visible) and none sits on the local summit.
- Budget: draw calls ≤ 900 high / ≤ 450 light; added VRAM ≤ 2 MB per biome; software-GL frame ratio ≤ 1.10 vs the valley spots; popping dolly < 0.06.
- `vhash` and the C world hash unchanged; `make godot-test` green.

## What the owner checks on the RTX
Walk in from the neighbouring biome (the border), stop at the first sight of each landmark, walk to it; then the bench spot added for the biome.
Verdict in the tracker row PW-6.n: recognisable at a glance (yes / no), landmarks pull (yes / no), anything that clashes with the valley.

## Rules
As painted-1. Swamp and volcano are looks only (A173): no new mechanics. Landmarks that should block or be climbed need a separate critical-C task.
