"""wiped.py before|after... : pictures that end and wipe a newer one, and special_hit with a hit inside a hit. FF2_SERVER as in cc.py. Puts the server back"""
import cc,os,re,subprocess as S,sys,time,fcntl,signal
exec(open('pubs.inc').read())
x=cc.x; C=cc.C; T=cc.T; NEW='effects/water_warp'
AB={k:f'plugins/ff2r_{k}_abilities.smx' for k in('control','status','trigger')}; AB['core']=cc.P
BUILD={'before':{'core':'main-now','control':'main-control','status':'main-status','trigger':'main-trigger'},'after':{'core':'pics-core','control':'pics-control','status':'pics-status','trigger':'hit-trigger'}}
CFG=('cc_pic','cc_sea','cc_hit')
def show(o): print('  ','\n   '.join(l[:200] for l in o.split('\n') if '[TEST]' in l),flush=True)
def say(s): print('--',s,flush=True)
def go(when):
    print('#####',when,time.strftime('%T'),flush=True)
    for k,p in AB.items(): cc.put(f'smx/{BUILD[when][k]}.smx',p)
    x(2,'sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2'); x(6,'changelevel arena_lumberyard'); time.sleep(4); x(1,'sm plugins unload cc_test','sm plugins load cc_test')
    cc.bots(6)
    for _ in range(4):
        b,p=cc.round()
        if b: break
    x(1,'bot_mimic 0','nb_stop 1','tf_bot_reevaluate_class_in_spawnroom 0')
    red=[c for c,(t,g) in p.items() if g=='-' and c!=b]; A,B=red[:2]
    weak=[n for n in pubs(f"smx/{BUILD[when]['status']}.smx") if n.endswith('.CheckWaterWeakness')][0]
    cc.make(b,'cc_pic')
    for new in ('',NEW):
        say('water weakness'+(', with a newer picture' if new else '')); show(x(1,f'cc_scr {b} none',f'cc_wet {b} "{weak}" {new}'))
    for new in ('',NEW):
        say('picture of a sound, 3 seconds'+(', with a newer picture' if new else '')); show(x(.5,f'cc_scr {A} none',f'cc_snd {b} sound_pic',f'cc_scr {A}')); new and show(x(.2,f'cc_scr {A} {new}')); time.sleep(4); show(x(.3,f'cc_scr {A}'))
    for new in ('',NEW):
        say('swallow'+(', with a newer picture' if new else '')); x(.2,f'cc_scr {A} none',f'cc_near {A} {b}',f'cc_slot {b} 5'); time.sleep(2); show(x(.2,f'cc_scr {A}')); new and show(x(.2,f'cc_scr {A} {new}')); time.sleep(5); show(x(.3,f'cc_scr {A}'))
    say('aggressive setting: a death still takes any picture away'); x(.2,'ff2_aggressive_overlay 1'); show(x(.2,f'cc_scr {B} {NEW}',f'cc_hit {A} {b}')); x(.5,f'cc_kill {B} {b}'); time.sleep(1); show(x(.3,f'cc_scr {B}')); x(.2,'ff2_aggressive_overlay 0')
    cc.make(b,'cc_sea'); time.sleep(1); say('water arena that ends, one player with a newer picture'); show(x(.3,f'cc_scr {A}',f'cc_scr {A} {NEW}',f'cc_scr {b}')); cc.make(b,'cc_hit'); time.sleep(1); show(x(.3,f'cc_scr {A}',f'cc_scr {b}'))
    for t,pre,h in (('a hit',f'cc_nest {A} 0',''),('a hit on an enemy who has the condition',f'cc_nest {A} 0','1'),('a hit, and another plugin hurts the enemy in the middle and gives the condition',f'cc_nest {A} 24','')):
        say(t); x(.2,pre,'cc_used cc_without 0','cc_used cc_with 0'); show(x(.5,f'cc_hit {A} {b} {h}','cc_used cc_without','cc_used cc_with'))
signal.signal(signal.SIGTERM,signal.default_int_handler)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
keep={**AB,'list':cc.L}; K=f'keep-pics-{C[:4]}-'
for k,p in keep.items(): S.run(f'docker exec {C} cat {T}/{p} > {K}{k}',shell=True,check=True); assert os.path.getsize(K+k)>20
try:
    cc.put('cc_test.smx','plugins/cc_test.smx'); cc.put('pcfg/list.cfg',cc.L)
    for c in CFG: cc.put(f'pcfg/{c}.cfg',f'configs/freak_fortress_2/{c}.cfg')
    for w in sys.argv[1:]: go(w)
finally:
    for k,p in keep.items(): cc.put(K+k,p)
    S.run(['docker','exec',C,'sh','-c',f'cd {T}; rm -f plugins/cc_test.smx '+' '.join(f'configs/freak_fortress_2/{c}.cfg' for c in CFG)])
    x(3,'sm plugins unload cc_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','nb_stop 0','ff2_aggressive_overlay 0','ff2_game_raids 0.02','tf_bot_quota 0','bot_kick all','changelevel arena_lumberyard')
    print(S.run(['docker','exec','-w',T,C,'md5sum',*keep.values()],capture_output=True,text=True).stdout,S.run(['md5sum',*[K+k for k in keep]],capture_output=True,text=True).stdout,'RESTORED',flush=True)
