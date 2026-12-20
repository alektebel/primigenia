# PART-2 C · Fauces

## Handoff

On `art/parts-mouth-skull`, building on 32114b87. The scan extraction and attribution are in 0d0f0f1d. The revised procedural mouth, proof, animation range, board script and JPGs are local. Git could not create the worktree index.lock on the read-only mount. No merge or push. Preserve the ignored `build/parts-review/C.blend` and `baseline.json` when collecting this work. Owner decision on PART-2 remains open. Live software GL review is outstanding because Xvfb could not open a display here. Check the join on a thick neck and the bite at maximum wind-up.

## What changed

I used the supplied CC0 Smithsonian hamadryas baboon (Papio hamadryas) cranium USNM 258502 and mandible USNM A49732. These are different individuals. The source identifiers and licence are in tools/ship/CREDITS.txt. The existing Blender extraction in tools/blender-mcp/papio.py registers each specimen to its dental plane, cuts the face and jaw, samples separate left, right and depth measurements at 13 stations and bakes residual lateral relief into two strips of a 256 × 256 tangent normal atlas. No scan is in this worktree.

The two skin lofts in godot/creature/fauces.gd follow these sections. I gave the bridge a descending profile, carried the cheek back over the hinge, raised the ramus behind the angle and tucked the gum ends inside the cheek. The rolled lips follow the actual skin vertices. A recessed skin collar shares the creature’s rest-space pattern and countershading, with cheek normals blended toward its surface. The two sides retain scan asymmetry. The seed varies crown wear from .94 to 1.039. The curved enamel crowns use the exemplar spiral with .36 rad turn and two growth bands. Lower canines are 80% of upper length. Short crowns are .256 r.

The scale r retains PART-1’s .55 × size and .22 exponent above the mount radius. All lengths in the table are multiples of r. Lower reach is 94% of upper. Form comes from the existing creature seed modulo three. No genome, catalogue, cost, anchor, simulation or action timing changes.

| Form | Upper reach | Canine | Teeth | High / medium tris | Low tris | Mesh draws |
|---|---:|---:|---:|---:|---:|---:|
| A | 1.42 | .415 | 12 | 2,364 | 740 | 22 |
| B · starter | 1.19 | .370 | 8 | 2,232 | 688 | 18 |
| C | 1.66 | .455 | 16 | 2,496 | 792 | 26 |

## Five checks

1. **Turnaround.** I inspected the JPGs in docs/evidence/parts-valley/C. In turn.jpg, pairs of rows compare PART-1 with this mouth on the starter, thick and long thin specimens. Columns show front, side, top, oblique and below. The profile now reads as a tapered animal muzzle. I find the eyeless starter mildly uncanny straight on, especially when the nostrils read as eyes. It looks neutral in profile and in the editor. Form C looks more predatory. There is still a small shading discontinuity at the rear on thick heads, and the low lip and throat are angular.
2. **Moving pieces.** The scan places the condyle 15.51 mm above the registered plane and .3604 jaw lengths behind the cut. In the dressed model the transverse pivot is at y = .012 × 15.51 r, z = (−.08 − .3604 × (.94 × reach + .08)) r. The chin, lower gum and lip, lower teeth, tongue and rear lining rotate together. The upper teeth and hinge stay fixed. A full-strength 1.3 bite input originally swung the chin through the neck. The visual GAPE table now registers fauces at .60. The rig gives .06 rad at idle, .51 at input 1 and .645 at peak. The studio test mode reaches .60. The only existing assertion edited is the expected angle at input 1 in actions/test/run_tests.gd, from .81 to .51 with the same .02 tolerance. The 25% minimum lip separation checks are unchanged.
3. **Godot.** variants.jpg and open.jpg show authoring zero and .42 rad. Columns A/B/C, rows low/medium/high. action.jpg shows high ActionRig idle, bite peak and studio maximum. The proof checks all five poses for all nine form/tier pairs, tooth seating using CreatureFit’s ellipsoid test, fixed pivot and upper tooth, moving lower tooth, collar UVs and material, gum tangents and normal texture, and triangle limits. I inspected the nest and valley cameras at all tiers. The high views are saved. The gape reads at about 2.71 m. At 11.87 m individual teeth cannot be resolved. These are headless CPU inspections of Godot mesh arrays with approximate lighting, without environment, UI, final shaders or skeletal deformation. A seamless animated joint cannot be certified from these images.
4. **Review file.** The CPU Cycles board compares PART-1 B and the three new variants, fitted separately. The Blender file has selectable pieces, a jaw parent in each collection and the atlas packed. Vertex pigments approximate game materials. The board rows show oblique, profile and .42 rad open.
5. **Cost and materials.** Counts above are per instance before shadows. One shared 256² normal map, up to 256 KiB as RGBA8 at base level, plus the existing body tile. Both gum meshes use #884842 roughness .39, clearcoat .23, normal strength .32. Lips #613b36 .49/.20, tongue #73383a .44/.24, dark recess #371f24 .69/0. Teeth use the shared tooth shader, gloss .8. No new skin texture.

## Verification

The full project ran 4,695 M0 checks, 300 editor pass checks, 45 web validator files and 20 nest edit checks with zero failures. The standalone studio target reported 909/0 but skipped three sections due to missing TestIsolation and CporeWorld. A temporary copy in the same tests directory with only the parts.json resource path redirected to res://studio/data/parts.json ran under the full project and passed 944/0. Removed that copy. Godot logged resource leaks at exit.

## Reproduction

Use the existing project imports and extension. The saved baseline is the PART-1 export from 4c13e519. To recreate it, run part_proof.gd at that revision with arguments `all blender <out>`, save parts.json as baseline.json, and run `fauces baseline <out>` there for the old views. The normal atlas and measurements are already versioned. Rebuild them only if needed with the same Blender command as the board, substituting papio.py.

```sh
export LIBGL_ALWAYS_SOFTWARE=1
out="$PWD/build/parts-review"
parts_godot() {
    timeout 240 nice -n 10 godot --headless --audio-driver Dummy --rendering-driver opengl3 --path godot "$@"
}
for tool in fauces_proof part_proof part_context; do
    parts_godot --check-only --script "res://creature/tools/$tool.gd"
done
parts_godot --script res://creature/tools/fauces_proof.gd -- "$out"
parts_godot --script res://creature/tools/part_proof.gd -- fauces after "$out"
for q in low medium high; do
    mkdir -p "$out/$q"
    parts_godot --fixed-fps 60 --script res://creature/tools/part_context.gd -- fauces "$out/$q" "--genome=$out/fauces.json" "--tier=$q"
done
timeout 240 nice -n 10 blender -noaudio -b --factory-startup -t 4 --python-exit-code 1 --python tools/blender-mcp/fauces_board.py -- "$out"
```
