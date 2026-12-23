# ctl.py /dev/v4l-subdevN [eLINES] [gGAIN] : set exposure and analogue gain of a sensor, then read them back
import fcntl,os,struct,sys
fd=os.open(sys.argv[1],os.O_RDWR); C={"e":0x00980911,"g":0x009e0903}
for a in sys.argv[2:]:
    k,v=a[0],a[1:]
    if v: fcntl.ioctl(fd,0xC008561C,struct.pack("Ii",C[k],int(v)))
print("read back",{k:struct.unpack("Ii",fcntl.ioctl(fd,0xC008561B,struct.pack("Ii",c,0)))[1] for k,c in C.items()},end="  ")
