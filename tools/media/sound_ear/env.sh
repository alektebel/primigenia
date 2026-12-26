# Sourced by the sound_ear scripts: one quiet Godot, software picture, user data inside build/.
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
WORK=$ROOT/build/sound-ear
mkdir -p "$WORK"/{data,config,cache}
export XDG_DATA_HOME=$WORK/data XDG_CONFIG_HOME=$WORK/config XDG_CACHE_HOME=$WORK/cache LIBGL_ALWAYS_SOFTWARE=1 CPORE_TEST=1
quiet_godot() { # <timeout s> <args...>
  local t=$1; shift
  timeout "$t" nice -n 10 godot --audio-driver Dummy --path "$ROOT/godot" "$@"
}
movie_godot() { # <timeout s> <movie> <WxH> <args...>
  local t=$1 m=$2 s=$3; shift 3
  timeout "$t" nice -n 10 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution "$s" --fixed-fps 30 --write-movie "$m" --path "$ROOT/godot" "$@"
}
