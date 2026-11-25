# Brief: body parts, round 2 (A111)
1. Creator handles and vertebrae: level 40 % is the default (F10 option stays). Update test_radial/mesh_hashes tooling accordingly; the hash guard keeps comparing at today.
2. Redo the knee: knees read as balls. HIP_BULGE_MAX stays 1.6 for every level: remove HIP_BULGE_MAX_EASED and any other loosening of creature_fit.gd in this branch except counting only vertices outside the skin, and only if you show the old
   counting was wrong (one picture, one number); all 14 bodies must pass at 1.6.
   Shape: the thigh tapers into the knee, patella as a slight bump in front, calf starts full behind and tapers; no sphere wider than both neighbours by more than about 8 %; tendon mode must not thin the shank at the joint. Real basis: cursorial mammals/birds (ankle and knee of ostrich, cheetah).
   Wherever legs bend (0 to 150 degrees): no gap, no crease spike, volume kept; elbows of forelegs too; ankles by the same rule.
3. Shoulder: round 1 only softened the lump: the root should blend into the flank over about one limb width; front and hind.
4. 72aad0: keep pfade; it is accepted.
Evidence: close crops at rest, stride extremes, deep fold, dig pose, game camera, Starter B + 4 bodies, before/round 1/round 2; walk and run frames from the zoo (round 1 had none). Triangles and build ms before/after.
Suites: creature (incl. part-fit at 1.6), studio, godot-test, play-test, loco, devtools, loco scorecard (0 regressed). godot-studio-ix-test hangs on main as well: find why in at most 30 minutes and report; fix only if it is the test.
