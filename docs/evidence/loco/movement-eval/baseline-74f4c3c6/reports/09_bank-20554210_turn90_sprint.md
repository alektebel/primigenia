# bank:20554210 on turn90_sprint

8 legs; neck, heavy_head, arms

510 frames at 30 fps (17.0 s), plausibility 0.35, broken checks 8.

Replay: `godot --path godot -- --zoo-case=bank-20554210:turn90_sprint`  (keys: Space pause, `.` `,` step, 1-4 slow motion, N / B next / previous fault, O overlay, L loop)

| check | broken | first frame | frames | worst | worst at frame | leg or part | runs of frames (from-to) |
|---|---|---|---|---|---|---|---|
| foot_under | yes | 2 | 175 | 0.894 | 102 | L1 | 2-4, 6-6, 8-8, 11-12, 14-14, 20-22, 26-26, 31-32, 38-38, 40-40, 42-45, 52-52 |
| foot_float | yes | 0 | 341 | 0.839 | 445 | R3 | 0-7, 9-16, 18-19, 22-23, 25-26, 29-31, 35-37, 39-41, 43-43, 45-46, 51-57, 60-61 |
| foot_slide | yes | 4 | 188 | 75.979 | 89 | L1 | 4-4, 6-7, 9-10, 12-12, 14-15, 19-20, 25-25, 28-28, 31-31, 33-33, 36-36, 39-39 |
| knee_flip | yes | 20 | 56 | 1.0 | 20 | L2 | 20-20, 31-31, 37-37, 42-43, 54-55, 77-77, 83-84, 87-87, 93-93, 102-102, 107-108, 113-114 |
| overstretch | yes | 3 | 88 | 1.068 | 184 | R1 | 3-3, 5-5, 11-11, 19-19, 26-26, 40-40, 43-43, 46-46, 52-52, 54-55, 61-61, 66-66 |
| legs_cross | yes | 131 | 27 | 0.352 | 315 | L0 | 131-132, 307-331 |
| leg_in_body | yes | 0 | 101 | 0.081 | 37 | R3 | 0-0, 2-2, 5-8, 11-11, 14-18, 20-23, 26-26, 29-29, 31-32, 37-37, 42-44, 57-57 |
| accel_spike | yes | 10 | 46 | 1300.495 | 460 | body | 10-10, 26-26, 37-37, 51-54, 93-93, 101-102, 113-113, 116-116, 132-133, 138-139, 183-183, 188-188 |
