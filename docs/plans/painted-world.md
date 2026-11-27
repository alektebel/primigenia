# Painted world: one painted style for trees, grass, ground, rock, water, sky and creatures (Fable 5.2, 2026-11-27)

Plan only (A180). Pillar 5 (the world look) and pillar 4 (landmarks that pull). Tracker: **AL-4**, **AL-5**, **WL-T1**, plus the new rows
**PW-1..PW-6** proposed in §8. Supersedes A168 (scanned PBR) for the whole world look; keeps A24 (one style for land and creatures, the
player's colours rule), A28 (one lighting model), A86 (eight biomes), A154 (exploration rules), A172 (Star massif's mesa and ridges),
A173 (tiers, sim heights untouched), A177 (grey box kept). Reference: the painted-world reel (`~/Desarrollo/cpore-refs/videos/painted-world-2026-11-27/`,
never committed). Read with `plan/i1:docs/plans/i1-forward-plus.md` (I1) and `plan/world-look:docs/plans/world-look.md`.
**Every number here is a starting value**, to be confirmed by the check named beside it; nothing was rendered or measured for this plan.
Hex colours are display colours (sRGB); the valley ones were sampled from the reel (median-cut of six frames), the other biomes are designed.

## 0. Summary
- **The look is flat colour, clear shapes, coloured shadows.** No scanned textures anywhere. Each surface has 3 tones: a warm yellow sun
  side, a mid tone, a blue-teal shadow. Shadows change hue, not only brightness. No outlines, no specular (except water glints and wet eyes),
  no full-screen paint filter.
