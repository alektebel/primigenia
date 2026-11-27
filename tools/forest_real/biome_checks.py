#!/usr/bin/env python3
"""WL-B1 checks. `shape DATA OUT` works offline/headless; `captures EVIDENCE` requires real GL JPGs.
Never treats a missing capture as a passing metric. Pillow + Python stdlib only.
"""
import argparse
from array import array
import gzip
import hashlib
import ast
from operator import mul
import json
import math
from pathlib import Path
import re
import struct
from PIL import Image, ImageDraw, ImageStat, ImageFilter

ROOT = Path(__file__).resolve().parents[2]

def read_array(path):
    return array('f', gzip.decompress(path.read_bytes()))

def smooth(a,b,x):
    x = max(0,min(1,(x-a)/(b-a)))
    return x*x*(3-2*x)

def shape(data, out):
    results = {}
    for name in ('canyon','mesa'):
        crop = data/name
        raw = (crop/'source.crop').read_bytes()
        magic,seed,m,cell,sx,sz = struct.unpack_from('<8sIIfff',raw)
        assert magic == b'CPCROP1\0' and seed == 1
        src = array('f', raw[28:28+m*m*4])
        river = raw[28+m*m*9:28+m*m*10]
        h = read_array(crop/'height.r32.gz')
        base = read_array(crop/'sim.r32.gz')
        assert len(h)==len(base)==1025**2 and len(river)==m*m
        maxima = dict(water=0.,walkable=0.,steep=0.)
        counts = dict.fromkeys(maxima,0)
        max_reference_error = max_budget_excess = 0.
        source_wet = []
        for z in range(m):
            for x in range(m):
                source_wet.append(any(river[min(m-1,max(0,z+j))*m+min(m-1,max(0,x+i))] for j in (-1,0,1) for i in (-1,0,1)))
        f32=lambda x: struct.unpack('<f',struct.pack('<f',x))[0]
        coords=[f32(f32(i/cell)+2) for i in range(1025)]
        for z in range(1025):
            v=coords[z]; iz=min(m-2,int(v)); fv=v-iz
            assert 1<=iz<=m-3 # bicubic's four samples are in bounds
            for x in range(1025):
                k=z*1025+x; u=coords[x]; ix=min(m-2,int(u)); fu=u-ix
                assert 1<=ix<=m-3
                a=src[iz*m+ix]; b=src[iz*m+ix+1]; c=src[(iz+1)*m+ix]; d=src[(iz+1)*m+ix+1]
                reference=a+fu*(b-a)+fv*(d-b) if fu>=fv else a+fv*(c-a)+fu*(d-c)
                max_reference_error=max(max_reference_error,abs(reference-base[k]))
                assert math.isfinite(h[k])
                gradient=math.hypot(base[k+1]-base[k-1],base[k+1025]-base[k-1025])*.5 if 0<x<1024 and 0<z<1024 else 0.
                wet=base[k]<.5 or source_wet[int(v)*m+int(u)]
                cls='water' if wet else 'walkable' if gradient<=.9 else 'steep'
                budget=.06 if wet else .4+9.6*smooth(.9,1.8,gradient)
                error=abs(h[k]-base[k])
                maxima[cls]=max(maxima[cls],error); counts[cls]+=1
                max_budget_excess=max(max_budget_excess,error-budget)
        # Independent double-precision recomputation differs from the C float interpolation by < 0.5 mm.
        valid=max_reference_error<.0005 and max_budget_excess<.00001
        results[name]={'valid':valid,'samples':len(h),'max_displacement_m':maxima,'counts':counts,'max_tri_reference_error_m':max_reference_error,'max_budget_excess_m':max_budget_excess,'source_origin':[sx,sz],'map_origin':[sx+2*cell,sz+2*cell],'source_cell_m':cell,'source_n':m,'source_sha256':hashlib.sha256(raw).hexdigest(),'height_sha256':hashlib.sha256(h.tobytes()).hexdigest()}
        assert valid, results[name]
    out.write_text(json.dumps(results,indent=2)+'\n')
    print(json.dumps(results,indent=2))

def load_tiling():
    # score.py is a CLI with an unconditional main(); importing it executes a run.
    # Compile the unchanged metric function alone, with its original dependencies.
    path=ROOT/'tools/look/score.py'
    tree=ast.parse(path.read_text())
    fn=next(node for node in tree.body if isinstance(node,ast.FunctionDef) and node.name=='tiling_score')
    namespace={'Image':Image,'ImageFilter':ImageFilter,'mul':mul}
    exec(compile(ast.Module(body=[fn],type_ignores=[]),str(path),'exec'),namespace)
    return namespace['tiling_score']

