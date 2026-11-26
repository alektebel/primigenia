# Cost per creature per frame (A163)

GDScript on one CPU thread (debug extension, headless), ms per creature per 60 Hz step incl. limb IK; mean of 300 frames per creature. Flat = walk scene, rocks = analytic rock field (heightfield query is costlier than the game's grid sample).

| body | terrain | mode | 1 | 10 | 30 |
|---|---|---|---|---|---|
| worm | flat | today | 0.007 | 0.007 | 0.007 |
| worm | flat | physics | 0.028 | 0.028 | 0.029 |
| worm | rocks | today | 0.013 | 0.007 | 0.008 |
| worm | rocks | physics | 0.165 | 0.191 | 0.175 |
| octopus | flat | today | 0.028 | 0.025 | 0.034 |
| octopus | flat | physics | 0.042 | 0.040 | 0.056 |
| octopus | rocks | today | 0.124 | 0.137 | 0.137 |
| octopus | rocks | physics | 0.123 | 0.145 | 0.136 |
| hexapod | flat | today | 0.017 | 0.018 | 0.018 |
| hexapod | flat | physics | 0.022 | 0.034 | 0.025 |
| hexapod | rocks | today | 0.108 | 0.080 | 0.093 |
| hexapod | rocks | physics | 0.138 | 0.160 | 0.153 |
| biped | flat | today | 0.014 | 0.016 | 0.011 |
| biped | flat | physics | 0.021 | 0.024 | 0.033 |
| biped | rocks | today | 0.047 | 0.049 | 0.049 |
| biped | rocks | physics | 0.124 | 0.162 | 0.164 |
| tripod | flat | today | 0.025 | 0.020 | 0.015 |
| tripod | flat | physics | 0.028 | 0.018 | 0.029 |
| tripod | rocks | today | 0.064 | 0.059 | 0.038 |
| tripod | rocks | physics | 0.119 | 0.115 | 0.085 |
