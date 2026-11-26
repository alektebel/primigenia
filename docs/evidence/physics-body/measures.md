# Physics body measures (A163)

Units: slide = max horizontal drag of a planted foot in one stance (cm); pen = max body node sinking into the ground (cm); lag = body root behind the sim target, horizontal (cm, mean / max), lag/L = max lag over body length (limit 0.25); max leg stretch = foot to hip distance over leg length; jitter = RMS of 0.25 s high-pass of head, mid, tail nodes (mm).

## worm (no legs, 14 segments) (L = 2.9 m)

| scene | mode | slide cm | pen cm | lag mean cm | lag max cm | lag/L | jitter mm | max leg stretch % |
|---|---|---|---|---|---|---|---|---|
| walk | today | 0.0 | 0.8 | 1.4 | 2.2 | 0.01 | 49.0 | 0 |
| walk | physics | 0.0 | 0.0 | 1.8 | 2.4 | 0.01 | 35.8 | 0 |
| run | today | 0.0 | 0.8 | 1.4 | 2.2 | 0.01 | 52.9 | 0 |
| run | physics | 0.0 | 0.0 | 2.5 | 2.9 | 0.01 | 37.5 | 0 |
| slope | today | 0.0 | 95.5 | 1.4 | 2.2 | 0.01 | 55.1 | 0 |
| slope | physics | 0.0 | 0.0 | 1.6 | 2.5 | 0.01 | 40.8 | 0 |
| rocks | today | 0.0 | 62.5 | 1.4 | 2.2 | 0.01 | 91.4 | 0 |
| rocks | physics | 0.0 | 0.0 | 1.6 | 2.4 | 0.01 | 66.3 | 0 |
| turn | today | 0.0 | 0.8 | 1.4 | 2.2 | 0.01 | 102.3 | 0 |
| turn | physics | 0.0 | 0.0 | 1.8 | 2.4 | 0.01 | 81.9 | 0 |
| stop | today | 0.0 | 0.8 | 0.6 | 2.2 | 0.01 | 35.3 | 0 |
| stop | physics | 0.0 | 0.0 | 0.7 | 2.4 | 0.01 | 26.9 | 0 |
| hit | today | 0.0 | 0.8 | 1.4 | 2.2 | 0.01 | 110.5 | 0 |
| hit | physics | 0.0 | 0.0 | 2.1 | 7.7 | 0.03 | 99.6 | 0 |
| lunge | today | 0.0 | 0.8 | 0.2 | 2.2 | 0.01 | 257.1 | 0 |
| lunge | physics | 0.0 | 0.0 | 1.9 | 15.9 | 0.05 | 263.8 | 0 |

## octopus (8 arms) (L = 1.0 m)

| scene | mode | slide cm | pen cm | lag mean cm | lag max cm | lag/L | jitter mm | max leg stretch % |
|---|---|---|---|---|---|---|---|---|
| walk | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 3.7 | 94 |
| walk | physics | 0.0 | 0.0 | 0.7 | 0.9 | 0.01 | 9.0 | 91 |
| run | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 11.4 | 90 |
| run | physics | 0.0 | 0.0 | 1.4 | 1.6 | 0.02 | 16.8 | 93 |
| slope | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 6.6 | 94 |
| slope | physics | 0.0 | 0.0 | 0.5 | 1.5 | 0.02 | 10.1 | 91 |
| rocks | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 25.0 | 94 |
| rocks | physics | 0.0 | 0.0 | 1.1 | 4.6 | 0.05 | 27.0 | 91 |
| turn | today | 1.3 | 0.0 | 0.0 | 0.0 | 0.00 | 13.7 | 97 |
| turn | physics | 0.0 | 0.0 | 0.7 | 1.0 | 0.01 | 17.9 | 91 |
| stop | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 8.1 | 94 |
| stop | physics | 0.0 | 0.0 | 0.6 | 2.1 | 0.02 | 13.5 | 91 |
| hit | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 33.2 | 94 |
| hit | physics | 0.0 | 0.0 | 1.3 | 10.6 | 0.11 | 40.7 | 91 |
| lunge | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 88.2 | 86 |
| lunge | physics | 0.0 | 0.0 | 2.7 | 20.3 | 0.20 | 109.8 | 97 |

## hexapod (6 legs, tripod gait) (L = 0.9 m)