def contact(paths, out, columns=3, label='GL capture'):
    canvas=Image.new('RGB',(480*columns,294*math.ceil(len(paths)/columns)),(25,25,25))
    d=ImageDraw.Draw(canvas)
    for i,p in enumerate(paths):
        im=Image.open(p).convert('RGB'); im.thumbnail((480,270))
        x=i%columns*480; y=i//columns*294
        canvas.paste(im,(x,y+24)); d.text((x+5,y+5),label+' '+p.name,fill='white')
    canvas.save(out,quality=92)

def captures(evidence):
    tiling=load_tiling()
    result={'tiling':{},'dollies':{},'software_frame_ratio':{},'passed':True}
    baseline={}
    for i in (1,2,5,7):
        p=evidence/'forest-baseline'/f'preset{i}.jpg'
        if not p.exists(): raise SystemExit(f'Missing baseline capture: {p}; no pass reported')
        baseline[i]=tiling(Image.open(p).convert('L'))
    eye_limit=max(baseline[i] for i in (1,5,7))
    for i in (1,2,4):
        p=evidence/'stills'/f'preset{i}.jpg'
        score=tiling(Image.open(p).convert('L'))
        target=baseline[2] if i==2 else eye_limit
        result['tiling'][i]={'score':score,'forest_target':target,'passed':score<=target}
        result['passed'] &= score<=target
    forest_ms={}
    for line in (evidence/'forest-baseline.log').read_text().splitlines():
        match=re.search(r'STATS preset=(\d+) frame_ms=([\d.]+)',line)
        if match: forest_ms[int(match[1])]=float(match[2])
    # Different biomes cannot share world camera positions: matched eye/mid/aerial categories.
    mapping={1:1,2:8,3:3,4:7,5:4,6:3}
    for row in json.loads((evidence/'stills/stats.json').read_text()):
        i=row['preset']
        if i not in mapping: continue
        base=forest_ms[mapping[i]]; ratio=row['frame_ms']/base
        result['software_frame_ratio'][i]={'forest_preset':mapping[i],'forest_frame_ms':base,'frame_ms':row['frame_ms'],'ratio':ratio,'passed':ratio<=1.10}
        result['passed'] &= ratio<=1.10
    for band in ('pebbles','plants','blocks'):
        paths=sorted((evidence/f'dolly-{band}').glob('f*.jpg'))
        if len(paths)!=30: raise SystemExit(f'{band}: expected 30 frames, got {len(paths)}; no pass reported')
        sequences={'center':[], 'lower':[]}
        for p in paths:
            im=Image.open(p).convert('L'); w,h=im.size
            for key,box in [('center',(w//4,h//4,3*w//4,3*h//4)),('lower',(0,h//2,w,h))]:
                sequences[key].append(ImageStat.Stat(im.crop(box)).mean[0]/255)
        changes={k:max(abs(a-b) for a,b in zip(v,v[1:])) for k,v in sequences.items()}
        path=json.loads((evidence/f'dolly-{band}'/'path.json').read_text())
        valid_path=all(row['clearance']>0 and row['settled'] for row in path)
        passed=max(changes.values())<.06 and valid_path
        result['dollies'][band]={'frames':30,'max_per_frame_luminance_change':changes,'path_valid':valid_path,'passed':passed}
        result['passed'] &= passed
        contact(paths,evidence/f'dolly-{band}-contact.jpg',5,label=band)
    for i in (5,7):
        paths=[evidence/'sim-reference'/f'preset{i}.jpg',evidence/'stills'/f'preset{i}.jpg']
        contact(paths,evidence/f'shape-preset{i}.jpg',2,label='sim reference | refined (not P0)')
    contact([evidence/'stills'/f'preset{i}.jpg' for i in range(1,8)],evidence/'presets-contact.jpg')
    (evidence/'capture-metrics.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2))
    if not result['passed']: raise SystemExit(1)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    sub=p.add_subparsers(dest='mode',required=True)
    s=sub.add_parser('shape');s.add_argument('data',type=Path);s.add_argument('out',type=Path)
    c=sub.add_parser('captures');c.add_argument('evidence',type=Path)
    args=p.parse_args()
    if args.mode=='shape': shape(args.data,args.out)
    else: captures(args.evidence)

if __name__=='__main__': main()
