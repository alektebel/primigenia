# Cinematics for the web page: finished (2026-12-24)

All files are in `build/web/` (git-ignored), 1280x576 (black bars cropped), 30 fps: `egg.mp4`, `egg-loop.mp4` (no sound track), `giant.mp4`, `evolve.mp4` and a poster each. Every source frame of the final cuts was looked at.

| Fault | Cause | Fix |
|---|---|---|
| Dark tear above the giant's eye | Not the eye: the front of the ear's root. When the ear turns, the skirt under the skin comes out; it carried the head's normals, almost flat to its faces, so the bump shader made noise of it | `godot/creature/oreja.gd` (`NEAR`, the giant only): the skirt keeps its own normals and the root flares less |
| Skin through the mouth in Garfio's bite | The jaws opened all the way while the head was still up | `godot/game/stage/cine/cine_acts.gd` (`snatch`): .66 first, .95 as the head tips down |

To make a clip again: `T=-w SIZE=1280x720 bash build/films.sh 1 <id>`, `python3 build/lids.py <id>`, `bash build/websheets.sh <id> <first> <last>`, then `bash build/webenc.sh <id> <first> <last> <poster> <crf>` with egg `10 218 134 25`, giant `9 374 160 27`, evolve `9 201 116 25`.

Everything below is the older handoff, kept for its commands. Its to-do lists are done.

# Cinematics for the web page: handoff (2026-12-24, second stop)

## Read this first: scope added after the first stop
Owner: "update the videos on the diegoatencia.dev/primigenia pls", then "just make the handoff now for everything, and turn them off". In order:
1. Render evolving at 1280x720, trim, encode, poster.
2. Check every frame of `giant.mp4` and `evolve.mp4`.
3. Crop the baked black bars off all three clips and their posters, one size for all. The picture is 1280x576 at y 72. In `build/webenc.sh`: start the filter of the first ffmpeg line with `crop=1280:576:0:72,` and give the poster line `-crop 1280x576+0+72 +repage`. Then run it again for egg and giant (their frames are on disk). `egg-loop.mp4` is cropped already.
4. About 45 minutes in total on two faults, at the cause, then render that clip again: the dark tear above the giant's near eye once its head has turned, and the inside of Garfio's lower jaw for about 0.3 s in the bite. If not found in that time, do not hold the delivery: an honest trim, re-timing or another angle is acceptable for the tear. Say exactly what was done. No other change to the cinematics; code fixes are committed on `ui/cinematics`.
5. The page agent puts the clips on `/home/diego/Desarrollo/alektebel.github.io-primigenia`: the new egg theft on top, plus giant and evolving, labelled work in progress. The planner checks and publishes.

### How far this got since resuming
- Checked that the build copy, frames, tracks and `build/web/` are intact and that a render starts.
- Evolving: stopped after 36 frames, partial frames deleted. **Start it again from zero.**
- Giant: sheets with every frame are made (`build/cine/web-giant/00.jpg` to `13.jpg`) but **nobody has looked at them**.
- Crop: not done. `egg.mp4`, `giant.mp4` and both posters still have the bars.
- Tear: only enlarged (source frame 275). It is a narrow hard-edged strip from the upper rim of the eye up to the crown, with a striped, saw-toothed inside: it looks like two skins crossing or a face seen from behind. A guess, not tested: the eye's orbit skirt (`eye_looks.gd` `orbit`) against the head skin or the root of the `laid` ear (`oreja.gd`). Already ruled out: the sun's shadow map and the lid's skirt (tucking it in did not help). `build/head.sh` makes stills of a head from any side in under 3 minutes (`body=`, `yaws=`, `lids=`, `eyes=0`; see `cine_head.gd`): quicker than the film.
- Jaw interior: not looked into. Source frames 101 to 107 of `build/cine/f-egg-1-w`.

The rest of this page is from the first stop and still holds, except where the list above says otherwise.

## The task
Owner: "these are cool now! save the work", then "can you upload teh latest cinematics to the page?" (the public web page). The old clips are 640x360, too small.

- Render egg theft, giant and evolving exactly as they are at `c1f648da`: 1280x720, 30 fps, with their sound. No code changes to the cinematics.
- Software GL, xvfb, `--audio-driver Dummy`, isolated user data, `timeout`, `nice`, one render at a time; kill only recorded pids, never pkill.
- No gameplay UI, no black or wrong first or last frames; clean cut in and out.
- H.264 yuv420p, `+faststart`, AAC, about 1.5 to 3 MB each. A poster JPG each (egg: jaws on the egg; giant: the tilt-up or the look; evolving: the body rising from the shell).
- A muted loop of 6 to 8 s of the egg theft, no audio track.
- Everything into `build/web/`: `egg.mp4`, `giant.mp4`, `evolve.mp4`, `egg-loop.mp4`, `*-poster.jpg`.
- Check every frame of the 720p results; fix only render or trim matters, list the rest. If 720p takes over about 40 minutes a clip, use 960x540 and say so (not needed so far).
- Reply short: files, sizes, durations, what a viewer will notice.

