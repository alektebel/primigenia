# Canon creator builds

Sources: each `lore/creatures/<id>.json` body, body_plan and chains (A207). Genomes: `godot/data/creatures/canon/<id>.json`, current `cpore.creature/5` creator format. No new parts or gameplay abilities.

**Scale and palette status:** lore supplies qualitative sizes and colour words, not centimetres or hex colours. All radii and hex palettes below are starting interpretations awaiting the canon-card owner test. Radius means half the largest horizontal span of the built **body mesh**, excluding limbs/growth/parts. This is not a bounding sphere and not the combat projection (which clamps radius to 40–400 cm). Atalaya’s height and Globo’s hanging chain are preserved independently of footprint. Palette order is base / pattern / underside; part keratin, eye and glow colours follow shared runtime materials.

Machine-readable targets and habitat backdrop colours: `godot/data/creatures/canon_builds.json`. `test_canon_builds.gd` checks 15/15 studio imports, runtime bodies, geometry and ±20% of these starting radii. It also checks lore sources remain canon. Render and confirm silhouettes before marking Passed.

| Creature | Parts used | Approximations (per-creature list) | Scale in cm | Palette |
|---|---|---|---|---|
| vinagron | `fauces`, `ojo`, `pata`, `antena`, `sac_spitter`, `placa`, `trompa` | 1. Sensory front legs use paired antennae; four walking legs retained.<br>2. Tail-cap trompa supplies the rear-facing nozzle; nearby sac_spitter suggests the gland (its body mount points forward). No vinegar-specific organ.<br>3. Round spine plus plates suggests a flattened ridged hide. | radius 65 (starting value) | #302b28 / #14171a / #c8b994 |
| odrero | `romo`, `ojo`, `pezuna`, `oreja` | 1. Swollen spine represents the water bladder; no functional water sac.<br>2. Mottled skin suggests salt crust; elastic folds are not modelled. | radius 100 (starting value) | #9b896b / #665744 / #e5ddc8 |
| trampero | `pinzas`, `ojo`, `pata`, `placa`, `excavadora` | 1. Upturned pinzas approximate emergent pit jaws; no everting jaw.<br>2. Dorsal placa is the mineralised shield. Pit and burial are habitat behaviour, not genome geometry. | radius 80 (starting value) | #82786b / #494640 / #c0b59b |
| saltarroca | `romo`, `ojo`, `pezuna`, `oreja` | 1. Wide pezuna pairs suggest padded keratin-rimmed feet; no bespoke cliff pad.<br>2. Spring action and throat pouch are not encoded as new organs. | radius 80 (starting value) | #898579 / #55564f / #c4bcaa |
| hondero | `romo`, `ojo`, `pata`, `arm_grasper`, `oreja` | 1. Existing grasping arms provide the long forelimbs; no rock is fused into the body.<br>2. Mottling suggests the dark saddle and red leaf rub; no fixed regional stain. | radius 75 (starting value) | #827567 / #363431 / #ad8a72 |
| aguijon | `aguijon`, `sac_spitter`, `fauces`, `ojo`, `aleta` | 1. Thin tube with lateral fins suggests a flat dead leaf.<br>2. Aguijon supplies the needle; sac_spitter suggests its venom bulb, without venom mechanics. | radius 55 (starting value) | #646c3a / #343b24 / #b5a16a |
| atalaya | `romo`, `ojo`, `pezuna`, `oreja` | 1. Thick pezuna columns approximate broad tendon-sprung pads; no new anchor-hoof part. | radius 230 (starting value) | #92918c / #666b6b / #c4bfb1 |
| aceitera | `pico`, `ojo`, `zanca`, `wing_glider`, `sac_spitter` | 1. Pico approximates the broad serrated comb bill.<br>2. Folded wing_glider pair suggests stiff oily wings; no feather plumage.<br>3. Sac_spitter suggests neck oil stores; no vomited-oil mechanic. | radius 60 (starting value) | #343b3c / #191e23 / #b6ad91 |
| lanudo | `romo`, `ojo`, `pezuna`, `cuerno`, `oreja` | 1. Dense short tendril growth approximates wool; no hair shader or seasonal shedding.<br>2. Bulky spine suggests back fat. Forward-tilted cuerno pair supplies snow-rake horns. | radius 100 (starting value) | #bcb39e / #73695c / #e4dfcf |
| cierzo | `fauces`, `ojo`, `zanca`, `sac_spitter`, `pua` | 1. Sac_spitter stands in for the legendary cryo gland; no frost VFX or ice bridge.<br>2. Pua ridge suggests pale crystals. Short tendrils suggest dense fur; zanca feet lack fur pads. | radius 120 (starting value) | #c8d3d5 / #647783 / #eef2e7 |
| tizon | `romo`, `ojo`, `fire_gland`, `sac_spitter`, `placa`, `trompa` | 1. Tail-cap trompa supplies the rear-facing nozzle; nearby fire_gland suggests the hot chamber (its body mount points forward).<br>2. Sac_spitter approximates the dorsal oil store; no sulfur film, mixing chamber or pulsing red veins.<br>3. Mottled tube is the slug mantle; plates suggest cracked crust. | radius 300 (starting value) | #d2c292 / #a95e40 / #ece0b2 |
| arponera | `trompa`, `ojo`, `cuerno`, `placa`, `pua`, `lure_lantern` | 1. Trompa plus tilted pua approximate proboscis and harpoon tooth; no firing tether.<br>2. Cuerno plus placa suggest a cone shell, not a spiral shell.<br>3. Lure_lantern is present, but its shared glow material is not a dedicated blue neck light. | radius 65 (starting value) | #4d665e / #252e31 / #a2bfc7 |
| tragarenas | `fauces`, `pua`, `antena` | 1. Long 9-node tube approximates the giant worm; no segmentation or peristaltic gameplay.<br>2. Fauces with circumferential pua approximate the everting spine ring.<br>3. Paired antennae approximate papillae rings; body is shown exposed, not buried. | radius 1200 (starting value) | #bba176 / #70634e / #e3cea2 |
| globo | `bulbo`, `trompa` | 1. Vertical pear-shaped spine approximates the gas bladder; shared skin is opaque, not translucent.<br>2. Mirrored bilateral growth approximates biradial tentacles and fused zooids. Tendrils capped at 2.4 m by creator format.<br>3. No gas buoyancy or rider lifting is granted by this genome. | radius 250 (starting value) | #bcd9cd / #789da6 / #f0e2c6 |
| tejedora | `pinzas`, `ojo`, `zanca`, `sac_spitter`, `antena` | 1. Four mirrored zanca pairs supply eight stilt legs; no specialised spider tarsi or wrapping joints.<br>2. Rear sac_spitter stands in for the silk gland; no web is generated.<br>3. Antennae approximate sensory bristles. | radius 90 (starting value) | #62594b / #302f2b / #a89b77 |

Growth recipes are existing `cpore.growth/1` tendrils (Lanudo, Cierzo, Globo); they are approximations, not new catalogue parts. The creator mirrors lateral parts by default, so each leg record represents a pair. Hondero has one hind-leg pair plus one grasping-arm pair; Aceitera one leg pair plus one wing pair; Tejedora four leg pairs. Globo uses bilateral mirroring because the radial plan only supports 3–8 folds, not two.

Reproduce after `make godot` (run by owner/Claude, **not run by this task**):

```sh
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 300 xvfb-run -a godot --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3 --path godot --script res://devtools/tools/canon_render.gd
```

Outputs: `docs/evidence/canon-builds/<id>.jpg`, 1280×960, habitat-coloured ground/backdrop, automatically framed full rest geometry. JPGs are pending visual review.
