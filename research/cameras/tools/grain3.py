# grain3.py w h name=file ... : grain in flat areas; each file holds two consecutive NV12 frames
import sys,statistics as st
W,H=int(sys.argv[1]),int(sys.argv[2]); n=W*H; fs=n*3//2
for a in sys.argv[3:]:
    name,f=a.split("=",1); b=open(f,"rb").read(2*fs); x,c=b[:n],b[fs:fs+n]; u=b[n:fs]; nt=[];ns=[];nc=[];lo=[]
    for by in range(0,H-32,32):
        for bx in range(0,W-32,48):
            r=[(by+j)*W+bx+i for j in range(0,32,4) for i in range(0,32,4)]
            m=st.mean([x[k] for k in r])
            if not 30<m<200: continue
            nt.append(st.pstdev([x[k]-c[k] for k in r])/1.414); ns.append(st.pstdev([x[k]-x[k+1] for k in r])/1.414); lo.append(st.pstdev([x[k]-x[k+6] for k in r])/1.414)
            q=[(by//2+j)*W+bx+i for j in range(0,16,2) for i in range(0,32,4)]
            nc.append(st.pstdev([u[k]-u[k+12] for k in q])/1.414)
    v=[sorted(l)[len(l)//4] for l in (nt,ns,lo,nc)]
    print(f"{name:10} frame {v[0]:.2f} fine {v[1]:.2f} coarse {v[2]:.2f} colour {v[3]:.2f}")
