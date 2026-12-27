#!/usr/bin/python3
"""rails.py [N]: which PM8998 supplies are really on, whoever asked for them (modem included).
Only reads, through regmap debugfs. Samples N times, prints how often each was on, mode and mV."""
import os,sys,time
F='/sys/kernel/debug/regmap/0-01/registers'; N=int(sys.argv[1]) if len(sys.argv)>1 else 5
fd=os.open(F,os.O_RDONLY); W=9
def rd(a,n=1):
    b=os.pread(fd,W*n,a*W).decode()
    r=[l.split(': ') for l in b.split('\n') if l]; assert int(r[0][0],16)==a,(hex(a),r[0])
    return [None if 'X' in x[1] else int(x[1],16) for x in r]
P=[('S%d'%i,0x1400+0x300*(i-1)) for i in range(1,14)]+[('L%d'%i,0x4000+0x100*(i-1)) for i in range(1,29)]+[('LVS1',0x8000),('LVS2',0x8100)]
on={n:0 for n,_ in P}; en={n:0 for n,_ in P}; last={}
for k in range(N):
    for n,a in P:
        s=rd(a+8)[0]; e=rd(a+0x46)[0]; m=rd(a+0x45)[0]; v=rd(a+0x40,2)
        on[n]+=bool(s and s&0x80); en[n]+=bool(e and e&0x80); last[n]=(rd(a+4)[0],s,m,(v[0] or 0)|((v[1] or 0)<<8))
    time.sleep(0.3)
for n,a in P: t,s,m,v=last[n]; print('%-5s type %02x on %d/%d enable %d/%d mode %02x mV %d'%(n,t or 0,on[n],N,en[n],N,m or 0,v))
