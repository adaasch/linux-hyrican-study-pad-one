#!/usr/bin/python3
"""phases.py LOG START MINUTES MODE... : one sleep per phase for reading a power meter, phases start on the clock.
lit: straight from the lit screen. dark: screen off 20 s before. quick: asleep as soon as the display is off. offN: N seconds after."""
import subprocess,sys,time
B='/sys/class/power_supply/planck-ec-bat/'; W='/sys/bus/i2c/devices/7-0076/power/wakeup'; S='/sys/devices/platform/soc@0/ae00000.display-subsystem/power/runtime_status'
rd=lambda p: open(p).read().strip()
f=open(sys.argv[1],'a',buffering=1); t0=float(sys.argv[2]); P=float(sys.argv[3])*60; M=sys.argv[4:]
log=lambda *a: f.write(time.strftime('%F %T ')+' '.join(map(str,a))+'\n')
bat=lambda: '%s %s%% %d mA %d mV'%(rd(B+'status'),rd(B+'capacity'),int(rd(B+'current_now'))//1000,int(rd(B+'voltage_now'))//1000)
u=subprocess.run("loginctl list-sessions --no-legend | awk '/seat0/{print $2;exit}'",shell=True,capture_output=True,text=True).stdout.strip()
def scr(off):
    subprocess.run(['systemd-run','--quiet','--wait','--pipe','--collect','--uid='+u,'--setenv=XDG_RUNTIME_DIR=/run/user/'+u,'--setenv=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/%s/bus'%u,'gdbus','call','--session','--dest','org.gnome.ScreenSaver','--object-path','/org/gnome/ScreenSaver','--method','org.gnome.ScreenSaver.SetActive','true' if off else 'false'],capture_output=True)
def mutter(v):
    subprocess.run(['systemd-run','--quiet','--wait','--pipe','--collect','--uid='+u,'--setenv=XDG_RUNTIME_DIR=/run/user/'+u,'--setenv=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/%s/bus'%u,'gdbus','call','--session','--dest','org.gnome.Mutter.DisplayConfig','--object-path','/org/gnome/Mutter/DisplayConfig','--method','org.freedesktop.DBus.Properties.Set','org.gnome.Mutter.DisplayConfig','PowerSaveMode','<int32 %d>'%v],capture_output=True)
def light():
    scr(False); mutter(0); wait('active')
    if rd(S)!='active': log('ERROR: the screen does not come on, stopped'); sys.exit(1)
def wait(st,t=15):
    e=time.monotonic()+t
    while rd(S)!=st and time.monotonic()<e: time.sleep(0.05)
if M==['test']:
    scr(True); wait('suspended'); time.sleep(6); a=rd(S); light(); log('TEST dark',a,'then',rd(S)); f.write('END\n'); sys.exit()
old=rd(W); open(W,'w').write('disabled')
try:
    for i,m in enumerate(M):
        s=t0+i*P; time.sleep(max(0,s-time.time())); light(); time.sleep(8)
        if m!='lit': scr(True); wait('suspended'); time.sleep(20 if m=='dark' else 0 if m=='quick' else float(m[3:]))
        if rd(S)!=('active' if m=='lit' else 'suspended'): log('ERROR: screen',rd(S),'in mode',m,', stopped'); sys.exit(1)
        n=int(s+P-15-time.time()); c=int(rd('/sys/power/suspend_stats/success')); log(m,'screen',rd(S),bat(),'asleep for',n,'s')
        subprocess.run(['rtcwake','-m','no','-s',str(n)],stdout=subprocess.DEVNULL); subprocess.run(['systemctl','suspend','-i']); e=time.monotonic()+40
        while int(rd('/sys/power/suspend_stats/success'))==c and time.monotonic()<e: time.sleep(0.3)
        log(m,'awake',bat())
finally: open(W,'w').write(old)
f.write('END\n')
