#!/usr/bin/env python3
"""zipdir.py <dir> <out.zip>: zip a directory with the folder name as the top entry, keeping the executable bit."""
import os, sys, zipfile
src, out = os.path.abspath(sys.argv[1]), sys.argv[2]
top = os.path.basename(src)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for root, dirs, files in os.walk(src):
        dirs.sort()
        for f in sorted(files):
            p = os.path.join(root, f)
            zi = zipfile.ZipInfo.from_file(p, os.path.join(top, os.path.relpath(p, src)))
            zi.compress_type = zipfile.ZIP_DEFLATED
            with open(p, "rb") as fh:
                z.writestr(zi, fh.read(), compresslevel=9)
