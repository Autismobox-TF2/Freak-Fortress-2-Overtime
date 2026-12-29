"""starttest.py before after : how often "special_start" starts its slots. FF2_SERVER as in cc.py. Puts the server back"""
import cc,os,re,subprocess as S,sys,time,fcntl
x=cc.x; C=cc.C; T=cc.T; F={'core':cc.P,**{k:f'plugins/ff2r_{k}_abilities.smx' for k in ('trigger','default','attack','weapon')}}; K=f'keep-start-{C[:4]}-'; ONE=os.environ.get('ONE')  # path of another boss, to see only its rounds
def sh(c): return S.run(['docker','exec',C,'sh','-c',c],capture_output=True,text=True).stdout
def ready(n=60):
    for _ in range(n):
        if 'Filename' in x(2,'sm plugins info start_test'): return
        time.sleep(3)
    sys.exit('the server does not answer')
def show(o): print('\n'.join('   '+l for l in o.split('\n') if '[TEST]' in l and not re.search('OnCapEnabled|round=|class ',l)),flush=True)
def start(name,lst):
    cc.put(f'scfg/{lst}.cfg',cc.L); x(6,'tf_bot_quota 0','changelevel arena_lumberyard'); ready(); x(2,'sm plugins unload cc_test','sm plugins load cc_test')
    for r in (1,2):
        print('--',name,'round',r,flush=True)
        if r==1: cc.bots(6); x(.5,'mp_waitingforplayers_cancel 1')
        else: x(.5,'mp_restartgame_immediate 1')
        o=''
        for _ in range(12):
            o+=x(4,'st_weapon')
            if re.search(r'the round starts, waiting 0[\s\S]*boss \d',o): break
        show(o+x(6,'st_weapon'))
def go(w):
    print('#####',w,time.strftime('%T'),flush=True); n=len(cc.errs())
    for k,p in F.items(): cc.put(f'smx/start-{w}-{k}.smx',p)
    cc.put('scfg/list_all.cfg',cc.L); x(3,'sm plugins unload freak_fortress_2','sm plugins unload start_test','sm plugins load start_test','sm plugins load freak_fortress_2')
    if ONE: start(ONE,'list_one'); return
    start('test boss','list_all')
    print('-- a second round start event during the round'); show(x(4,'st_mark','st_again'))
    r,b,p,o=cc.players(); v=[c for c,(t,g) in p.items() if g=='-'][0]; nm=re.search(rf'TEST\] {v} (.*?) class',o)[1]
    print('-- player',v,'becomes a boss during the round'); show(x(6,'st_mark',f'ff2_makeboss "{nm}" "#0"','st_weapon'))
    start('Dodgeballboss','list_dodge')
    e=[l for l in cc.errs()[n-1:] if 'Exception' in l]; print('   errors:',len(e),*{re.sub(r'^L .*?\[SM\]\s*','',l)[:140] for l in e},flush=True)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX); A={**F,'list':cc.L}
for k,p in A.items(): S.run(f'docker exec {C} cat {T}/{p} > {K}{k}',shell=True,check=True); assert os.path.getsize(K+k)>20
try:
    cc.put('scfg/s_all.cfg','configs/freak_fortress_2/s_all.cfg'); cc.put('../dodge/dodgeballboss.cfg','configs/freak_fortress_2/dodgeballboss.cfg')
    if ONE: N=os.path.basename(ONE)[:-4]; cc.put(ONE,f'configs/freak_fortress_2/{N}.cfg'); open('scfg/list_one.cfg','w').write('"Freak Fortress 2"\n{\n\t"%s"\t""\n}\n'%N)
    cc.put('cc_test.smx','plugins/cc_test.smx'); cc.put('smx/start_test.smx','plugins/start_test.smx'); x(1,'sm plugins load start_test')
    for w in sys.argv[1:]: go(w)
finally:
    for k,p in A.items(): cc.put(K+k,p)
    if ONE: sh(f'rm -f {T}/configs/freak_fortress_2/{os.path.basename(ONE)}')
    sh(f'rm -f {T}/plugins/cc_test.smx {T}/plugins/start_test.smx {T}/configs/freak_fortress_2/s_all.cfg {T}/configs/freak_fortress_2/dodgeballboss.cfg')
    x(3,'sm plugins unload cc_test','sm plugins unload start_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','ff2_game_raids 0.02','bot_kick all','changelevel arena_lumberyard')
    print('same files:',all(sh(f'md5sum < {T}/{p}')==S.run(f'md5sum < {K}{k}',shell=True,capture_output=True,text=True).stdout for k,p in A.items()),'RESTORED',flush=True)
