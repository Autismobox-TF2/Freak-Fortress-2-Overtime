"""logtest.py: how long a map change takes with N log files of today in tf/logs. FF2_SERVER as in cc.py. Removes its own files again"""
import os,re,subprocess as S,sys,time,fcntl
C=os.environ['FF2_SERVER']; L='/home/container/tf/logs'
def sh(c): return S.run(['docker','exec',C,'sh','-c',c],capture_output=True,text=True).stdout
def x(t,*c): return S.run(['python3','../con.py',str(t),*c],capture_output=True,text=True,timeout=120).stdout
def logs(since): return S.run(['docker','logs','-t','--since',since,C],capture_output=True,text=True,errors='replace').stdout.split('\n')
def t(l): m=re.match(r'\S+T(\d+):(\d+):([\d.]+)Z',l); return int(m[1])*3600+int(m[2])*60+float(m[3])
day=time.strftime('%m%d',time.gmtime()); made=[]
def fill(n):
    have=set(sh(f'ls {L}').split()); new=[f'l{day}{i:03d}.log' for i in range(n) if f'l{day}{i:03d}.log' not in have]
    sh(f'cd {L} && touch '+' '.join(new)) if new else 0; made.extend(new)
def change(name):
    s=time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()); x(1,'changelevel arena_lumberyard'); st=time.time(); r='no answer in 240 s'
    while time.time()-st<240:
        time.sleep(3); q=logs(s)
        if any('WatchDog' in l for l in q): r='STOPPED BY THE WATCHDOG'; break
        if any('hostname:' in l for l in q[-60:]) and any('Host_Changelevel' in l for l in q): r='ok'; break
        S.run(['python3','../con.py','0.3','echo hostname:'],capture_output=True) if any('Host_Changelevel' in l for l in q) else 0
    a=next((t(l) for l in q if 'Host_Changelevel' in l),None); b=next((t(l) for l in q if 'hostname:' in l and a and t(l)>a+1),None)
    gaps=[]; 
    for i,l in enumerate(q):
        if 'Log file closed' in l:
            n=next((z for z in q[i+1:] if 'Server logging data to file' in z or 'WatchDog' in z),None); n and gaps.append('%.1f'%(t(n)-t(l)))
    print(f'{name}: {r}; whole map change {b-a:.1f} s;' if b else f'{name}: {r};','searching for a log name',gaps,'files of today',sh(f'ls {L} | grep -c ^l{day}').strip(),flush=True); return r=='ok'
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX)
try:
    if len(sys.argv)>1:   # with the server.cfg of now
        fill(900)
        for n in (1,2): print(time.strftime('%T'),end=' '); change(f'900 files, change {n}')
    else:
      for n in (0,300,600,900):
        fill(n); print(time.strftime('%T'),end=' ')
        if not change(f'{n} files'): break
finally:
    for i in range(0,len(made),200): sh(f'cd {L} && find '+' '.join(made[i:i+200])+' -size 0 -delete')
    print('own files removed, left of today:',sh(f'ls {L} | grep -c ^l{day}').strip(),'DONE',flush=True)
