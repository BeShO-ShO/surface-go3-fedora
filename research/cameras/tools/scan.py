# scan.py w h dir from by : lamp band strength for each exposure (frames that repeat every 3rd at 15 fps, differences cancel the scene)
import sys,glob,re,cmath,math,statistics as st
w,h=int(sys.argv[1]),int(sys.argv[2]); fr,by=int(sys.argv[4]),int(sys.argv[5]); R={}
for f in glob.glob(sys.argv[3]+"/f-*"):
    n=int(re.findall(r"(\d+)\.nv12",f)[0])
    if n>=12 and (n-12)%10>=4: d=open(f,"rb").read(w*h); R[n]=[max(sum(d[y*w+7:(y+1)*w:13]),1) for y in range(0,h,4)]
N=h//4; win=[math.sin(math.pi*(i+.5)/N) for i in range(N)]
for k in sorted({(n-12)//10 for n in R}):
    ns=[12+10*k+j for j in range(4,10) if 12+10*k+j in R]; out=[]
    for T in list(range(100,560,10)):
        E=[cmath.exp(-2j*math.pi*i*4/T) for i in range(N)]; z=[]
        for a,b in zip(ns,ns[1:]):
            q=[math.log(x/y) for x,y in zip(R[b],R[a])]; m=sum(q)/N; z.append(abs(sum((v-m)*e*g for v,e,g in zip(q,E,win)))*2/sum(win))
        out.append((st.median(z)*100/math.sqrt(3),T))
    out.sort(reverse=True); print(f"exposure {fr+by*k:5} lines: bands {out[0][0]:.2f}% at {out[0][1]} rows")
