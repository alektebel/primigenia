"""From an imported worktree run python3 tools/media/eyes.py [shots|cpu|stats].

shots uses software OpenGL. cpu is an approximate geometry review without GL.
stats writes the comparison for tools/eval/eye_probe.py. Baseline is art/eyes
at launch. Only the comparison copy in build/ is overlaid with the old files.
"""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
BASE = "e6e5ca47"   # sunk-eye round: "before" = the eyes on main (owner approved their character 2026-12-22)
WORK = ROOT / "build/eyes"
SCRIPT = "creature/tools/eye_review.gd"
DEST = ROOT / "docs/evidence/parts-all/ojos"


def run(project, mode, dest, switch):
    env = dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1", CPORE_NEW_MOUTH=str(switch))
    common = ["godot", "--audio-driver", "Dummy", "--path", str(project)]
    prefix = ["nice", "-n", "10", "timeout", "360"]
    script = ["--script", "res://" + SCRIPT]
    check = prefix + common + ["--headless", "--check-only"] + script
    subprocess.run(check, env=env, check=True)
    command = (["xvfb-run", "-a"] + common + ["--rendering-driver", "opengl3"]
               if mode == "shots" else common + ["--headless"])
    result = subprocess.run(prefix + command + script + ["--", mode, str(dest)],
                            env=env, check=True, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)
    if "SCRIPT ERROR" in result.stdout or "SHADER ERROR" in result.stdout:
        raise RuntimeError(result.stdout)


def sheets(mode, work):
    from PIL import Image, ImageDraw, ImageFont
    font = ImageFont.truetype("DejaVuSans.ttf", 20)
    out = DEST / mode
    out.mkdir(parents=True, exist_ok=True)
    for pic in sorted((work / "after").glob("*-85.jpg")):
        name = pic.name[:-7]
        w, h = Image.open(pic).size
        sheet = Image.new("RGB", (w*3, 2*h+80), "#17232d")
        draw = ImageDraw.Draw(sheet)
        label = "CPU geometry preview" if mode == "cpu" else "Software GL"
        title = name.replace("_", " ").title()
        if name == "e_first":
            title += "  (review pair added)"
        for i, stage in enumerate(["before", "after"]):
            y = (h+40)*i
            draw.text((14,y+6), f"{title}   /   {stage}   /   {label}", font=font, fill="#ecf1ed")
            for j, angle in enumerate([0,85,157]):
                with Image.open(work / stage / f"{name}-{angle}.jpg") as frame:
                    sheet.paste(frame, (j*w,y+40))
        sheet.save(out / (name+".jpg"), quality=95, subsampling=0)


def main(mode):
    if mode not in ("cpu", "stats", "shots"):
        raise SystemExit(__doc__)
    WORK.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=WORK) as tmp:
        work = Path(tmp)
        old = work / "godot"
        shutil.copytree(ROOT / "godot", old)
        # Reuse the imported assets and extension. Restore runtime code, shaders
        # and the original CPU renderer independently of the current git diff.
        for folder in ["creature", "actions"]:
            names = subprocess.check_output(["git", "ls-tree", "-r", "--name-only",
                                             BASE, "godot/"+folder], cwd=ROOT, text=True)
            for path in names.splitlines():
                if path.endswith((".gd",".gdshader",".gdshaderinc")):
                    (work / path).write_bytes(subprocess.check_output(
                        ["git","show",BASE+":"+path],cwd=ROOT))
        shutil.copyfile(ROOT/"godot"/SCRIPT, old/SCRIPT)
        for stage, project in [("before",old), ("after",ROOT/"godot")]:
            if mode == "stats":
                for switch in (0,1):
                    run(project,mode,WORK/f"{stage}{switch}.json",switch)
            else:
                (work/stage).mkdir()
                run(project,mode,work/stage,1)
        if mode != "stats":
            sheets(mode,work)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv)>1 else "shots")
