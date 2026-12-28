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
    x(3,'sm plugins unload freak_fortress_2','sm plugins unload snd_test','sm plugins load snd_test','sm plugins load freak_fortress_2'); x(6,'tf_bot_quota 0','changelevel arena_lumberyard'); ready()
    x(2,'sm plugins unload cc_test','sm plugins load cc_test'); cc.bots(6); boss,p=cc.round(); assert boss; time.sleep(3)
    al=[c for c,(t,g) in p.items() if g=='-' and t==2][0]
    for who,slot in (('an empty slot',20),('a player',al),('the robot boss',boss)):
        for ch,snd in ((2,'vo/soldier_battlecry01.mp3'),(6,'vo/intel_enemydropped.mp3'),(1,'weapons/shotgun_shoot.wav')):
            n=len(cc.errs()); o=x(1.5,f'st_play {al} "{snd}" {slot} {ch}'); assert '[TEST] sound' in o
            e=[re.sub(r'^L .*?\[SM\]\s*','',l)[:150] for l in cc.errs()[n-1:] if re.search('Exception|Blaming|::',l)]
            print(f'   {snd} on channel {ch} from {who}:',sum('Exception' in l for l in e),'errors',*['\n      '+l for l in e],flush=True)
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
