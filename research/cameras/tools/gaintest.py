# Temporary test on the running ov8865 only: step through analog gains, then restore.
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
time.sleep(1.5)
old=rd(ad,0x3500,3); og=rd(ad,0x3508,2); e=300*16
try:
    wr(ad,0x3500,e>>16,(e>>8)&255,e&255)
    for g in (512,128,512,136,144,160,192,512,200,208,224,256,512,264,320,384,448,512,520,576,640,768,512,960,1024,1040,1152,512,1408,1664,512,1856,1920,1936,1984,2032,512,2047,2048,512):
        wr(ad,0x3208,0x00); wr(ad,0x3508,g>>8,g&255); wr(ad,0x3208,0x10); wr(ad,0x3208,0xa0); print("G",g,"%.4f"%time.clock_gettime(time.CLOCK_MONOTONIC),flush=True); time.sleep(.2)
finally:
    try: wr(ad,0x3500,*old); wr(ad,0x3508,*og); print("restored",flush=True)
    except OSError: print("camera already off",flush=True)
