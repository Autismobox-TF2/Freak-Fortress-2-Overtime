"""wiped.py before|after... : pictures that end and wipe a newer one, and special_hit with a hit inside a hit. FF2_SERVER as in cc.py. Puts the server back"""
import cc,os,re,subprocess as S,sys,time,fcntl,signal
exec(open('pubs.inc').read())
x=cc.x; C=cc.C; T=cc.T; NEW='effects/water_warp'
AB={k:f'plugins/ff2r_{k}_abilities.smx' for k in('control','status','trigger','minion','effect')}; AB['core']=cc.P
BUILD={'before':{'core':'main-now','control':'main-control','status':'main-status','trigger':'main-trigger','minion':'main-minion','effect':'main-effect'},'after':{'core':'pics-core','control':'pics-control','status':'pics-status','trigger':'hit-trigger','minion':'refund-minion','effect':'main-effect'},'late-before':{'core':'main-now','trigger':'main-trigger','effect':'main-effect'},'late-after':{'core':'main-now','trigger':'late-trigger','effect':'late-effect'},'refund':{'core':'main-now','minion':'refund-minion'},'gray':{'core':'main-now','trigger':'interval-cap'},'medic2':{'core':'main-now','minion':'medic-minion'},'medic':{'core':'main-now','minion':'medic-minion'}}
CFG=('cc_pic', 'cc_sea', 'cc_hit', 'cc_late', 'cc_gray', 'cc_gray2', 'cc_wave', 'cc_wave2', 'cc_multi', 'cc_many2')
def src(c): return f'pcfg/{c}.cfg' if os.path.exists(f'pcfg/{c}.cfg') else f'cfg/{c}.cfg'
REAL=cc.make
def show(o): print('  ','\n   '.join(l[:200] for l in o.split('\n') if '[TEST]' in l),flush=True)
def say(s): print('--',s,flush=True)
def go(when):
    print('#####',when,time.strftime('%T'),flush=True)
    for k,n in BUILD[when].items(): cc.put(f'smx/{n}.smx',AB[k])
    if when=='medic2': cc.put('pcfg/list_wave2.cfg',cc.L)
    x(2,'sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2'); x(6,'changelevel arena_lumberyard'); time.sleep(4); x(1,'sm plugins unload cc_test','sm plugins load cc_test')
    cc.bots(6)
    for _ in range(4):
        b,p=cc.round()
        if b: break
    x(1,'bot_mimic 0','nb_stop 1','tf_bot_reevaluate_class_in_spawnroom 0')
    red=[c for c,(t,g) in p.items() if g=='-' and c!=b]; A,B=red[:2]
    cc.A,cc.B=A,B; mi=BUILD[when].get('minion'); real=REAL
    if mi: cc.ab=lambda p,fn: [n for n in pubs(f'smx/{mi}.smx') if n.endswith('.'+fn) or n==fn][0]
    def both(case,cfg):
        for tail in {'medic':('',),'medic2':('2',)}.get(when,('','2')):
            cc.make=lambda b,c,clear=True: real(b,c+tail if c==cfg else c,clear); print('--',case.__name__,'with the setting' if tail else 'without the setting',flush=True); case(b)
        cc.make=real
    if when.startswith('medic'): both(cc.medic_revives,'cc_wave'); return
    if when=='gray':
        TR='ff2r_trigger_abilities.smx'; cc.make(b,'cc_many2'); say('timed ability of 40 to 41 seconds')
        for n in (20,45): x(.6,f'cc_call {TR} FF2R_OnBossRemoved i{b}',f'cc_call {TR} FF2R_OnAliveChanged2 A0,0,{n-1},1 A0,0,{n-1},1 i4',f'cc_call {TR} FF2R_OnBossCreated i{b} b{b} i0','cc_used rage_cc_timed 0'); print(f'   {n} players alive, after 38 and 44 seconds'); time.sleep(37); show(x(1,'cc_used rage_cc_timed')); time.sleep(5); show(x(1,'cc_used rage_cc_timed'))
        return
    if when.startswith('late'):
        cc.make(b,'cc_late'); say('the boss kills A while its target is B, the picture comes 2 seconds later'); x(.2,f'cc_scr {A} none',f'cc_scr {B} none',f'cc_tgt {b} {B}'); x(.2,f'cc_kill {A} {b}'); time.sleep(1); show(x(.2,f'cc_scr {A}',f'cc_scr {B}')); time.sleep(1.5); show(x(.2,f'cc_scr {A}',f'cc_scr {B}'))
        time.sleep(5); D,G=red[2:4]; say('the killed player leaves during the delay'); x(.2,f'cc_scr {B} none',f'cc_tgt {b} {B}'); nm=re.search(rf'TEST\] {G} (.*?) class',cc.players()[3])[1]; x(.2,f'cc_kill {G} {b}',f'kick "{nm}"'); time.sleep(1.2); show(x(.2,f'cc_scr {B}')); time.sleep(1); show(x(.2,f'cc_scr {B}'))
        time.sleep(6); say('no kill, slot 12 for the normal target'); x(.2,f'cc_scr {B} none',f'cc_scr {D} none',f'cc_tgt {b} {B}'); show(x(.3,f'cc_slot {b} 12',f'cc_scr {B}',f'cc_scr {D}')); return
    both(cc.minion_refund,'cc_gray') if when=='refund' else None
    if when=='refund': return
    weak=[n for n in pubs(f"smx/{BUILD[when]['status']}.smx") if n.endswith('.CheckWaterWeakness')][0]
    cc.make(b,'cc_pic')
    for new in ('',NEW) if not os.environ.get('ONLY') else ():
        say('water weakness'+(', with a newer picture' if new else '')); show(x(1,f'cc_scr {b} none',f'cc_wet {b} "{weak}" {new}'))
    if os.environ.get('ONLY')=='swallow': pass
    for new in ('',NEW) if not os.environ.get('ONLY') else ():
        say('picture of a sound, 3 seconds'+(', with a newer picture' if new else '')); show(x(.5,f'cc_scr {A} none',f'cc_snd {b} sound_pic',f'cc_scr {A}')); new and show(x(.2,f'cc_scr {A} {new}')); time.sleep(4); show(x(.3,f'cc_scr {A}'))
    for new in ('',NEW) if os.environ.get('ONLY')!='hit' else ():
        say('swallow'+(', with a newer picture' if new else '')); x(.2,f'cc_scr {A} none',f'cc_slot {b} 31',f'cc_near {A} {b}',f'cc_move {A} -20'); show(x(.2,f'cc_state {A}',f'cc_state {b}',f'cc_scr {A}')); new and show(x(.2,f'cc_scr {A} {new}')); time.sleep(11); show(x(.3,f'cc_scr {A}'))
    if os.environ.get('ONLY')=='swallow': return
    say('aggressive setting: a death still takes any picture away'); x(.2,'ff2_aggressive_overlay 1'); show(x(.2,f'cc_scr {B} {NEW}',f'cc_hit {A} {b}')); x(.5,f'cc_kill {B} {b}'); time.sleep(1); show(x(.3,f'cc_scr {B}')); x(.2,'ff2_aggressive_overlay 0')
    x(.2,f'cc_scr {A} none',f'cc_scr {b} none'); cc.make(b,'cc_sea'); time.sleep(1); say('water arena that ends, one player with a newer picture'); show(x(.3,f'cc_scr {A}',f'cc_scr {A} {NEW}',f'cc_scr {b}')); cc.make(b,'cc_hit'); time.sleep(1); show(x(.3,f'cc_scr {A}',f'cc_scr {b}'))
    for t,pre,h in (('a hit',f'cc_nest {A} 0',''),('a hit on an enemy who has the condition',f'cc_nest {A} 0','1'),('a hit, and another plugin hurts the enemy in the middle and gives the condition',f'cc_nest {A} 24','')):
        say(t); x(.2,pre,'cc_used cc_without 0','cc_used cc_with 0'); show(x(.5,f'cc_hit {A} {b} {h}','cc_used cc_without','cc_used cc_with'))
    x(.2,f'cc_nest {A} 0')
    for t,h in (("another plugin gives a hit to the boss",''),("another plugin gives a hit to the boss, the enemy has the condition",'1')):
        say(t); x(.2,'cc_used cc_without 0','cc_used cc_with 0'); show(x(.5,f'cc_give {A} {b} {h}','cc_used cc_without','cc_used cc_with'))
