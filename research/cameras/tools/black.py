# black.py file w h label : mean and median of each colour channel in a raw IPU3 frame; cover the lens first
import sys
f,w,h,l=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),sys.argv[4]
b=open(f,"rb").read(); st=len(b)//h; nb=w//25; ch={}
for y in range(0,h//2*2,2*(h//160)):
    for dy in (0,1):
        for k in range(0,nb,3):
            n=int.from_bytes(b[(y+dy)*st+k*32:(y+dy)*st+k*32+32],"little")
            for i in range(25): ch.setdefault((dy,(k*25+i)&1),[]).append((n>>(10*i))&1023)
print(f"{l:14}"," ".join(f"{c}: mean {sum(p)/len(p):.2f} med {sorted(p)[len(p)//2]}" for c,p in sorted(ch.items())))