| scene | mode | slide cm | pen cm | lag mean cm | lag max cm | lag/L | jitter mm | max leg stretch % |
|---|---|---|---|---|---|---|---|---|
| walk | today | 0.2 | 0.0 | 0.0 | 0.0 | 0.00 | 5.2 | 97 |
| walk | physics | 0.0 | 0.0 | 0.2 | 0.4 | 0.00 | 7.0 | 87 |
| run | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 16.4 | 94 |
| run | physics | 0.0 | 0.0 | 0.6 | 1.9 | 0.02 | 19.1 | 97 |
| slope | today | 0.2 | 0.0 | 0.0 | 0.0 | 0.00 | 8.4 | 97 |
| slope | physics | 0.0 | 0.0 | 0.6 | 2.6 | 0.03 | 10.4 | 87 |
| rocks | today | 0.2 | 0.0 | 0.0 | 0.0 | 0.00 | 21.4 | 97 |
| rocks | physics | 0.0 | 0.0 | 1.0 | 4.3 | 0.05 | 25.3 | 87 |
| turn | today | 0.2 | 0.0 | 0.0 | 0.0 | 0.00 | 17.7 | 97 |
| turn | physics | 0.0 | 0.0 | 0.3 | 1.7 | 0.02 | 21.0 | 88 |
| stop | today | 0.2 | 0.0 | 0.0 | 0.0 | 0.00 | 11.6 | 97 |
| stop | physics | 0.0 | 0.0 | 0.3 | 2.7 | 0.03 | 14.1 | 87 |
| hit | today | 0.2 | 0.0 | 0.0 | 0.0 | 0.00 | 30.2 | 97 |
| hit | physics | 0.0 | 0.0 | 0.9 | 10.6 | 0.12 | 38.9 | 97 |
| lunge | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 79.4 | 91 |
| lunge | physics | 0.0 | 0.0 | 2.4 | 16.6 | 0.18 | 101.9 | 97 |

## long-tailed biped (L = 1.4 m)

| scene | mode | slide cm | pen cm | lag mean cm | lag max cm | lag/L | jitter mm | max leg stretch % |
|---|---|---|---|---|---|---|---|---|
| walk | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 6.8 | 96 |
| walk | physics | 0.0 | 0.0 | 0.1 | 0.6 | 0.00 | 9.2 | 83 |
| run | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 25.3 | 92 |
| run | physics | 0.0 | 0.0 | 1.2 | 2.1 | 0.02 | 29.2 | 97 |
| slope | today | 0.0 | 4.9 | 0.0 | 0.0 | 0.00 | 15.7 | 96 |
| slope | physics | 0.0 | 0.0 | 0.7 | 3.7 | 0.03 | 18.0 | 83 |
| rocks | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 67.7 | 96 |
| rocks | physics | 0.0 | 0.0 | 2.3 | 8.6 | 0.06 | 84.5 | 90 |
| turn | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 48.2 | 96 |
| turn | physics | 0.0 | 0.0 | 0.5 | 4.9 | 0.03 | 64.0 | 83 |
| stop | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 15.1 | 96 |
| stop | physics | 0.0 | 0.0 | 0.6 | 2.9 | 0.02 | 19.0 | 83 |
| hit | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 46.8 | 96 |
| hit | physics | 0.0 | 0.0 | 1.4 | 14.9 | 0.11 | 64.3 | 93 |
| lunge | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 123.5 | 88 |
| lunge | physics | 0.0 | 0.0 | 4.0 | 23.9 | 0.17 | 166.9 | 97 |

## tripod oddity (3 legs, neck, sack) (L = 1.0 m)

| scene | mode | slide cm | pen cm | lag mean cm | lag max cm | lag/L | jitter mm | max leg stretch % |
|---|---|---|---|---|---|---|---|---|
| walk | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 4.7 | 85 |
| walk | physics | 0.0 | 0.0 | 0.3 | 0.3 | 0.00 | 6.0 | 91 |
| run | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 13.9 | 82 |
| run | physics | 0.0 | 0.0 | 0.5 | 0.6 | 0.01 | 15.5 | 92 |
| slope | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 9.5 | 86 |
| slope | physics | 0.0 | 0.0 | 0.2 | 0.9 | 0.01 | 11.9 | 91 |
| rocks | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 38.4 | 91 |
| rocks | physics | 0.0 | 0.0 | 0.9 | 4.8 | 0.05 | 51.0 | 91 |
| turn | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 16.4 | 86 |
| turn | physics | 0.0 | 0.0 | 0.4 | 1.2 | 0.01 | 20.1 | 91 |
| stop | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 10.5 | 85 |
| stop | physics | 0.0 | 0.0 | 0.6 | 0.9 | 0.01 | 12.5 | 91 |
| hit | today | 10.0 | 0.0 | 0.0 | 0.0 | 0.00 | 33.4 | 97 |
| hit | physics | 0.0 | 0.0 | 0.9 | 10.8 | 0.11 | 38.9 | 94 |
| lunge | today | 0.0 | 0.0 | 0.0 | 0.0 | 0.00 | 88.2 | 82 |
| lunge | physics | 0.0 | 0.0 | 2.4 | 14.9 | 0.15 | 113.9 | 97 |

