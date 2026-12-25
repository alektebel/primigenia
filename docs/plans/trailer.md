# Trailer (plan)

Owner 2026-12-24: "start the trailer here, storyboard first" (A268). Tracker: test AL-20, decision D-49.

- Storyboard page, private to the owner: https://claude.ai/artifact/1ZzVV38a8L4AhsvDLTdqFs (press Play to see the timing).
- The page is built by `~/Desarrollo/cpore-refs/trailer/make_board.py <out dir>` from the shot list below (a helper for an owner page, not project code). Change a shot there and here together.

## What it must do

Someone who has never seen the game watches it once and keeps three things: you hatch small and something was taken from you; you change your own body and you do not go alone; something far bigger is out there.

- It shows only what the alpha contains, in the alpha's own order.
- It works with the sound off (the site plays its clips muted).
- Pillars it shows: 1 befriend or kill (the song beside the fights), 3 the pack, 6 your body, 4 exploration pulls (the giant seen from far), 5 the look.

## Format (starting values until the owner answers D-49)

| What | Value | Why |
|---|---|---|
| Length | 50 s, 19 shots, 6 beats | A first look; under a minute keeps it whole on the site and the itch page |
| Picture | 1920 × 1080, 30 fps, H.264 yuv420p | Same as the cinematics; 60 fps doubles the render time |
| Words | None until the title. Play shots keep the game's own screen, language `en` | A256; the site is in English; the game's screen shows it is played |
| Sound | Only the game's sounds (`godot/audio/sounds`) and the song's notes; no outside music | "You hear them before you see them" (`docs/VISION.md`); no licence to clear |
| Footage | Every shot rendered off screen by agents (software GL, `--write-movie`, `.claude/skills/cpore-media`) from the merged alpha, after package 8 passes the owner's run | The opening, the fights and the daytime look change before package 8; nothing made before the licence fix goes in; needs no time on the owner's graphics card |

## Shot list

State: C = cinematic, made or being animated; P = play, to film; F = play, after the fight changes (A265).

| # | Start s | Length s | Beat | What happens | Sound | State |
|---|---|---|---|---|---|---|
| 01 | 0.0 | 2.5 | Taken | A nest at first light. Four eggs. | Wind and insects. | C |
| 02 | 2.5 | 2.0 | Taken | A horned snout slides in between them. | A breath. Shell scrapes on shell. | C |
| 03 | 4.5 | 1.5 | Taken | It takes one and runs. | Grass rush. A heartbeat starts. | C |
| 04 | 6.0 | 2.0 | Taken | Your egg cracks from inside. | Three cracks, on the beat. | C |
| 05 | 8.0 | 2.0 | Taken | You stand up. The thief is still in sight. | Your first call. | C |
| 06 | 10.0 | 2.5 | Run it down | You and your siblings chase it through the grass and across the stream. | Footfalls turn into the drum. | P |
| 07 | 12.5 | 3.5 | Run it down | It turns and lunges. You sidestep, bite, and the egg is yours again. | A hiss, a miss, your bite. The drum stops. | F (A265.1) |
| 08 | 16.0 | 2.5 | Sing | A Rondo lifts its head. You sing its call back. | Its three notes, then yours. | P |
| 09 | 18.5 | 2.0 | Sing | Nose to nose. | Both voices together. | C |
| 10 | 20.5 | 1.5 | Sing | It walks with your pack now. | The tune carries on over the steps. | P |
| 11 | 22.0 | 4.0 | Together | The raiders' mound. Everyone you brought bites with you until it breaks. | The drum comes back, a bite on every beat. | F (A265.2) |
| 12 | 26.0 | 4.0 | Change | The creator. You drag spines onto your back, turn the body and press Evolve. | Clicks in time. The tune holds one chord. | P |
| 13 | 30.0 | 2.0 | Change | An egg closes round you. Spines push through the shell. | A muffled heartbeat. | C |
| 14 | 32.0 | 2.0 | Change | You hatch again and call. Your siblings change with you (A263). | A deeper call than before. | C |
| 15 | 34.0 | 2.5 | Change | A raider bites you and recoils from the spines. The pack finishes it. | The drum at full. A yelp. | F (A265.4) |
| 16 | 36.5 | 3.0 | The pass | Far off between the cliffs, something grey moves. | Everything drops to a low rumble. | C |
| 17 | 39.5 | 3.0 | The pass | Up close, a foot comes down beside your rock. | One footfall. Pebbles. | C |
| 18 | 42.5 | 4.0 | The pass | Its head turns and finds you. | A breath. Then nothing. | C |
| 19 | 46.5 | 3.5 | The pass | Black on the next footfall. The name, and "alpha" under it. | The three notes, once. | P (name and icon: A266.7) |

