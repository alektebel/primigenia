"""Table: measures x (real range per animal type, ours now). python3 -I tools/eval/jaw_table.py MEASURED.json OURS.json [OUT.md]
Real ranges come from jaw-measured.json only (min-max over the specimens of the type; a type with one specimen shows its value)."""
import sys, json
meas = json.load(open(sys.argv[1]))["specimens"]
ours = json.load(open(sys.argv[2]))["items"]
KEYS = [("depth_mid_over_length", "body depth at mid-length / length"), ("depth_chin_over_mid", "chin depth / mid depth (taper)"), ("ramus_height_over_length", "ramus height / length"),
        ("ramus_width_over_length", "ramus width / length"), ("ramus_angle_deg", "ramus angle (deg)"), ("coronoid_above_row_over_length", "coronoid above tooth row / length"),
        ("condyle_above_row_over_length", "condyle above tooth row / length"), ("condyle_u", "condyle position (0 chin, 1 back)"), ("body_fraction", "tooth-bearing body / length"),
        ("rami_span_over_length", "span between the rami / length"), ("v_angle_deg", "V angle from below (deg)"), ("rami_together_over_length", "rami close together / length")]
TYPE = {"starter": "carnivore", "wolf": "carnivore", "cat": "carnivore", "bear": "carnivore", "boar": "herbivore", "horse": "herbivore", "rodent": "herbivore", "croc": "reptile"}
rng = {}
for t in ("carnivore", "herbivore", "reptile"):
    sp = [m for m in meas if m["type"] == t and "numbers" in m]
    for k, _ in KEYS:
        v = [m["numbers"][k] for m in sp if m["numbers"].get(k) is not None]
        rng[(t, k)] = (min(v), max(v)) if v else None
nat = {i["look"]: i["numbers"] for i in ours if i["cfg"] == "natural" and i["tier"] == "high"}
lines = ["| measure | carnivore (hyena) | herbivore (horse) | reptile (T. rex) | " + " | ".join(nat) + " |", "|---|---|---|---|" + "---|" * len(nat)]
for k, name in KEYS:
    row = [name]
    for t in ("carnivore", "herbivore", "reptile"):
        r = rng[(t, k)]
        row.append("%g - %g" % r if r else "-")
    for look, n in nat.items():
        r = rng[(TYPE[look], k)]
        ok = r and (r[0] * .85 - 1e-9 <= n[k] <= r[1] * 1.15 + 1e-9)
        row.append("%g%s" % (n[k], "" if ok else " **x**"))
    lines.append("| " + " | ".join(row) + " |")
out = "\n".join(lines)
print(out)
if len(sys.argv) > 3:
    open(sys.argv[3], "w").write(out + "\n")
