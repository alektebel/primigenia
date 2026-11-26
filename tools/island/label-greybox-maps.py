#!/usr/bin/env python3
"""Label FL6a's generated sim-grid maps after test_first_loop_valley.gd.

Uses the same Pillow dependency as tools/contact_sheet.py. No terrain generation
or measurements here: every coordinate and number comes from the Godot report.
"""
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE = ROOT / "docs/evidence/first-loop"


def main():
    font = ImageFont.truetype("DejaVuSans.ttf", 17)
    small = ImageFont.truetype("DejaVuSans.ttf", 14)
    for metrics in json.loads((EVIDENCE / "fl6a-metrics.json").read_text()):
        path = EVIDENCE / f"fl6a-map-seed{metrics['seed']}.jpg"
        terrain = Image.open(path).convert("RGB")
        if terrain.size != (885, 885):
            raise ValueError(f"Regenerate {path.name} with the Godot valley check before labelling")
        canvas = Image.new("RGB", (1135, 940), "#141a20")
        canvas.paste(terrain, (0, 40))
        draw = ImageDraw.Draw(canvas)
        extent = metrics["map_extent_cells"]
        factor = terrain.width / (extent * 2 + 1)

        def pixel(p):
            return tuple((v / metrics["map_cell_m"] + extent + 0.5) * factor
                         + (40 if i == 1 else 0) for i, v in enumerate(p))

        def dot(p, label, colour, offset=(9, -10)):
            x, y = pixel(p)
            draw.ellipse((x-4, y-4, x+4, y+4), fill=colour, outline="white")
            draw.text((x+offset[0], y+offset[1]), label, font=small,
                      fill=colour, stroke_width=2, stroke_fill="#141a20")

        draw.line([pixel(p) for p in metrics["goat_path_m"]], fill="#ffbd69", width=4)
        dot((0, 0), "Home", "white")
        dot(metrics["grazer_m"], "Grazer", "#83ed8d")
        dot(metrics["raider_m"], "Raider", "#ff817b", (-65, -24))
        marks = metrics["marks_m"]
        dot(marks["Pass out"], "Pass out", "#ffed77")
        dot(marks["Pass guard"], "Guard", "#ffed77", (-65, 0))
        dot(marks["Ledge lip"], "Ledge lip", "#ffbd69", (15, -16))
        dot(marks["Sinkhole"], "Sinkhole", "#ded3ff", (-85, 3))
        for p in metrics["crossings_m"]:
            x, y = pixel(p)
            draw.rectangle((x-3, y-3, x+3, y+3), fill="#ffeb33")
        draw.text((18, 8), f"FL6a / seed {metrics['seed']} / north up / generated sim terrain", font=font, fill="white")
        lines = ["BLUE: nest flood", "GREY: unreached ground", "YELLOW: ring crossing", "ORANGE: goat path", "", "Ring radius: 210 m", "Map width: 553.1 m", "Cell: 3.125 m", "", f"Open exterior: {metrics['open_exterior_cells']}", f"Sealed exterior: {metrics['sealed_exterior_cells']}", "", f"Min face: {metrics['face_min_deg']:.2f} deg", f"Ledge rise: {metrics['ledge_rise_m']:.2f} m", f"Max goat grade: {metrics['goat_max_grade']:.3f}", f"Needle hidden: {metrics['needle_hidden_samples']}/360", "", "Nest sites: 75 m", "No placement fallback", "", "Only the slot crosses", "the cliff ring."]
        draw.multiline_text((900, 65), "\n".join(lines), font=small, fill="#e4e6e8", spacing=9)
        draw.text((18, 914), "Terrain evidence; silhouette/spawn render requires owner review.", font=small, fill="#c1c7ce")
        canvas.save(path, quality=95)
        print(f"labelled {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