## State
| Clip | Render | File in `build/web/` | Frames checked |
|---|---|---|---|
| egg | done, 239 frames | `egg.mp4` 2.6 MB, 6.97 s; `egg-loop.mp4` 1.8 MB, 6.97 s, 1280x576, no audio; poster frame 134 | all (source frames 9 to 218) |
| giant | done, 395 frames | `giant.mp4` 2.7 MB, 12.2 s; poster frame 160 | **no**: 9 sample frames only |
| evolve | **not started** | none | no |

The source frames are in `build/cine/f-egg-1-w` and `f-giant-1-w`; no need to render those two again. The encoded files were probed for size and length, not played. Nobody has heard the sound.

The film keeps the black bars of the cinematic (picture 1280x576 inside 720). The loop has them cropped off. The loop goes back to its start with a hard cut.

## Seen so far
- Egg: no UI, specks or wrong frames. For about 0.3 s as the mouth comes down (frames 101 to 107) the inside of the lower jaw shows skin; a thin line of nest straw lies on the lower edge at frames 177 to 186; the parent's legs are crossed and still while it calls.
- Giant, in the samples: the dark tear above the near eye is plainly visible at 720p once the head has turned; a few bright specks on the near foreleg in the tilt-up (frame 160); dark slits along the jaw's edge in the view from above (frame 305); the far leg is down before the near hoof lands.

## Time
Between 2 and 2.5 s a frame plus about half a minute of loading: egg 8 min, giant 13 min. Evolving (223 frames) should take about 8 min. Encoding: seconds.

## Next steps
1. Render evolving: `cd /home/diego/Desarrollo/cpore-wt/cinematics && T=-w SIZE=1280x720 bash build/films.sh 1 evolve > build/cine/web-evolve.log 2>&1` in the background; it ends with FILMSDONE. The pid is in `build/pids/film`.
2. `python3 build/lids.py evolve` prints the first and last frame without eyelids. (Giant: 8 and 374, of which 9 to 374 are used. Egg: 10 to 218.)
3. `bash build/websheets.sh giant 9 374` and the same for evolve: every frame, 28 to a sheet, in `build/cine/web-<id>/`. Look at all of them.
4. `bash build/webenc.sh evolve <first> <last> <poster frame> 25`. If it is over 3 MB raise the last number (the giant needed 27). At 30 fps the body rises at about frame 100 to 115 of the 360p film; choose the poster there.
   The others were made with `bash build/webenc.sh egg 10 218 134 25` and `bash build/webenc.sh giant 9 374 160 27`.
5. The page agent puts the files on the site work tree `/home/diego/Desarrollo/alektebel.github.io-primigenia`: the new egg clip replaces the old one at the top, giant and evolving are added, labelled work in progress. The planner checks and publishes.

The code must stay as at `c1f648da`; this commit adds only this document.

## The scripts
They live in `build/` (ignored by git, but on disk). The sound comes from `build/parts-review/cinematicas/<id>.wav`, made by `tools/media/cine_cues.py build/cine/play1.log <dir>`; the inputs come from `build/cine/log1.bin`.

`build/films.sh`
```bash
#!/bin/bash
# films.sh <seed> ids...: rough clips (640x360, 30 pictures a second). SHOTS=1,2 only those; EVERY=2
W=/home/diego/Desarrollo/cpore-wt/cinematics; cd $W; s=$1; shift; mkdir -p build/cine/rough; E=${EVERY:-2}; R=$((60/E)); T=${T:--r}
for id in "$@"; do
 F=$W/build/cine/f-$id-$s$T; FPS=60 TAG=$T EXTRA="size=${SIZE:-640x360} ${SHOTS:+shots=$SHOTS}" build/film.sh $s $id every=$E
 ffmpeg -v error -y -framerate $R -pattern_type glob -i "$F/*.jpg" -c:v libx264 -crf 22 -pix_fmt yuv420p build/cine/rough/$id$T.mp4
 k=$(ls $F | wc -l); N=${N:-$((R/5))}; m=$(( (k+N-1)/N )); ffmpeg -v error -y -framerate $R -pattern_type glob -i "$F/*.jpg" -vf "select='not(mod(n,$N))',scale=${TW:-380}:-1,tile=${COLS:-5}x$(( (m+${COLS:-5}-1)/${COLS:-5} ))" -fps_mode vfr -frames:v 1 -q:v 3 build/cine/rough/$id$T.jpg
done; echo FILMSDONE
```

