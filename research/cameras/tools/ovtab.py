# ovtab.py ov8865.sys out.json : list the register tables in the Windows driver 30.18305.6.5127 (offsets are for that version)
import sys,struct,json
b=open(sys.argv[1],"rb").read(); T=[]; i=0x14000; end=0x14000+0x9a00
def e(o): return struct.unpack_from("<IIII",b,o)
o=i
while o<end-16:
    # records: address, value, 0, type
    n=0
    while o+16*n<end-16:
        a,v,z,t=e(o+16*n)
        if not(0x100<=a<=0x6000 and v<=0xff and z==0 and t in(1,2,4)): break
        n+=1
    if n>=6: T.append((o,[e(o+16*k)[:2] for k in range(n)])); o+=16*n
    else: o+=4
json.dump(T,open(sys.argv[2],"w"))
for o,t in T:
    d={}
    for a,v in t: d[a]=v
    g=lambda h:(d.get(h,0)<<8)|d.get(h+1,0)
    print(hex(o),"next",[hex(x) for x in e(o+16*len(t))],len(t),"regs; out",g(0x3808),"x",g(0x380a),"hts",g(0x380c),"vts",g(0x380e))