- **One shared light function** (`painted.gdshaderinc`, `paint_light()` inside every world shader's `light()`): the engine gives the sun
  direction and the shadow map, the function turns them into bands and tints. Softness is the only thing that differs per material
  (rock crisp, foliage medium, ground soft, creatures softest).
- **It runs almost the same in both renderers.** It needs no SDFGI, volumetric fog, SSR, decals or texture arrays. So the light
  (Compatibility) tier keeps the same look, and **agents can at last check the look on software GL** (colour against the palette, by pixel).
- **Cheaper than I1's PBR plan:** about **11.0 ms** estimated against I1's 14.5 ms (of 16.6), +6 MB of textures instead of +110 MB VRAM,
  +0 MB repo instead of +38 MB. It does not fix a slow base: I1-1's gate (measure the bare valley first) stays.
- **Trees** are crowns of 4-12 soft clumps with painted leaf cards whose normals come from the clump, on red-brown painted trunks; 14 species
  archetypes cover the island. **Grass** takes the ground's own colour at the root, so blades and ground are one surface; wide blades in
  tufts near the camera, painted ground beyond.
- **Biomes** differ by palette, silhouette and air colour, so each reads from far away in one glance (§5).
- **Creatures** keep their materials and the player's colours (A24); they join through the same light, shadow colour and air, with a toggle
  for the owner to compare (§4.6).
- **I1 changes:** I1-1 continues unchanged. I1-2, I1-3 and I1-4 are replaced by briefs `painted-1..5`; what they keep and drop is in §7.
- **Order for the alpha:** trees → grass → valley ground and rock → water, sky and air → creature join → first biome past the pass (§7).

## 1. What the reference does (read from 18 frames of the reel)
| Element | What makes it work |
|---|---|
| Crowns | 4-12 rounded clumps per tree; scalloped outline; 3 flat tones (light on top-sun side, mid, dark teal below); no visible single leaves except at the outline |
| Pines | straight red-brown trunk, bare for the lower half; flat fans of needles in tiers, drooping at the tips |
| Trunks | 2 tones split vertically (sun side orange-brown, shade side dark red-brown), a few dark strokes; visible big limbs only |
| Bushes | low piles of small round blobs, a bubbly outline, darker than the grass so they stand out |
| Grass | ground and grass are the same green; blades show only within about 25 m and at silhouettes; wide tapered blades in tufts, lighter at the tip; large soft light and dark patches drift across the field |
| Ground | flat colour with soft tonal patches; dirt paths ochre with a soft painted edge; shadows are long, soft-edged and green-teal |
| Rock | pale warm grey, big flat planes, a few grey blotches and cracks; cliffs far away are pale blue-grey with flat shadow shapes |
| Distance | strong blue haze from about 80 m; far forest is small dense trees in the same 3 tones; mountains nearly sky-coloured |
| Sky | flat cyan gradient, no detail competing with the land |

Measured valley palette (reel): sun grass `#A6DE5E`, grass `#73BE62`, shade grass `#427C53`, deep shade `#2D664D`; crown light `#8ABD7D`,
crown mid `#559861`, crown dark `#305948`, crown deepest `#104A49`; trunk `#564D40` / `#463C35` (lit side reads `#A0522D` in close frames);
rock light `#E6DDD1`, rock mid `#BBB5AD`, rock shade `#8F9089`; dirt `#E7CD93`; far forest `#66A387`; far cliffs `#B8C9B3`.
Shadow to sun ratio on grass, per channel, in display space: about (0.46, 0.58, 0.92): the shadow keeps its blue. That ratio is the style.

## 2. The shading model (shared by everything)
File `godot/game/shaders/painted.gdshaderinc` (built in brief painted-1, used by all later briefs).

**In `light()` for the directional light:**
1. `x = mix(dot(N, L), dot(N, L) * 0.5 + 0.5, wrap)`; `x *= smoothstep(0.35, 0.65, ATTENUATION)` (the shadow edge is firmer than the engine's).
2. Bands: `b = 0.55 * smoothstep(t1 - s, t1 + s, x) + 0.45 * smoothstep(t2 - s, t2 + s, x)` with `t1 = 0.42`, `t2 = 0.74`.
3. `DIFFUSE_LIGHT += mix(paint_shadow, paint_sun, b) * LIGHT_COLOR / PI` plus the rim term below. `ambient_light_disabled` stays on every
   world shader (as `world_light.gdshaderinc` does today), so the shadow colour is exactly the one we choose.
4. Rim and translucency (foliage, grass, petals, thin creature parts): `pow(1 - dot(N, V), 4) * max(dot(-L, V), 0) * rim` with colour `#FFD98A`.
5. Other lights (fire, lava, glow organs) add plain Lambert, unbanded.

| Material | wrap | softness `s` | rim | Notes |
|---|---|---|---|---|
| Rock, cliffs | 0.0 | 0.03 | 0 | crisp planes |
| Trunks | 0.2 | 0.04 | 0 | reads as two vertical tones |
| Foliage | 0.5 | 0.05 | 0.25 | normals from the clump (§3.2) |
| Ground | 0.0 | 0.10 | 0 | soft so hills do not show steps |
| Grass | ground's | 0.10 | 0.30 | uses the ground normal at the root |
| Creatures | 0.25 | 0.18 | 0.10 | nearly smooth; see §4.6 |

**Globals** driven by `day_night.gd` and blended by biome (§5): `paint_sun` (starting `vec3(1.12, 1.04, 0.82)`), `paint_shadow`
(starting `vec3(0.50, 0.62, 0.95)` scaled so shade grass lands on `#427C53`), `paint_air` (haze colour) and `paint_air_density`.
At night the existing `ambient_color` fill and the moon keep working; bands soften (`s` x 2) so the night is calm.

**Air.** One function `paint_air(colour, world_pos, camera)` replaces `aerial()`: starts at 60 m (today 140 m), density x 1.6, colour per biome.
It is applied through the built-in `FOG` output of the spatial shader where the renderer supports it (painted-1 step 0 checks Forward+ and
Compatibility on 4.7 with a 5-line shader); fallback: engine depth fog with `fog_aerial_perspective`, colour from the global each frame.
No volumetric fog; mist in hollows (swamp, dawn) is the existing height term of `ground_fog()`.

**Screen.** Tonemapper **Linear, exposure 1.0** on the painted path (Q2): the palette hexes land on screen as written, which makes the look
checkable by sampling pixels; nothing is brighter than 1 except water glints (clamped 0.9). MSAA 2x with alpha-to-coverage for crisp leaf edges
(TAA smears painted edges and ghosts on grass). Glow low (0.15), only for sun glints, lava and glow organs. SSAO optional (Q3): contact
darkening is painted into the shaders instead (root of grass, base of trunks and rocks, under crowns).

**What we do not do, and why.** No Kuwahara or other paint filter (1-2 ms, shimmers when the camera moves, blurs creature patterns the player
chose). No outlines (the reference has none; they fight alpha-cut foliage). No hand-painted texture sets (no artist; everything is generated
from numbers, so every biome and any future planet gets the style for free, A163).

## 3. Trees and bushes

### 3.1 Species set (archetypes; each is a seeded generator, 3 shape variants per archetype)
| Id | Archetype | Height | Shape recipe | Where | Existing recipe it serves |
|---|---|---|---|---|---|
| P1 | Tall pine | 14-24 m | straight trunk bare to 50 %; 6-9 flat fan tiers, each 3-5 drooping fan cards + 1 flat ellipsoid core; top tuft | valley ring, lower mountains, dry forest | new (valley) |
| P2 | Spruce cone | 6-14 m | cone of 5-7 skirts (flattened cones with a scalloped hem), dark teal; trunk hidden | mountain treeline, cold forest | new |
| B1 | Round broadleaf | 5-9 m | trunk forks into 2-4 limbs; 7-10 round clumps; crown wider than tall | valley edge, meadow, forest | `caramillo` |
| B2 | Giant umbrella tree | 28-32 m | buttressed trunk, limbs spread flat, 10-12 clumps in a wide umbrella; hanging vine cards | the spring; jungle landmark | `madre_de_agua`, host of `soga_de_dosel` |
| J1 | Cloud-forest emergent | 12-22 m | tall thin pale trunk, 3 flat clump layers, moss cards on limbs | jungle / cloud forest | `nieblon` |
| J2 | Big-leaf and tree fern | 1.5-5 m | rosette of 6-9 broad blade cards (banana-like) or fern fans on a short stem | jungle understory, swamp edge | fern recipes |
| S1 | Bush | 0.6-2.5 m | 4-7 small clumps piled, bubbly outline; berry dots variant | everywhere wet enough | `perlilla`, `trenza_de_ribera` |
| S2 | Dry shrub ball | 0.3-1.2 m | one ragged sphere of twig cards, grey-green | scrub, desert, coast spray | `salvisca`, `suspiro` |
| C1 | Coast palm | 6-11 m | curved ringed trunk; 7-9 frond cards from one point, each bent; 2-3 dead fronds hanging | beaches, Caribbean coast | new |
| C2 | Stilt shrub (mangrove-like) | 2-5 m | arching stilt roots (rods), one flat clump crown | sheltered shore, swamp | new |
| D1 | Column succulent ("cactus-like") | 2-7 m | ribbed column, 0-3 upturned arms, flower dots on top; solid mesh, no cards | desert, badlands rims | new |
| D2 | Paddle and barrel cluster | 0.3-1.5 m | 3-8 flat pads or one ribbed barrel; solid | desert floor | new |
| T1 | Tundra dwarf (wind-flagged) | 0.5-2 m | leaning trunk, clumps only on the lee side (uses the climate wind direction) | tundra, high passes | new |
| X1 | Snag | 4-12 m | bare forked trunk, broken top, 0 cards; burnt black variant | every biome at 1-3 %; volcano; swamp | new |

Ground-cover plants (herbs, rosettes, moss, fungi, algae: 17 of the 28 recipes in `godot/game/data/flora.json`) keep their meshes and move to
the painted light only. Underwater flora (kelp, coral) is in §5.

### 3.2 How a tree is built (procedural, GDScript, seeded; from lab B with the changes in §3.6)
- **Trunk and limbs:** tapered rods, 8 sides near, 5 mid; root flare (radius x 1.6 over the lowest 6 %); limbs only down to the size that reaches a clump.
  UV unwrapped around (as `flora_mesh.gd:34 rod`), so the two-tone split and strokes need no texture.
- **Clump:** an ellipsoid position and radii. It carries (a) a **solid core** at 0.85 of the radius (icosphere, 20 or 80 faces) that fills the
  crown so no sky shows through and far LODs keep the outline, and (b) **leaf cards** tiled on the surface (Fibonacci points), each card
  tilted 25-40° outward and overlapping its neighbours by a third.
- **Soft crown normals (the key):** every core and card vertex gets `normalize(mix(vertex - clump_centre, vertex - crown_centre, 0.75))`.
  The crown shades as a few soft balls; no card ever shows its own plane.
- **Leaf cards:** 5 generated cluster textures per family in one 1024² atlas (R = coverage, G = tone step): broadleaf (round scallops),
  pine fan (needle strokes from a point), spruce hem, palm frond, big blade. Edge is hard (alpha to coverage), drawn at load, no downloads.
  The G channel adds one darker stroke inside the card so a clump is not a flat disc up close.
- **Clump tone:** each clump stores a tone offset (-1, 0, +1 band step, biased: higher clumps lighter) and each tree a hue jitter
  (±6 % toward yellow or toward teal) in the vertex colour and `INSTANCE_CUSTOM`. 3-5 % of broadleaf trees take the accent colour of
  the biome (autumn orange in the valley, red flowers in the jungle).
- **Under-crown shade:** fragments facing down (`N.y < -0.2` in the transferred normal) and the trunk's top third take the deepest tone,
  which paints the dark underside every reference crown has.

### 3.3 Shading
`paint_foliage.gdshader` (replaces the tree and shrub branch of `flora.gdshader`; keeps its see-through dither `focus_keep()` and the
night fill unchanged) and `paint_bark` in the same file (UV2 selects, as today): albedo = species palette (§3.7) x clump tone x jitter;
`paint_light()` with the foliage row; bark = two tones split by the sun side plus 3-5 dark strokes per turn and a lighter stroke on the sun
edge. Trunk base darkens over the lowest 0.4 m (contact).

### 3.4 Wind
Three layers, all in the vertex shader, no textures: (1) trunk sway: bend ∝ height², 0.15 Hz, amplitude 0.6 % of height (palms 2 %);
(2) clump bob: each clump moves as a unit by its own phase (stored per vertex), 0.4 Hz, 3-6 cm; (3) card flutter only within 30 m, 1.7 Hz, 1 cm.
A gust front (the grass's `meadowWave`, same direction and speed) scales all three, so a wave crosses grass and crowns together.

### 3.5 LODs and the distant forest
| LOD | Range (high tier) | Content | Triangles (P1 / B1 / S1) |
|---|---|---|---|
| Hi | 0-70 m | cores 80 faces, all cards, 8-side trunk, limbs | 2,400 / 3,000 / 600 |
| Mid | 60-260 m | cores 20 faces, 1/3 of the cards (larger), 5-side trunk, no limbs | 600 / 700 / 150 |
| Far | 240-900 m | 2 crossed quads with a generated 3-tone silhouette (per archetype, 256² in one atlas), normals of a sphere | 4 / 4 / none |
| Carpet | beyond 800 m | no instances: the terrain's forest weight paints scalloped crown tops (albedo and normal only, no vertex move, as I1 §2.3 ruled) in the same 3 tones | 0 |
Cross-fades are dithered over 10 m (60-70, 240-260, 800-900). Shadows: Hi and Mid cast; Far does not. One MultiMesh per archetype
variant per LOD per 128 m chunk. Because the far quads use the same band colours as the mesh, the switch is a shape change only; check:
luminance pop < 0.06 on a dolly (the round-2 tool), and mean colour difference ΔE < 3 between Mid and Far at 250 m.
Light tier: Hi to 40 m, Mid to 150 m, Far to 600 m, half the cards.

### 3.6 What to change from lab B (`lab/tree-style`, WIP read on 2026-11-27)
The lab proves the idea; these are the gaps against this design, for the builder of painted-1:
- pines are stacked ellipsoids: make them fan tiers (P1) and skirts (P2);
- one radial blob leaf texture: use the 5 cluster textures with a hard edge and an inner stroke;
- haze is mixed into `ALBEDO` with a fixed colour and ambient is faked through `EMISSION`: use `paint_air()` and `paint_shadow`;
- two greens chosen by a jitter value: use the species palette and per-clump tone steps;
- far LOD is 3 crossed quads with a white-ish texture: use the 3-tone generated silhouettes;
- no clump bob or gust front in the wind; no under-crown shade; no root flare.

### 3.7 Species palettes (light / mid / shade / deepest; trunk lit / trunk shade)
| Archetype | Foliage | Trunk |
|---|---|---|
| P1 tall pine | `#7FBF6A` `#4F9460` `#2D664D` `#104A49` | `#A0522D` `#5A2E26` |
| P2 spruce | `#5FA37C` `#3C7A63` `#24554F` `#0F3B40` | `#6B4A3A` `#3F2B27` |
| B1 broadleaf | `#9AD06A` `#63AE58` `#3A7F50` `#1F5A4A` | `#8A5A3C` `#51352C` |
| B2 giant umbrella | `#86C46F` `#4E9C5E` `#2C6E52` `#12464A` | `#9C7B5E` `#5C463D` |
| J1 cloud-forest | `#6FCB7E` `#36A06A` `#1C6F5C` `#0B4548` | `#B9B49A` `#6E7566` |
| J2 big-leaf / fern | `#A8E05C` `#58B95A` `#23805A` `#0D5049` | `#6F7A45` `#3E4A35` |
| S1 bush | `#7DB56A` `#4C8B5B` `#2E6650` `#174C47` | hidden |
| S2 dry shrub | `#B9C29A` `#8FA07F` `#647A6C` `#46585A` | `#8C7A66` `#57493F` |
| C1 palm | `#B5DB62` `#6FB45A` `#3C8457` `#1D5B50` | `#C9B089` `#84705C` |
| C2 stilt shrub | `#8DBB5E` `#56905A` `#30684F` `#184B47` | `#7A6A58` `#473E37` |
| D1 / D2 succulents | `#9CC08A` `#6F9C78` `#4A7568` `#2F5458`; flower `#F26A8D` or `#FFD23F` | none |
| T1 tundra dwarf | `#8FA96B` `#667F5A` `#46604F` `#2C4646` | `#7C6E63` `#4A423D` |
| X1 snag | none | `#B8AD9C` `#6F6A66`; burnt `#3A3436` `#1E1B1F` |
Accent crowns: valley `#E8A33D`, jungle `#E5484D`, tundra `#C7533B`.

## 4. Grass, ground, rock, water, sky, creatures

### 4.1 Grass and ground cover
- **Same colour as the ground.** `paint_ground.gdshaderinc` has one function, `paint_meadow(xz)`, used by the terrain and by the grass root:
  base between `#73BE62` and `#8FCB63` by a 3-octave noise (today's `tone()`), plus large soft **patches**: light patches `#A6DE5E` and
  dark ones `#559861`, 8-30 m wide, edges of 1-2 m (two thresholds of a warped noise at 0.012 /m), drifting 0.3 m/s with the wind (cloud-like
  light, as in the reel). The blade interpolates from that colour at the root to the tip colour (`#C2E48A` in sun patches,
  `#8ABD7D` elsewhere) with the curve `h^1.5`; the lowest 20 % is 8 % darker (contact). No per-blade random colour: variety comes from the patches and tufts.
- **Shape:** an instance is a **tuft** of 5 tapered blades (15 triangles, blade half width 3 cm at the base, height 0.25-0.45 m, tallest in
  the middle, tips curved by 25°), not a single blade. Wide blades read as brush strokes; thin ones read as noise.
- **Density (high tier):** near ring 0-32 m, 70,000 tufts (about 22 per m² before the grass map); far ring 32-90 m, 50,000 low tufts
  at 1.6x width; beyond 90 m only the painted ground. 120,000 instances and 1.8 M triangles against today's 252,000 blades. The torus model
  of `grass.gd` stays. Tufts fade by shrinking into the ground between 26-32 m and 75-90 m; since their root is the ground colour, the fade has no visible edge.
- **Light:** blades use the **ground normal** of their root, so the field shades as one soft surface; they receive the shadow map; rim 0.30
  toward the sun (seed-head glow at low sun). Blades do not cast shadows.
- **Wind:** the existing `meadowWave` front both bends the tufts (up to 35°) and brightens them by one half band as it passes;
  a small 1.6 Hz gust on top; push-away round creatures (the `occ[12]` array) stays.
- **Patches and height:** taller tufts (x 1.5) in drifts along forest edges and wet ground (Acechador's tall grass, A28, keeps its height);
  short and sparse on dirt, none on rock, paths and keep-outs. Driven by the look weights (§4.2) and `veg_tex.b`.
- **Flowers:** 4-petal cards on a stem, in drifts from a noise mask (about 12 % of the meadow area, 1.5 flowers per m² inside a drift), visible to
  45 m; beyond that the ground shader paints the drift as speckle of the same colour. Valley: white `#F4F1E4`, yellow `#FFD23F`,
  a few violet `#9C7BD8`. One extra MultiMesh.
- **Meeting the ground:** root colour = ground colour, root darkening, shrink fade, and the ground patches continue under the grass:
  that is the whole trick. Under trees the ground and tufts take the shade tone from the real shadow map.

### 4.2 Ground
- **No textures.** Albedo is a flat colour per look zone (meadow, forest floor, bank, dirt, sand, scree, snow...) with the two-scale soft
  patches above. Zones come from the **look weights** I1 designed (`look_tex`, ~2 m texels, and `greybox.look.json` for the alpha valley: kept as is).
- **Painted edges between zones:** the border is warped by noise (amplitude 1.5 m) and drawn in two steps 0.4 m apart, so a path has a lip
  of intermediate colour instead of a gradient: it reads as a brush edge. Dirt paths: `#E7CD93`, lip `#C9B77E`.
- **Close-up (0.8 m eye):** a generated 512² single-channel **stroke map** (short directional dabs), one tap, world scale 3 m, ±5 % on value
  only, direction following the slope. It is the only ground texture (0.3 MB). Plus sparse painted props: pebbles and small rocks
  (flat-shaded lumps, 1 per 20-60 m² on dirt and banks), fallen cones under pines, fungi on the forest floor (existing recipes). No decals.
- **Forest floor:** `#5C7A4E` with needle-brown patches `#8A7A52` under P1/P2 and leaf-green under broadleaf; fewer, shorter tufts (25 % density).
- Sim heights never change; the terrain vertex code is I1-1's shared include.

### 4.3 Rock and cliffs (Star massif kept, painted not scanned)
- **Planes, not grain.** Rock uses the crisp band row of §2 on the mesh normal plus a **facet normal**: a 3D cellular noise (cells 2-6 m,
  two scales) tilts the normal by up to 18° per cell, so a smooth heightfield cliff breaks into flat painted planes with hard edges between
  them. Cracks: the cell borders, drawn as dark lines 3-6 cm wide within 40 m, fading out by distance.
- **Strata (A172):** the generator's cap rock and bands (period 47 m) stay where they are; the existing mapping in `rock_mapping.gdshaderinc`
  gives each fragment its stratum. Each stratum is one flat colour from a 5-step ramp per biome, with a thin dark line under each ledge and a
  light line on its top edge; every third band is wider and paler (the cap). Varnish: 3-7 wide vertical strokes per 100 m of face, one tone darker, below the cap.
- **Scree and talus:** flat colour with scattered darker dabs (cell noise thresholded), pebbles as props near the camera.
- **Ridges:** the lit side takes `paint_sun`, the shaded side goes straight to the shadow tone with a crisp edge at the ridgeline: this
  is what makes far mountains read as cut paper in the reel. Snow caps: flat white with a blue shadow, edge by slope and height with a painted lip.
- Photo textures of `rock_photo.gdshaderinc` are not sampled on the painted path (kept for the old path until the owner passes PW-3).

### 4.4 Water (stylised, made to be good at 0.8 m)
What was wrong up close before: sine normals, a single colour ramp, a soft white smear for foam. The painted water has six parts, all
analytic (no SSR trace, no texture arrays):
1. **Depth colour in three soft steps** from the exact ground (as today, `ground_tri`): clear shallows (alpha 0.35, the painted bed shows
   through), turquoise band, deep blue; per biome (§5).
2. **Shore line:** a hard white line 4-6 cm wide at the waterline, wobbling with noise, and a second thinner line 12-20 cm out that
   moves in and out every 3 s (the painted lapping). Wet band on the bank: ground x 0.75 and bluer for 0.4 m above the line (I1's `fr_wet` rule).
3. **Ripple cells:** a drifting cellular pattern (two layers moving against each other). Its lines are drawn bright on the bed in shallows
   (caustics, to 1.5 m depth) and as thin light strokes on the surface. This is the up-close interest.
4. **Reflection without tracing:** the sky gradient by Fresnel (flat at grazing angles), the sun as hard-edged sparkles (thresholded,
   clamped 0.9), and a dark bank reflection: the surface darkens to the shade tone within 2-6 m of forest or cliff on the far bank (from the look weights).
5. **Life:** ripple rings round creature feet and bodies (the occluder array already feeds grass), rings from falling drops under trees,
   lily pads and reeds as painted cards at the pond edge (keep-outs respected), a few floating leaves that drift.
6. **Streams and falls:** flow strokes (stretched dabs moving along the river tangent, speed from the ribbon), white strokes at drops,
   a painted foam fan at the foot of each drop; waterfalls are vertical white-blue stroke ribbons with a mist card (cliff biome landmark).
The sea adds a slow swell (vertex, light only on the visual mesh) and two foam lines on beaches.

### 4.5 Sky and air
- Sky: 3-stop gradient per biome and hour (the existing sky globals), sun disc soft; clouds from `clouds.gdshaderinc` thresholded to 2 tones
  with flat bases; cloud shadows are the meadow's drifting dark patches (same speed and direction, so they agree).
- Air: §2. Distance planes separate by colour: at 300 m things keep 60 % of their own colour, at 1 km 30 %, at 3 km 12 % (valley values);
  sunward haze turns warm (`#FFE2B0`). Checks that pillar 4 survives: the far needle and both hollow markers stay ≥ 0.18 in luminance contrast
  against the sky from the hatch camera.
- Day cycle: dawn peach haze and long teal shadows; noon as the reel; dusk orange `paint_sun` with violet `paint_shadow`; night per the night-sky plan.

### 4.6 Creatures (A24, A161: one style)
A24 stands: naturalistic bodies, generated per genome, the player's colours authoritative, hue never shifted. The world moved toward flat
colour, so creatures must not look like scanned objects in a painting, nor become cartoons. Proposal, all in the light, none in the albedo:
1. **Same light:** creature shaders call `paint_light()` with the creature row (soft 2-band, wrap 0.25). The shaded side takes
   `paint_shadow`, so a creature under a tree is teal-shaded like the grass round it. The player's base, pattern and belly colours are untouched.
2. **Less micro-detail:** normal-map strength x 0.5 and no detail normal beyond 6 m, so the body reads as shapes; patterns (reaction-diffusion,
   rosettes) keep full contrast because they are colour, not relief.
3. **Gloss as an accent:** specular only on eyes, wet skin, keratin tips and gel; elsewhere roughness ≥ 0.75.
4. **Rim:** sky-coloured rim 0.10 (helps the silhouette against painted grass; replaces part of the SSS look).
5. **Same air** and a soft contact shade on the ground (the existing occluder disc, strength as today).
6. **A toggle** `creature/paint` 0..1 (console `paint creatures 0|0.5|1`) so the owner compares on the RTX; default 1.
No change to meshes, parts, patterns, the creator or the sim. If the owner finds creatures too smooth or too real, the softness and the
normal strength are the two dials (Q5).

## 5. Biomes (A86's eight, plus volcano and swamp as looks, A173)
Palette order: **ground sun / ground shade / vegetation / rock or accent / water / air**. Landmarks are look proposals; their places belong
to the exploration plan (important places in hollows, never on summits; the landmark is half-seen from the approach, A154).

| Biome | Palette | Vegetation | Ground and rock | Water | Light and air | Landmarks (half-seen) | Read at a glance |
|---|---|---|---|---|---|---|---|
| **Meadow** (start valley) | `#A6DE5E` `#427C53` `#63AE58` `#E6DDD1` `#4FC4C9` `#BFE6F2` | P1 on the ring, B1 at edges, S1, tall-grass drifts, white and yellow flowers | patchy green, ochre paths, pale boulders | clear pond, turquoise, lily pads | high sun, mild haze, drifting cloud patches | the far grey needle over the pass (exists); the giant umbrella tree B2 crown over the forest ring at the spring | bright yellow-green floor with a dark pine wall |
| **Mountain range** (the spine) | `#C9CFC4` `#6E86A6` `#3C7A63` `#F4F7FA` snow `#7FB7D9` `#DCEBF5` | P2 to the treeline, T1 above, cushion plants | cut-paper ridges, pale grey lit / blue shade, scree fans, flat white snow with blue shadow | tarns: dark blue with a white rim; thin white waterfall ribbons | cold, thin haze, hard shadow edges | a notch pass with a leaning spire beside it; a tarn in a cirque seen first as a waterfall below | white and blue zigzag skyline |
| **Jungle / forest** (windward) | `#58B95A` `#0D5049` `#36A06A` `#E5484D` flowers `#3E8F7A` `#A9D9C2` | J1, B2 emergents, J2, vines, S1; 4 % red-flower crowns | dark floor `#3F6B4A`, moss rocks, roots as props | green rivers, mist at falls | humid green haze from 40 m, light shafts as bright ground patches (no volumetrics) | emergent B2 giants above the canopy; a sunlit clearing in a hollow seen through trunks | saturated dark green with mist and red specks |
| **Desert / badlands + canyon** (leeward) | `#F0C987` `#9A6B6E` `#9CC08A` `#D9774A` strata `#3FA7A0` `#F3DDB5` | D1, D2, S2, X1; almost no grass | **mesa strata in 5 flat steps** `#F2D6A2` `#E9A66B` `#D9774A` `#B5523F` `#7E3B3A`, pale cap, talus cones, sand washes with painted ripples | rare: teal pools at the canyon floor, green fringe | warm low sun, violet shadows, dusty yellow haze | the worm dune (A154) in the dune sea; a rock arch whose opening shows the next mesa; canyon mouth seen as a dark slit | orange stripes and violet shadows |
| **Tundra** (high plateau / north tip) | `#C9C98F` `#6C7C8C` `#8FA96B` `#C7533B` `#5E88A8` `#E6EEF2` | T1, tussocks, lichen dots, red and ochre ground patches | ochre-olive ground with red moss patches, snow drifts in lee hollows, dark boulders | steel-blue ponds with ice plates (flat white polygons) | low pale sun, long blue shadows, white haze | a ring of standing boulders (erratics) on a rise; steam from a hot spring in a hollow | ochre and rust with white patches, no trees |
| **Cliffs / coast** (exposed) | `#9CCB6A` `#3E6E63` `#B9C29A` `#EDE6D6` cliff `#2F7FB5` `#CFE6F0` | S2, wind-leaned B1, grass to the edge, sea-bird perches | pale banded cliff with dark base, green cap ending in a hard edge, sea stacks | deep blue, two white foam lines, spray cards | bright, salt haze, strong wind in the grass | a sea stack with a hole; a waterfall dropping from the cliff edge into the sea | green top, white wall, blue sea: three flat bands |
| **Caribbean shallow sea** (sheltered) | `#F7EBC8` sand `#D9C9A0` `#B5DB62` `#FF8A6B` coral `#3FD6C8` `#D8F3F0` | C1, C2 on shore; under water: corals (clump generator with coral palette `#FF8A6B` `#F2C14E` `#B07CD8`), sea grass, kelp ribbons | white sand, wet band, reef as dark patches seen from land | turquoise in 3 steps `#8FF0DD` `#3FD6C8` `#1E8FB8`, bright ripple cells on the bed | very bright, soft warm shadows | the reef's drop-off as a dark blue line; a sand islet with one leaning palm | turquoise with dark reef patches and palms |
| **Abyssal trench** (after v1) | `#0E2A3F` `#06131F` `#1FD1C1` glow `#FF4F9A` glow, water `#0A2236`, particles `#9FE8FF` | glowing stalks and fans (emissive band shading inverted: light comes from the plant), tube clusters | black basalt in 2 tones, white vent chimneys | this is the water: fog by depth, marine snow | no sun: the only light is glow; `paint_shadow` nearly black-blue | a field of vent chimneys glowing below the drop-off; a whale-fall skeleton | black with cyan and pink points |
| **Volcano** (look) | `#4A4046` `#211C24` `#7FA35A` pioneers `#FF7A2E` lava `#E8D35A` sulphur, air `#C9A79A` | X1 burnt, ferns in cracks, D2 on old flows | flat black-violet basalt, glowing crack lines (emissive, thresholded), sulphur-yellow rims, ash slopes `#6B6068` | crater lake acid green `#9FD66B` | plume tints the air pink-grey; at night lava lights the plume | the plume itself from across the island; a lava tube mouth in a hollow | black cone with an orange line and a plume |
| **Swamp** (look) | `#7C8F4E` `#2F4A3F` `#5E8A4C` `#C9B458` `#4A5D3A` water, `#B9C7A6` air | W1 = B1 with flared base and hanging moss cards, C2, reeds, lily pads, X1 | mud `#5B4F3C`, moss hummocks, standing water between tussocks | olive, opaque, duckweed speckle, slow rings | low mist (height fog), green-grey cast, motes at dusk | a drowned giant snag grove; a dry island with a lone B2 | olive flats with pale dead trunks in mist |

Rules that keep ten palettes one world: the same band shapes and softness everywhere; shadows always bluer than the lit side; one
accent colour per biome; value contrast between a biome's ground and its vegetation ≥ 20 % (so plants never melt into the floor);
biome borders blend palettes over 60-150 m through the look weights, with the painted edge of §4.2. From the air (flyer perches, A154) each
biome is one colour mass with its landmark breaking the outline.

## 6. Budget and tiers
High tier, RTX 5060 laptop, 2560x1440, GPU ms. **Estimates**, to be replaced by the ablation bench of I1-1 (`make bench BENCH_ABLATE=1`).
Today the bare grey valley runs about 22 ms (45 fps, p95 32 ms; renderer not recorded): that is the **base**, and the painted look does
not shrink it by itself. I1-1 step 0 still measures it first; if the base is over 5-6 ms GPU or CPU-bound, the frame-rate fixes come first.
Two base costs may fall with this plan and the bench will say: the terrain fragment no longer samples photo rock textures, and grass
drops from 252,000 instances to 120,000.

| # | Feature (`off=` key) | I1 PBR plan | Painted | Why | Levers, in order |
|---|---|---|---|---|---|
| 0 | Base: terrain geometry, sky, creatures, UI (`look=grey`) | ≤ 5.0 | ≤ 5.0 | same gate | I1's levers |
| 1 | Sun shadows (`shadows`) | 1.5 | 1.2 | 3 splits to 200 m; grass, far trees, pebbles do not cast | 200 → 120 m; 2 splits; 4k atlas |
| 2 | Ground and rock (`ground`) | 1.5 | 0.4 | no arrays, no detiling; 1 stroke tap + noise | cracks off beyond 20 m; facet noise 2 → 1 scale |
| 3 | Grass and flowers (`grass`) | 1.2 | 1.0 | fewer, wider tufts; overdraw is the cost | near ring 32 → 24 m; far ring off; tufts x 0.7 |
| 4 | Trees, far forest (`trees`) | 1.5 | 1.3 | no bark arrays; solid cores cut overdraw | Hi 70 → 50 m; cards x 0.6; Far from 180 m |
| 5 | Props: rocks, cones, fungi, lily pads (`props`) | 0.8 | 0.3 | no clutter layer, no decals | radius 60 → 40 m |
| 6 | Water (`water`) | 0.4 | 0.25 | no reflection trace | ripple layers 2 → 1; bed see-through off |
| 7 | SSAO (`ssao`) | 0.5 | 0.4 | optional (Q3) | off |
| 8 | SDFGI | 1.5 | 0 | the shadow colour is authored | n/a |
| 9 | Volumetric fog / air (`air`) | 0.6 | 0.1 | air is a shader function | n/a |
| 10 | AA + glow (`aa`, `glow`) | 0.5 | 1.0 | MSAA 2x for alpha-to-coverage leaf edges | FXAA instead of MSAA; glow off |
| | **Total** | **14.5** | **10.95** | | FSR stays the last resort (I1 Q8) |

Headroom about 5.6 ms of 16.6 (I1: 2.1). Counts: draw calls ≤ 900 high / ≤ 450 light; triangles in view ≤ 4 M high; texture VRAM added
≤ 6 MB (leaf atlas, far-tree atlas, stroke map, all generated at load) against +110 MB; repo +0 MB against +38 MB; no first-run import wait.
p95: scatter applies one chunk per frame, generation on worker threads (I1's rule, kept).

**Light tier (Compatibility):** the same shaders and palette. Differences only in amounts: no MSAA (FXAA), no SSAO, no glow, shadows 2 splits
to 100 m, tufts x 0.5 with the far ring off, tree LOD distances of §3.5, water without bed see-through, props to 30 m.
Target as world-look §3.2: integrated GPU, 720p, 30 fps; not slower than today's valley; software-GL ratio ≤ 1.10 against the previous commit.
**Agents and the look:** because nothing depends on Forward+-only effects, the software-GL stills show the real colours. Every brief has a
pixel check: sampled patches of the still against the palette hex, ΔE ≤ 8. The owner's RTX run remains the verdict (and the only frame-time number).

## 7. Order, and what happens to I1
- **I1-1** (`look/i1-1-tier`: lit switch, `terrain_lit.gdshader`, HQ env, `godot_albedo` fix, `valley/look` switch, bench with GPU ms and
  ablation): **continues unchanged**, with three notes for its builder: do not tune SDFGI or volumetric fog (they stay off on the painted
  path), keep `ambient_light_disabled` available on `terrain_lit` (the painted light needs it), and add the bench keys of §6.
- **I1-2 ground PBR → replaced by `painted-3`.** Kept: `look_tex` weights, `greybox.look.json` zones and keep-outs, the wet-band rule,
  far canopy on the terrain (albedo and normal only). Dropped: the 8 x 2K arrays, height blend, detiling, dual scale, +110 MB VRAM, +38 MB repo.
- **I1-3 scatter → replaced by `painted-2` (grass, flowers) and the props step of `painted-3`.** Kept: the torus grass, the chunk streaming
  model (worker threads, one chunk per frame), the placement rules (≤ 0.45 m on walkable ground, keep-outs). Dropped: three realistic grass
  species, the clutter layer, scanned models, decals.
- **I1-4 forest and water → replaced by `painted-1` (trees) and `painted-4` (water, sky, air).** Kept: forest stands on the ring slopes
  and outside keep-outs (I1 Q4), depth from `ground_tri()`, flow from the river tangent, the quality presets and the full bench at the end.
  Dropped: bark arrays, octahedral impostors baked in Blender, the SSR trace and refraction.
- The forest-real lab (round 2) and the mesa lab (`lab/biome-look-1`) stay as labs; their PBR recipes are not ported. The mesa lab's
  shape work (strata positions, talus) is the input for the desert round. Close `lab/biome-look-1` in STATUS as "superseded by A180" (48 h rule).

| Order | Brief | What | Depends on | Tracker |
|---|---|---|---|---|
| 1 | `docs/briefs/painted-1-trees.md` | `painted.gdshaderinc`; P1, B1, S1, X1 in the game; forest ring from the look map; LODs, wind | WL-T1 lab B result (shapes); independent of I1-1 (flora is already engine-lit) | PW-1, AL-4 |
| 2 | `docs/briefs/painted-2-grass.md` | `paint_meadow()`; tufts, patches, wind, flowers; meadow ground colour shared with the terrain | I1-1 merged | PW-2, AL-4 |
| 3 | `docs/briefs/painted-3-ground-rock.md` | look weights and zones; painted edges, stroke map, forest floor, paths, banks; facet rock, cliffs, props | painted-2 | PW-3, AL-4 |
| 4 | `docs/briefs/painted-4-water-sky.md` | painted pond and streams; sky, clouds, `paint_air`; tonemap and AA; full ablation bench and presets | painted-3 | PW-4, AL-4, AL-5 |
| 5 | `docs/briefs/painted-5-creatures.md` | creatures on `paint_light`, the toggle | painted-1 (the include) | PW-5, AL-4 |
| 6+ | `docs/briefs/painted-6-biomes.md` | one biome per round: first the biome past the pass (Q1), then the rest in A173's order | painted-4 | PW-6.n |

Estimate: briefs 1-5 about 5-6 agent-days in lane C of `docs/plans/alpha.md` (I1-2..4 were 3; the painted set adds the creature step and
reuses less lab code), then about 1.5 days per biome round (no texture sourcing, no import).

## 8. Tracker rows to add (Claude adds them; each brief names its row)
| Id | Test | Pass if (owner on the RTX) |
|---|---|---|
| PW-1 | Painted trees in the valley | forest ring reads like the reel's trees at 0.8 m eye, 30 m and from the crest; no popping walking in and out; `trees` ≤ 1.3 ms |
| PW-2 | Painted grass | grass and ground are one surface; waves and patches move; flowers in drifts; `grass` ≤ 1.0 ms |
| PW-3 | Painted valley ground and rock | paths, banks, forest floor and cliffs look painted at 0.8 m and from the crest; the pass and the needle still read; `ground` ≤ 0.4 ms |
| PW-4 | Painted water, sky and air; frame rate | the pond is good at 0.8 m (owner disliked it before); planes separate with distance; bench ≥ 60 fps avg, p95 ≤ 20 ms at 1440p (AL-5) |
| PW-5 | Creatures in the painted world | player, siblings, grazers, raiders and the giant look part of the valley with `paint creatures 1`; the player's colours unchanged |
| PW-6.n | Biome look n | per round: recognised from 1 km in a 2-second glance; its landmarks half-seen from the approach; frame within the valley's budget |

## 9. Risks
- **Soft band edges on low-poly terrain** can show as contour lines on gentle hills: ground softness 0.10 and normal smoothing first; fall back to unbanded ground with only the tints.
- **Alpha-to-coverage without MSAA** (light tier, or if MSAA is cut) dithers leaf edges: the solid cores hide most of it; cards switch to alpha scissor there.
- **`FOG` output or `light()` behaviour differing between renderers on 4.7:** painted-1 step 0 tests both before anything is built on them.
- **Facet noise on cliffs swimming with LOD changes:** it is in world space and does not depend on the mesh, so geomorph cannot move it; check with the popping dolly.
- **Creatures too flat or still too real:** the toggle and two dials (Q5); A24's naturalism is not given up, only the light is shared.
- **Colour drift old path vs painted path:** accepted; the old self-lit path stays only until PW-1..4 pass, then is removed in a cleanup step (owner's call).
- **Estimates are not measurements.** The base frame (22 ms today) is the real risk to 60 fps, not the look.

## 10. Owner questions (recommended default in bold)
1. Which biome is "the first biome past the pass" for the alpha? **Desert / badlands with the mesa strata** (the strongest contrast with the green valley, Star massif's signature shape, few plants so it is the cheapest round); or jungle / forest (reuses the valley's trees, less contrast).
2. Tonemapper on the painted path: **Linear, exposure 1.0** (colours land exactly on the palette); or AgX 0.85 as the lab (softer, less saturated). A/B with `CPORE_TONEMAP`.
3. SSAO: **on at low strength (0.4 ms) if the bench allows, judged with an A/B key**; the look does not depend on it.
4. Trees inside the playable valley floor: **no for the alpha** (I1 Q4 kept: forest on the ring slopes, crest and channel walls, visual only); walk-in forest needs sim trunk records later.
5. Creatures: **shared light and shadow colour, half-strength normal maps, gloss only as accent, default on with the toggle to compare**; or leave creature shading as it is.
6. Flowers and accent crowns (orange trees in the valley, red in the jungle): **yes, 3-5 %**; or plain green.
7. Antialiasing: **MSAA 2x** (crisp painted edges, about 0.8 ms); or FXAA (cheaper, softer).
8. Remove the old self-lit look and the photo rock textures once PW-1..4 pass: **yes, in one cleanup step after the alpha** (until then both paths exist; the grey box stays either way).
9. The realistic labs (`lab/forest-real-2`, `lab/biome-look-1`): **keep the branches as references, port nothing more from them, close biome-look-1 as superseded**.
10. Abyssal trench look (glow-lit, after v1): **design accepted as a direction only; no round until gills (W7)**.
