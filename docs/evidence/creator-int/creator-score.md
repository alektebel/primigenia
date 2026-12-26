# creator score 31f9df64: 64/64 (100%)

groups: framing 21/21, hud 7/7, camera 15/15, stage 7/7, handles 3/3, timing 5/5, events 6/6
absent events: none
gates: studio pass, ui fail, first_quest pass
frame ms (software GL, whole replay incl. capture passes): median 67.37, p95 298.02

| check | group | value | target | pass | note |
|---|---|---|---|---|---|
| start.height_frac | framing | 0.626 | 0.607 | yes |  |
| start.cx | framing | 0.58 | 0.589 | yes |  |
| start.cy | framing | 0.47 | 0.429 | yes |  |
| start.ui_coverage | hud | 0.109 | <=0.15 (ref 0.13) | yes |  |
| start.elev_deg | camera | 12.0 | 12 | yes |  |
| start.facing_deg | camera | 133.8 | 130 | yes |  |
| start.clutter | stage | False | False | yes |  |
| spine_hover.height_frac | framing | 0.617 | 0.607 | yes |  |
| spine_hover.cx | framing | 0.581 | 0.588 | yes |  |
| spine_hover.cy | framing | 0.475 | 0.419 | yes |  |
| spine_hover.ui_coverage | hud | 0.11 | <=0.15 (ref 0.13) | yes |  |
| spine_hover.elev_deg | camera | 12.0 | 12 | yes |  |
| spine_hover.facing_deg | camera | 133.8 | 130 | yes |  |
| spine_hover.clutter | stage | False | False | yes |  |
| spine_hover.spheres | handles | 78 | >=3 (ref 4) | yes |  |
| part_picked.height_frac | framing | 0.617 | 0.621 | yes |  |
| part_picked.cx | framing | 0.581 | 0.588 | yes |  |
| part_picked.cy | framing | 0.475 | 0.424 | yes |  |
| part_picked.ui_coverage | hud | 0.109 | <=0.15 (ref 0.13) | yes |  |
| part_picked.elev_deg | camera | 12.0 | 12 | yes |  |
| part_picked.facing_deg | camera | 133.8 | 130 | yes |  |
| part_picked.clutter | stage | False | False | yes |  |
| part_dropped.height_frac | framing | 0.621 | 0.621 | yes |  |
| part_dropped.cx | framing | 0.581 | 0.588 | yes |  |
| part_dropped.cy | framing | 0.473 | 0.424 | yes |  |
| part_dropped.ui_coverage | hud | 0.113 | <=0.15 (ref 0.13) | yes |  |
| part_dropped.elev_deg | camera | 12.0 | 12 | yes |  |
| part_dropped.facing_deg | camera | 133.8 | 130 | yes |  |
| part_dropped.clutter | stage | False | False | yes |  |
| spine_drag.height_frac | framing | 0.632 | 0.607 | yes |  |
| spine_drag.cx | framing | 0.598 | 0.588 | yes |  |
| spine_drag.cy | framing | 0.46 | 0.415 | yes |  |
| spine_drag.ui_coverage | hud | 0.11 | <=0.15 (ref 0.13) | yes |  |
| spine_drag.elev_deg | camera | 12.0 | 12 | yes |  |
| spine_drag.facing_deg | camera | 133.8 | 130 | yes |  |
| spine_drag.clutter | stage | False | False | yes |  |
| spine_drag.spheres | handles | 78 | >=2 (ref 3) | yes |  |
| part_rotate.height_frac | framing | 0.662 | 0.616 | yes |  |
| part_rotate.cx | framing | 0.585 | 0.59 | yes |  |
| part_rotate.cy | framing | 0.442 | 0.43 | yes |  |
| part_rotate.ui_coverage | hud | 0.112 | <=0.15 (ref 0.13) | yes |  |
| part_rotate.elev_deg | camera | 12.0 | 15 | yes |  |
| part_rotate.facing_deg | camera | 133.8 | 130 | yes |  |
| part_rotate.clutter | stage | False | False | yes |  |
| part_rotate.part_ring | handles | True | True | yes |  |
| final.height_frac | framing | 0.653 | 0.626 | yes | ours at the start: the camera holds (A260.11); the reference backs off to 0.497 |
| final.camera_dist | camera | 9.85 | 9.85 | yes | metres; nothing in the replay turns the wheel over the floor |
| final.cx | framing | 0.586 | 0.577 | yes |  |
| final.cy | framing | 0.444 | 0.367 | yes |  |
| final.ui_coverage | hud | 0.142 | <=0.15 (ref 0.13) | yes |  |
| final.elev_deg | camera | 12.0 | 13 | yes |  |
| final.facing_deg | camera | 133.8 | 140 | yes |  |
| final.clutter | stage | False | False | yes |  |
| drop_to_puff_s | timing | 0.0 | 0.0 | yes |  |
| cost_popup_delay_s | timing | 0.267 | 0.29 | yes |  |
| cost_popup_life_s | timing | 0.433 | 0.455 | yes |  |
| head_react_delay_s | timing | 0.3 | 0.33 | yes |  |
| handle_fade_in_s | timing | 0.12 | 0.04 | yes |  |
| event.part_placed | events | True | True | yes |  |
| event.puff_spawned | events | True | True | yes |  |
| event.cost_popup_shown | events | True | True | yes |  |
| event.cost_popup_hidden | events | True | True | yes |  |
| event.head_target_changed | events | True | True | yes |  |
| event.handle_shown | events | True | True | yes |  |
| gate.studio | gates | pass | pass | yes | gate, not part of the score |
| gate.ui | gates | fail | pass | NO | gate, not part of the score |
| gate.first_quest | gates | pass | pass | yes | gate, not part of the score |
