#!/usr/bin/python3
"""night.py arm|run|stop : one hour asleep on battery per way of falling asleep, survives restarts.
Waits for the charger to be removed. Waking it with the power button, or plugging in, ends the series.
Log: /var/log/night.log, state: /var/lib/night"""
import subprocess as sp,sys,time,os,shutil
MODES=['lit','quick','off3','off15','dark','lit','quick','off3','dark']; LEN=3600
D='/var/lib/night'; L='/var/log/night.log'; U='/etc/systemd/system/night.service'; ME='/usr/local/share/study-pad/power/night.py'
B='/sys/class/power_supply/planck-ec-bat/'; A='/sys/class/power_supply/planck-ec-adp/online'; W='/sys/bus/i2c/devices/7-0076/power/wakeup'
S='/sys/devices/platform/soc@0/ae00000.display-subsystem/power/runtime_status'; C='/sys/power/suspend_stats/success'
rd=lambda p: open(p).read().strip()
def log(*a):
    with open(L,'a') as f: f.write(time.strftime('%F %T ')+' '.join(map(str,a))+'\n'); f.flush(); os.fsync(f.fileno())
mah=lambda: int(rd(B+'charge_now'))//1000
bat=lambda: '%s %d mAh %d mV %d mA'%(rd(B+'status'),mah(),int(rd(B+'voltage_now'))//1000,int(rd(B+'current_now'))//1000)
def put(n,v):
    with open(D+'/'+n,'w') as f: f.write(str(v)); f.flush(); os.fsync(f.fileno())
def finish(why):
    log('END',why); sp.run(['systemctl','disable','night'],capture_output=True); shutil.rmtree(D,ignore_errors=True); os.path.exists(U) and os.remove(U); sp.run(['systemctl','daemon-reload'])
def call(*a):
    u=sp.run("loginctl list-sessions --no-legend | awk '/seat0/{print $2;exit}'",shell=True,capture_output=True,text=True).stdout.strip()
    sp.run(['systemd-run','--quiet','--wait','--pipe','--collect','--uid='+u,'--setenv=XDG_RUNTIME_DIR=/run/user/'+u,'--setenv=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/%s/bus'%u,'gdbus','call','--session']+list(a),capture_output=True)
scr=lambda off: call('--dest','org.gnome.ScreenSaver','--object-path','/org/gnome/ScreenSaver','--method','org.gnome.ScreenSaver.SetActive','true' if off else 'false')
on=lambda: call('--dest','org.gnome.Mutter.DisplayConfig','--object-path','/org/gnome/Mutter/DisplayConfig','--method','org.freedesktop.DBus.Properties.Set','org.gnome.Mutter.DisplayConfig','PowerSaveMode','<int32 0>')
def wait(st,t=15):
    e=time.monotonic()+t
    while rd(S)!=st and time.monotonic()<e: time.sleep(0.05)
    return rd(S)==st
def run():
    if not os.path.isdir(D): return
    while float(rd('/proc/uptime').split()[0])<80: time.sleep(2)
    if os.path.exists(D+'/asleep'):
        log('RESTARTED DURING SLEEP, mode',MODES[int(rd(D+'/i'))],'since',rd(D+'/asleep'),'now',bat()); os.remove(D+'/asleep'); put('i',int(rd(D+'/i'))+1)
    if rd(A)=='1':
        log('waiting for the charger to be removed')
        while rd(A)=='1': time.sleep(3)
        time.sleep(60)
    open(W,'w').write('disabled')
    while int(rd(D+'/i'))<len(MODES):
        i=int(rd(D+'/i')); m=MODES[i]
        if int(rd(B+'capacity'))<25: return finish('battery low')
        scr(False); on()
        if not wait('active'): return finish('the screen does not come on')
        time.sleep(10)
        if m!='lit':
            scr(True)
            if not wait('suspended'): return finish('the screen does not go off')
            time.sleep({'quick':0,'dark':30}.get(m) if m in('quick','dark') else int(m[3:]))
        st=rd(S); c=int(rd(C)); q=mah(); t=time.time(); put('asleep',time.strftime('%T')); log(m,'BEFORE screen',st,bat())
        sp.run(['rtcwake','-m','no','-s',str(LEN)],stdout=sp.DEVNULL); sp.run(['systemctl','suspend','-i']); e=time.monotonic()+40
        while int(rd(C))==c and time.monotonic()<e: time.sleep(0.3)
        d=time.time()-t; os.remove(D+'/asleep'); log(m,'AFTER',bat(),'%d s, %d mAh = %.0f mA'%(d,q-mah(),(q-mah())*3600/d)); put('i',i+1)
        if d<LEN-60: return finish('woken early or no sleep')
        if rd(A)=='1': return finish('charger connected')
    finish('all done')
if sys.argv[1]=='arm':
    os.makedirs(D,exist_ok=True); put('i',0); os.path.exists(D+'/asleep') and os.remove(D+'/asleep')
    open(U,'w').write('[Unit]\nDescription=Battery series asleep\n[Service]\nExecStart=/usr/bin/systemd-inhibit --what=sleep:idle --mode=block --who=tests --why="battery series" /usr/bin/python3 %s run\n[Install]\nWantedBy=graphical.target\n'%ME)
    sp.run(['systemctl','daemon-reload']); sp.run(['systemctl','enable','--now','night'],capture_output=True); log('ARMED',*MODES)
elif sys.argv[1]=='run': run()
elif sys.argv[1]=='stop': sp.run(['systemctl','stop','night']); finish('stopped by hand')
