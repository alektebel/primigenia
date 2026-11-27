#!/usr/bin/env python3
"""Local-only reference comparisons. Requires existing Pillow; never stages files."""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('stills', type=Path)
parser.add_argument('reference_trees', type=Path)
parser.add_argument('reference_meadow', type=Path)
parser.add_argument('output', type=Path, help='scratch directory outside the repository')
args = parser.parse_args()
repo = Path(__file__).resolve().parents[3]
output = args.output.resolve()
if output.is_relative_to(repo):
    parser.error('copyrighted comparison sheets must stay outside the repository')
output.mkdir(parents=True, exist_ok=True)
with Image.open(args.reference_trees) as trees, Image.open(args.reference_meadow) as meadow:
    for shot in sorted(args.stills.glob('[ABC]_preset*.jpg')):
        preset = int(shot.stem.split('preset')[1])
        if preset == 10:
            ref = trees.crop((trees.width * 2 // 3, 0, trees.width, trees.height))
        elif preset == 9:
            ref = trees.crop((0, 0, trees.width // 3, trees.height))
        else:
            ref = meadow.copy()
        with Image.open(shot) as ours:
            board = Image.new('RGB', (ours.width + 360, ours.height + 32), '#20262c')
            ref.thumbnail((360, ours.height))
            board.paste(ref, ((360-ref.width)//2, 32))
            board.paste(ours, (360,32))
            draw = ImageDraw.Draw(board)
            draw.text((12,10),'REFERENCE (local only)',fill='white')
            draw.text((372,10),shot.stem,fill='white')
            board.save(output / shot.name,quality=93)
    for preset in range(1,11):
        paths = [args.stills / f'{style}_preset{preset:02}.jpg' for style in 'ABC']
        if not all(p.exists() for p in paths):
            continue
        with Image.open(paths[0]) as first:
            board = Image.new('RGB',(first.width*3,first.height+32),'#20262c')
        for i,path in enumerate(paths):
            with Image.open(path) as frame:
                board.paste(frame,(i*frame.width,32))
                ImageDraw.Draw(board).text((i*frame.width+12,10),path.stem,fill='white')
        board.save(output/f'ABC_preset{preset:02}.jpg',quality=93)
