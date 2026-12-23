# rawstat.py file w h label : mean and percentiles of the green pixels in a raw IPU3 frame (10 bit packed, 25 pixels in 32 bytes)
import sys
f,w,h,l=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),sys.argv[4]
b=open(f,"rb").read(); st=len(b)//h; nb=w//25; p=[[],[]]
for y in range(0,h//2*2,2*(h//200)):
    for dy in (0,1):
        for k in range(0,nb,3):
            n=int.from_bytes(b[(y+dy)*st+k*32:(y+dy)*st+k*32+32],"little")
            for i in range(25):
                if ((k*25+i)&1)!=dy: p[0].append((n>>(10*i))&1023)
q=sorted(p[0]); m=len(q); print(f"{l:22} green mean {sum(q)/m:6.1f}  pct1/50/99 {q[m//100]} {q[m//2]} {q[m*99//100]}")
