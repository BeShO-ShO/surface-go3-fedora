# bandrun.py w h dir T : lamp bands (at T rows) and largest brightness step in a normal recording
import sys,glob,re,cmath,math,statistics as st
w,h,T=int(sys.argv[1]),int(sys.argv[2]),int(sys.argv[4]); N=h//4; win=[math.sin(math.pi*(i+.5)/N) for i in range(N)]; E=[cmath.exp(-2j*math.pi*i*4/T) for i in range(N)]
F=sorted(glob.glob(sys.argv[3]+"/f-*"),key=lambda f:int(re.findall(r"(\d+)\.nv12",f)[0]))[-24:]; P=[]
for f in F: d=open(f,"rb").read(w*h); P.append([max(sum(d[y*w+7:(y+1)*w:13]),1) for y in range(0,h,4)])
z=[]; M=[sum(p) for p in P]
for a,b in zip(P,P[1:]):
    q=[math.log(x/y) for x,y in zip(b,a)]; m=sum(q)/N; z.append(abs(sum((v-m)*e*g for v,e,g in zip(q,E,win)))*2/sum(win)*100/math.sqrt(3))
print(f"  bands {st.median(z):.2f}%, largest brightness step {max(abs(b/a-1) for a,b in zip(M,M[1:]))*100:.1f}%")
