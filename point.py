"""point.py MAP... : does the control point stay shut? Uses the build that is on the server. FF2_SERVER as in cc.py. SMX=file puts another core on it and puts the old one back"""
import cc,os,re,subprocess as S,sys,time,fcntl
x=cc.x; C=cc.C; T=cc.T
def show(o,pat=r'\[TEST\]'): print('  ','\n   '.join(l[:200] for l in o.split('\n') if re.search(pat,l)),flush=True)
DOME=0; RAIDS=0
def start(m,t,a):
    x(6,'tf_bot_quota 0',f'changelevel {m}'); time.sleep(4)
    x(1,'sm plugins unload cc_test','sm plugins load cc_test',f'ff2_game_capture_time "{t}"',f'ff2_game_capture_alive "{a}"',f'ff2_game_capture_dome {DOME}','ff2_game_capture_dome','ff2_game_capture_time','ff2_game_capture_alive')
    cc.bots(6)
    if RAIDS: x(1,'ff2_game_raids 1')
    for _ in range(4):
        b,p=cc.round()
        if b: break
    return b,p
def few(m):
    print(f'== {m}  time "0"  alive "3", players die until 3 are left',time.strftime('%T'),flush=True); b,p=start(m,'0','3'); show(x(1,'cc_point'))
    for c in [c for c,(tm,g) in p.items() if g=='-'][:-2]: x(.5,f'cc_kill {c} {b}')
    show(x(3,'cc_point'),r'TEST\] (point|time|tf_)')
def blitz(m,v):
    global RAIDS
    print(f'== {m}  Blitzkrieg with pointtime {v}',time.strftime('%T'),flush=True); cc.put(f'blitz_{v}.txt','configs/freak_fortress_2/cc_blitz.cfg'); cc.put('blitz_list.cfg',cc.L)
    RAIDS=1; b,p=start(m,'n*15 + 60','n/5'); RAIDS=0; show(x(.5,'cc_point')); show(x(12,'echo'))
    m_=[c for c,(tm,g) in p.items() if g=='-' and tm==2][0]; print('   - a player stands on the point'); show(x(10,f'cc_stand {m_}')); show(x(1,'cc_point'))
def run(m,t,a,wait=25):
    print(f'== {m}  time "{t}"  alive "{a}"',time.strftime('%T'),flush=True); b,p=start(m,t,a)
    show(x(.5,'cc_point')); m_=[c for c,(tm,g) in p.items() if g=='-' and tm==2][0]
    show(x(wait,'echo')); show(x(.5,'cc_point')); print('   - a player stands on the point'); show(x(8,f'cc_stand {m_}')); show(x(1,'cc_point'))
if __name__=='__main__':
    import signal; signal.signal(signal.SIGTERM,signal.default_int_handler); signal.signal(signal.SIGINT,signal.default_int_handler)
    lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX)
    smx=os.environ.get('SMX'); K='keep-point-'+C[:4]
    S.run(f"docker exec {C} cat {T}/{cc.P} > {K}",shell=True,check=True); assert os.path.getsize(K)>20
    S.run(f'docker exec {C} cat {T}/{cc.L} > {K}-list',shell=True,check=True); assert os.path.getsize(K+'-list')>20
    try:
        cc.put('cc_test.smx','plugins/cc_test.smx')
        if smx: cc.put(smx,cc.P); x(2,'sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2')
        for m in sys.argv[1:]:
            if m.startswith('blitz='): blitz(*m[6:].split(':')); continue
            if m=='dome': DOME=90; run('vsh_distillery','0','0',12); DOME=0; continue
            if m=='few': few('vsh_distillery'); continue
            run(m,'0','0'); smx or run(m,'20','0',30)
    finally:
        if smx: cc.put(K,cc.P)
        cc.put(K+'-list',cc.L)
        S.run(['docker','exec',C,'sh','-c',f'rm -f {T}/plugins/cc_test.smx {T}/configs/freak_fortress_2/cc_blitz.cfg'])
        x(3,'sm plugins unload cc_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','ff2_game_capture_time "n*15 + 60"','ff2_game_capture_alive "n/5"','ff2_game_raids 0.02','ff2_game_capture_dome 0','tf_bot_quota 0','bot_kick all','changelevel arena_lumberyard')
        print(S.run(['docker','exec','-w',T,C,'md5sum',cc.P,cc.L],capture_output=True,text=True).stdout,S.run(['md5sum',K,K+'-list'],capture_output=True,text=True).stdout,'RESTORED',flush=True)