The rhythm: slow (the theft), quick cuts (chase and fight), a breath (the song), a hit (the mound), the longest held shot of the middle (the creator), quick again (the new body in a fight), then slow and low to the end.

## How each kind of shot is made

- **Cinematic shots** (01 to 05, 09, 13, 14, 16 to 18): the game's own cinematics rendered again at 1080p and cut to these lengths. The trailer never asks for a cinematic to change, only to be trimmed.
- **Play shots** (06, 08, 10, 12): a scripted run with the test harness's input, a follow camera, the real screen. The creator shot uses the creator bot's hand with the pointer visible.
- **Fight shots** (07, 11, 15): after the combat pass, which changes all three fights.
- **Title** (19): the name and icon that `ui/alpha-shell` produces.

## The filming tool (brief `docs/briefs/trailer-rig.md`, to write when a slot frees)

A shot-list file (id, start state, script, camera, length) gives one clip per shot through `--write-movie`, then `ffmpeg` joins them with hard cuts and lays the sound. One command redoes one shot; a fixed seed and fixed frame rate make a redone shot match the rest. First test on two shots that will not change: 01 and 18.

Cost, measured by the cinematics agent on 2026-12-24 with the machine overloaded: one finished frame took 35 to 50 s, so 1,500 frames would take 15 to 21 hours. Film on a quiet machine (the night after package 8).

## Order of work

1. The owner answers D-49: the cut, no captions, sound from the game, filmed off screen after package 8.
2. The rig, when an agent slot frees and the alpha's own queue allows (combat pass, creator shape limits and the sound page come first).
3. Rough cut at 720p with a first sound sketch, for the owner.
4. Final cut at 1080p, for the owner. Putting it on the site or the itch page needs the owner's word each time.

## Open after D-49

