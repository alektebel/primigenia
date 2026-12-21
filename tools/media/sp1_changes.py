#!/usr/bin/env python3
"""SP-1 round 2: encodes the "Cambios tras tus comentarios" clips from frame dirs rendered by sp1_walk.gd (SP1_WILD=1).
  python3 tools/media/sp1_changes.py <frames_root>
Rondo: old | what you saw | fixed, walk and run. Espinodo: what you saw | fixed | fixed at the proposed (slower) speed."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import turntable_parts as tp

REPO = tp.REPO
MEDIA = REPO / "build/parts-review/especies-nuevas/media"
tp.FRAMES_DIR = REPO / "build/parts-review/_sp1_frames"
tp.FRAMES_DIR.mkdir(parents=True, exist_ok=True)
MEDIA.mkdir(parents=True, exist_ok=True)


def main():
    W = Path(sys.argv[1])
    what = sys.argv[2] if len(sys.argv) > 2 else "all"
    for g, t in (("walk", "camina"), ("gallop", "corre")):
        if what in ("all", "rondo") and (W / f"rondo-{g}-fixed").exists():
            tp.encode([str(W / f"rondo-{g}-old"), str(W / f"rondo-{g}-now"), str(W / f"rondo-{g}-fixed")],
                      ["ANTES (main)", "LO QUE VISTE", "ARREGLADO"], f"Rondo {t}, a la velocidad que tiene en el juego",
                      MEDIA / f"cambios-rondo-{g}.mp4", 30, 640, 360)
        if what in ("all", "espinodo") and (W / f"esp-{g}-slow").exists():
            tp.encode([str(W / f"esp-{g}-now"), str(W / f"esp-{g}-fixed"), str(W / f"esp-{g}-slow")],
                      ["LO QUE VISTE (velocidad actual)", "ARREGLADO (misma velocidad)", "VELOCIDAD PROPUESTA (no está en el juego)"],
                      f"Espinodo {t}", MEDIA / f"cambios-espinodo-{g}.mp4", 30, 640, 360)
        if what in ("all", "jabali") and (W / f"esp-{g}-old").exists():
            tp.encode([str(W / f"esp-{g}-old"), str(W / f"esp-{g}-fixed")], ["JABALÍ (Espinodo de main, aparte)", "PLANO (Espinodo en el juego)"],
                      f"Espinodo: los dos diseños {t}, misma escala, velocidad del juego", MEDIA / f"cambios-jabali-{g}.mp4", 30, 640, 360)
        if what in ("all", "inicial") and (W / "st-garfio").exists() and (W / "st-100").exists():
            pass
    if what in ("all", "inicial"):
        for k in (100, 90, 80, 70):
            if (W / f"st-{k}").exists():
                tp.encode([str(W / f"st-{k}"), str(W / "st-garfio")], [f"INICIAL tamano {k}", "GARFIO (1,0)"],
                          f"Inicial a tamano {k} junto a Garfio, misma camara (escala solo de vista previa)", MEDIA / f"cambios-inicial-{k}.mp4", 30, 640, 360)
    if what in ("all", "sections"):      # the per-species walk / run clips of the page body: main | now (same speeds the game gives a wild one)
        for sid, pre in (("rondo", "rondo"), ("espinodo", "esp")):
            for g, t in (("walk", "camina"), ("gallop", "corre")):
                tp.encode([str(W / f"{pre}-{g}-old"), str(W / f"{pre}-{g}-fixed")], ["ANTES (main)", "AHORA (SP-1)"], f"{sid.capitalize()}: {t}",
                          MEDIA / f"{g}-{sid}.mp4", 30, 640, 360)
    print("ok")


main()