`build/film.sh`
```bash
#!/bin/bash
# film.sh <seed> <id>: frames, clip and sheet of one cinematic (software GL)
W=/home/diego/Desarrollo/cpore-wt/cinematics; cd $W; export XDG_DATA_HOME=$W/build/cine-user XDG_CONFIG_HOME=$W/build/cine-user CPORE_TEST=1 LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=8
case "$3" in every=5) RATE=5;; esac
s=$1; id=$2; F=$W/build/cine/f-$id-$s$TAG; rm -rf $F; mkdir -p $F
timeout 3000 nice -n 10 xvfb-run -a -s "-screen 0 1280x720x24" build/guard/godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps ${FPS:-24} --resolution 1280x720 --path godot --script res://game/tests/cine_test.gd -- seed=$s mode=film log=$W/build/cine/log$s.bin only=$id frames=$F ${3:-} ${EXTRA:-} > build/cine/film-$id-$s$TAG.log 2>&1 &
p=$!; echo $p > build/pids/film; wait $p; echo "exit $?"; rm -f build/pids/film
grep -a "SCRIPT ERROR\|FAIL" build/cine/film-$id-$s$TAG.log | head
n=$(ls $F | wc -l); echo "$n frames"
ffmpeg -v error -y -framerate ${RATE:-24} -pattern_type glob -i "$F/*.jpg" -c:v libx264 -crf 24 -pix_fmt yuv420p build/cine/$id-$s$TAG.mp4
ffmpeg -v error -y -framerate ${RATE:-24} -pattern_type glob -i "$F/*.jpg" -vf "select='not(mod(n,$(( (n+11)/12 ))))',scale=640:-1,tile=3x4" -fps_mode vfr -frames:v 1 build/cine/sheet-$id-$s$TAG.jpg
```

`build/guard/godot`
```bash
#!/bin/bash
W=/home/diego/Desarrollo/cpore-wt/cinematics
case "$XDG_DATA_HOME" in $W/build/*) ;; *) export XDG_DATA_HOME=$W/build/cine-user;; esac
case "$XDG_CONFIG_HOME" in $W/build/*) ;; *) export XDG_CONFIG_HOME=$W/build/cine-user;; esac
export XDG_CACHE_HOME=$W/build/cine-cache
exec /home/diego/.local/bin/godot "$@"
```

`build/webenc.sh`
```bash
#!/bin/bash
# webenc.sh <id> <first> <last> <poster frame> <crf>: the web clip of a 720p film, trimmed of eyelids and play, with its track
cd /home/diego/Desarrollo/cpore-wt/cinematics/build; mkdir -p web cine/enc; rm -rf cine/enc/$1; mkdir cine/enc/$1; F=(cine/f-$1-1-w/*.jpg); n=0
for j in $(seq $2 $3); do ln -s ../../../${F[$j]} cine/enc/$1/$(printf %04d $n).jpg; n=$((n+1)); done
D=$(python3 -c "print($n/30)"); S=$(python3 -c "print($2/30)"); O=$(python3 -c "print($n/30-.15)")
V="scale=in_range=pc:out_range=tv:out_color_matrix=bt709,format=yuv420p"; C="-colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv"
ffmpeg -v error -y -framerate 30 -i cine/enc/$1/%04d.jpg -ss $S -t $D -i parts-review/cinematicas/$1.wav -vf "$V" -af "afade=t=in:d=0.03,afade=t=out:st=$O:d=0.15,apad=whole_dur=$D" -t $D -c:v libx264 -preset slow -profile:v high -crf $5 $C -c:a aac -b:a 128k -movflags +faststart -map_metadata -1 web/$1.mp4
[ $1 = egg ] && ffmpeg -v error -y -framerate 30 -i cine/enc/$1/%04d.jpg -vf "crop=1280:576:0:72,$V" -an -c:v libx264 -preset slow -profile:v high -crf $(($5+2)) $C -movflags +faststart -map_metadata -1 web/egg-loop.mp4
magick ${F[$4]} -strip -quality 88 web/$1-poster.jpg
ls -la web; ffprobe -v error -show_entries stream=codec_name,width,height,pix_fmt,r_frame_rate,duration,nb_frames -of csv web/$1.mp4
```

`build/websheets.sh`
```bash
#!/bin/bash
# websheets.sh <id> <first> <last>: every frame of the 720p film, 28 to a sheet
cd /home/diego/Desarrollo/cpore-wt/cinematics/build/cine; O=web-$1; rm -rf $O; mkdir -p $O; F=(f-$1-1-w/*.jpg); i=$2; k=0
while [ $i -le $3 ]; do a=(); for j in $(seq $i $((i+27))); do [ $j -le $3 ] && a+=(-label $j ${F[$j]}); done
 montage "${a[@]}" -crop 1280x576+0+72 +repage -resize 480x -background '#222' -fill '#ddd' -pointsize 12 -tile 4x7 -geometry +2+1 -quality 90 $O/$(printf %02d $k).jpg; k=$((k+1)); i=$((i+28)); done; ls $O
```

`build/lids.py`
```python
import glob,sys
from PIL import Image
f=sorted(glob.glob(f'build/cine/f-{sys.argv[1]}-1-w/*.jpg')); out=[]
for i,p in enumerate(f):
    im=Image.open(p).convert('L').resize((64,720)); r=[im.crop((0,y,64,y+1)).getextrema()[1]>12 for y in range(720)]
    out.append((r.index(True),720-r[::-1].index(True)) if any(r) else None)
full=[i for i,o in enumerate(out) if o and o[0]>=68 and o[0]<=76 and o[1]<=652 and o[1]>=644]
print(sys.argv[1],len(f),"full",full[0],full[-1],"gaps",[i for i in range(full[0],full[-1]) if i not in full], out[full[0]-1:full[0]+2], out[full[-1]-1:full[-1]+2])
```
