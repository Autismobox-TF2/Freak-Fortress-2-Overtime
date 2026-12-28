"""sndtest.py before after : a sound from an empty player slot, and from a robot boss. FF2_SERVER as in cc.py. Puts the server back"""
import cc,os,re,subprocess as S,sys,time,fcntl
x=cc.x; C=cc.C; T=cc.T; F={'core':cc.P,'minion':cc.M}; K=f'keep-snd-{C[:4]}-'
def sh(c): return S.run(['docker','exec',C,'sh','-c',c],capture_output=True,text=True).stdout
def ready(n=60):
    for _ in range(n):
        if 'Filename' in x(2,'sm plugins info snd_test'): return
        time.sleep(3)
    sys.exit('the server does not answer')
def go(b):
    print('#####',b,time.strftime('%T'),flush=True)
    for k,p in F.items(): cc.put(f'smx/snd-{b}-{k}.smx',p)
    cc.put('cfg/cc_robot.cfg','configs/freak_fortress_2/cc_robot.cfg'); cc.put('pcfg/list_robot.cfg',cc.L)
    x(3,'sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2'); x(6,'tf_bot_quota 0','changelevel arena_lumberyard'); ready()
    x(2,'sm plugins unload cc_test','sm plugins load cc_test','sm plugins unload snd_test','sm plugins load snd_test'); cc.bots(6); boss,p=cc.round(); assert boss; time.sleep(3)
    for i in range(6):
        n=len(cc.errs())
        x(1,'bot_kick all','sv_cheats 1',*[f'bot -team red -class {c}' for c in ('heavyweapons','pyro','medic','scout','engineer','heavyweapons','pyro')],'bot -team blue -class soldier'); x(8,'mp_waitingforplayers_cancel 1'); x(12,'bot_forceattack 1','bot_forceattack2 0')
        how=('changelevel arena_lumberyard','bot_kick all')[i%2]; x(4,how); ready()
        e=[re.sub(r'^L .*?\[SM\]\s*','',l)[:150] for l in cc.errs()[n-1:] if re.search('Exception|Blaming|\\] Line|::',l)]; w={}
        for l in e: w[l]=w.get(l,0)+1
        print('  ',i+1,how,'errors:',sum('Exception' in l for l in e),w,flush=True)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX); A={**F,'list':cc.L}
for k,p in A.items(): S.run(f'docker exec {C} cat {T}/{p} > {K}{k}',shell=True,check=True); assert os.path.getsize(K+k)>20
try:
    cc.put('cc_test.smx','plugins/cc_test.smx'); cc.put('smx/snd_test.smx','plugins/snd_test.smx'); x(1,'sm plugins load snd_test')
    for b in sys.argv[1:]: go(b)
finally:
    for k,p in A.items(): cc.put(K+k,p)
    sh(f'rm -f {T}/plugins/cc_test.smx {T}/plugins/snd_test.smx {T}/configs/freak_fortress_2/cc_robot.cfg')
    x(3,'sm plugins unload cc_test','sm plugins unload snd_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','ff2_game_raids 0.02','bot_kick all','changelevel arena_lumberyard')
    print('same files:',all(sh(f'md5sum < {T}/{p}')==S.run(f'md5sum < {K}{k}',shell=True,capture_output=True,text=True).stdout for k,p in A.items()),'RESTORED',flush=True)