signal.signal(signal.SIGTERM,signal.default_int_handler)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX)
keep={**AB,'list':cc.L}; K=f'keep-pics-{C[:4]}-'
for k,p in keep.items(): S.run(f'docker exec {C} cat {T}/{p} > {K}{k}',shell=True,check=True); assert os.path.getsize(K+k)>20
try:
    cc.put('cc_test.smx','plugins/cc_test.smx'); cc.put('pcfg/list.cfg',cc.L)
    for c in CFG: cc.put(src(c),f'configs/freak_fortress_2/{c}.cfg')
    for w in sys.argv[1:]: go(w)
finally:
    for k,p in keep.items(): cc.put(K+k,p)
    S.run(['docker','exec',C,'sh','-c',f'cd {T}; rm -f plugins/cc_test.smx '+' '.join(f'configs/freak_fortress_2/{c}.cfg' for c in CFG)])
    x(3,'sm plugins unload cc_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','nb_stop 0','ff2_aggressive_overlay 0','ff2_game_raids 0.02','tf_bot_quota 0','bot_kick all','changelevel arena_lumberyard')
    print(S.run(['docker','exec','-w',T,C,'md5sum',*keep.values()],capture_output=True,text=True).stdout,S.run(['md5sum',*[K+k for k in keep]],capture_output=True,text=True).stdout,'RESTORED',flush=True)
