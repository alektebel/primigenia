import sys
from PIL import Image
d=sys.argv[1]; V=sys.argv[2].split(","); L=sys.argv[3].split(","); sz=int(sys.argv[4]) if len(sys.argv)>4 else 300
s=Image.new("RGB",(sz*len(V),sz*len(L)))
for r,l in enumerate(L):
    for i,v in enumerate(V):
        s.paste(Image.open(f"{d}/{l}/{v}.jpg").resize((sz,sz)),(i*sz,r*sz))
s.save(f"{d}/sheet.jpg",quality=88)
