#!/usr/bin/env python3
"""I1-2: tiling score (tools/look/score.py tiling_score) of the ground probe stills. Usage: ground_probe_score.py <dir with probe-*.jpg>"""
import glob, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "score.py")).read()
src = src.rstrip()
assert src.endswith("main()")
src = src[: -len("main()")]
score = type(sys)("score")
score.__file__ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "score.py")
exec(compile(src, "score.py", "exec"), score.__dict__)   # score.py has no import guard; only its functions are used
for f in sorted(glob.glob(os.path.join(sys.argv[1], "probe-*.jpg"))):
    print(os.path.basename(f), score.tiling_score(Image.open(f).convert("L")))
