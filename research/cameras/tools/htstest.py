# Temporary test on the running ov8865 only: halve its line length register for 5 s, then restore it.
import ctypes,fcntl,os,struct,sys,time
class Msg(ctypes.Structure): _fields_=[("addr",ctypes.c_uint16),("flags",ctypes.c_uint16),("len",ctypes.c_uint16),("buf",ctypes.POINTER(ctypes.c_uint8))]
class Rdwr(ctypes.Structure): _fields_=[("msgs",ctypes.POINTER(Msg)),("n",ctypes.c_uint32)]
if not os.path.exists("/dev/i2c-2"): sys.exit("no /dev/i2c-2")
fd=os.open("/dev/i2c-2",os.O_RDWR)
def xfer(*m): a=(Msg*len(m))(*m); fcntl.ioctl(fd,0x0707,Rdwr(a,len(m)))
def rd(ad,r,n):
    w=(ctypes.c_uint8*2)(r>>8,r&255); b=(ctypes.c_uint8*n)(); xfer(Msg(ad,0,2,w),Msg(ad,1,n,b)); return bytes(b)
def wr(ad,r,*v): b=(ctypes.c_uint8*(2+len(v)))(r>>8,r&255,*v); xfer(Msg(ad,0,2+len(v),b))
print("READY",flush=True); end=time.time()+25; ad=None
while time.time()<end and ad is None:
    for a in (0x10,0x36):
        try:
            if rd(a,0x300a,3)==b"\x00\x88\x65" and rd(a,0x100,1)==b"\x01": ad=a
        except OSError: pass
    time.sleep(.1)
if ad is None: sys.exit("sensor not found")
time.sleep(4)
old=rd(ad,0x380c,4); print("addr",hex(ad),"HTS/VTS",struct.unpack(">HH",old),"3503",rd(ad,0x3503,1).hex(),"gain",rd(ad,0x3508,2).hex(),"size",struct.unpack(">HH",rd(ad,0x3808,4)),flush=True)
if old[:2]!=b"\x0f\x30": sys.exit("not the full-size mode, nothing changed")
try:
    wr(ad,0x3208,0x00); wr(ad,0x380c,0x07); wr(ad,0x380d,0x98); wr(ad,0x3208,0x10); wr(ad,0x3208,0xa0)
    print("now",struct.unpack(">HH",rd(ad,0x380c,4)),flush=True); time.sleep(4)
finally:
    try: wr(ad,0x380c,old[0]); wr(ad,0x380d,old[1]); print("restored",flush=True)
    except OSError: print("camera already off, value is gone",flush=True)