- The closing image is not chosen yet. If the owner picks the one where the camera rises over the pass and shows the island (cinematics agent's option A), the trailer could end on it instead of on black: ask then. It shows land the alpha does not let you reach.
- A vertical cut for phones only if the owner asks.

## Second storyboard (2026-12-25)

The owner asked the cinematics agent whether the trailer could be cooler; the first cut retells the alpha in order and reads flat. Second version, for the owner to compare (D-49): https://claude.ai/artifact/2jx6MA68ee1HAGYuqTT8J6, built by `~/Desarrollo/cpore-refs/trailer/make_board2.py`. Still 50 s, now 25 shots. If the owner picks it, it replaces the shot list above.

What changes:
1. It opens on black with one enormous footstep and a trembling nest, so the giant is felt 40 s before it is seen.
2. The chase and the three fights are filmed with low cameras and no game screen. The song and the creator keep the real screen, so it still reads as a game.
3. One rhythm: heartbeat, footfalls, drums, bites on the beat, then silence when the giant turns its head. Still only the game's own sounds.
4. Evolving is the high point: four quick cuts of the same pose with a different body.
5. It ends on the closing film's island shot (cinematics option A), then the name. That shows land the alpha does not reach; the owner decides.

Extra cost over the first cut: new cameras for three fights and four extra bodies for the evolving cuts.

**Adopted by the owner on 2026-12-25 (A269): this second cut is the plan of record; the first shot list above is kept for history only.** Sound: only the game's own, no composed music. State letters as above (C cinematic, P to film, F to film after the fight changes).

| # | Start s | Length s | Beat | What happens | Sound | State |
|---|---|---|---|---|---|---|
| 01 | 0 | 2.0 | Something walks | Black. One enormous footstep. | A single deep thud. Silence. | P |
| 02 | 2 | 2.0 | Something walks | A nest trembles. The eggs rock, pebbles jump. | Shells tick against each other. | C |
| 03 | 4 | 2.0 | Taken | A horned snout slides in between the eggs. | A breath. A heartbeat starts. | C |
| 04 | 6 | 1.5 | Taken | It takes one and runs. | Grass rush. | C |
| 05 | 7.5 | 1.5 | Taken | Your egg cracks from inside. | Three cracks, on the heartbeat. | C |
| 06 | 9 | 1.5 | Taken | You stand up. The thief is still in sight. | Your first call. | C |
| 07 | 10.5 | 2.5 | Run it down | Low through the grass beside the pack at full run, across the stream. | The heartbeat becomes footfalls. | P |
| 08 | 13 | 2.0 | Run it down | It turns and lunges. You sidestep and bite. | A hiss, a miss, your bite, on the beat. | F |
| 09 | 15 | 2.0 | Run it down | The raiders' mound, from below. The whole pack bites until it bursts. | Footfalls become drums. A bite on every beat. | F |
| 10 | 17 | 3.0 | Sing | A Rondo lifts its head. You sing its call back, key by key. | The drums stop. Its three notes, then yours. | P |
| 11 | 20 | 2.0 | Sing | Nose to nose. | Both voices together. | C |
| 12 | 22 | 3.0 | Change | The creator, real screen. A hand drags spines onto your back. | The drums return, quiet. Clicks in time. | P |
| 13 | 25 | 0.75 | Change | Same pose, a new body. | Beat. | P |
| 14 | 25.75 | 0.75 | Change | Another. | Beat. | P |
| 15 | 26.5 | 0.75 | Change | Another. | Beat. | P |
| 16 | 27.25 | 0.75 | Change | Another, faster. | Beat. | P |
| 17 | 28 | 1.5 | Change | An egg closes round you. Spines push through the shell. | One held note. | C |
| 18 | 29.5 | 1.5 | Change | You hatch again and call. | A deeper call than before. | C |
| 19 | 31 | 2.0 | Change | A raider bites you and is thrown back by the spines. | Drums at full. A yelp. | F |
| 20 | 33 | 3.0 | The pass | Far off between the cliffs, something grey moves. | Everything drops to a low rumble. | C |
| 21 | 36 | 3.0 | The pass | The footstep again, now beside your rock. | The thud from the first second. | C |
| 22 | 39 | 3.5 | The pass | Its head turns and finds you. | A breath. | C |
| 23 | 42.5 | 1.0 | The pass | Black. | Total silence. | P |
| 24 | 43.5 | 4.0 | The pass | The camera rises over the pass. The whole island, and something moving through the sand. | The three notes, far away, answered by something else. | C |
| 25 | 47.5 | 2.5 | The pass | The name. | One last footstep. | P |

## Third storyboard, music and the story (2026-12-25, A273 and A274)

The owner did not accept the second storyboard as it stood ("this is the old story board still, giants face is not the current and you have not updated trees or art to suit the ones we have downloaded") and accepted the third: "yeah now the storyboard is much cooler". **The third storyboard is the plan of record**: 50 s, 26 shots, seven beats, shot in the real valley with the approved giant and the downloaded trees and crag. Page at the owner's machine: `http://127.0.0.1:8765/cinematics/build/trailer-3/index.html`; sheet `docs/evidence/cinematics/trailer-3.jpg` on `ui/cinematics`; built by `~/Desarrollo/cpore-refs/trailer/make_board3.py`. The second cut's table above is kept for history.

Changed by the owner the same day (A274):
1. **Music and sound**, epic. This replaces "only the game's own sounds, no composed music" (A269.2). The owner picks the music by ear from candidates; ours is grown from the game's befriending notes; outside music only under CC0 or CC BY and only if the owner allows the download (D-59).
2. **The story:** the ones who took the egg are too strong for you alone; you need friends; you befriend another creature; together you beat them. The cut gets a beat of failing alone at the mound, and the mound is shown twice from the same camera, lost alone and won together.

Next step: an animatic (the stills cut to time, with sound and two or three music versions): brief `docs/briefs/trailer-animatic.md`.

Still true: the film itself is shot only from what the game ships (AL-20: "everything in it is in the alpha they then play"). The downloaded trees, crag and rocks are in the storyboard only until the owner answers D-57; the filming tool waits for that and for package 8.
