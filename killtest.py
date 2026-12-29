"""killtest.py before after : abilities for a kill that hurt a dying player. FF2_SERVER as in cc.py. Puts the server back"""
import cc,os,re,subprocess as S,sys,time,fcntl
x=cc.x; C=cc.C; T=cc.T; F={'core':cc.P,**{k:f'plugins/ff2r_{k}_abilities.smx' for k in ('attack','trigger','default')}}; K=f'keep-kill-{C[:4]}-'
B=['k_chain','k_two','k_suicide','k_none','k_streak']
def sh(c): return S.run(['docker','exec',C,'sh','-c',c],capture_output=True,text=True).stdout
def ready(n=60):
    for _ in range(n):
        if 'Filename' in x(2,'sm plugins info kill_test'): return
        time.sleep(3)
    sys.exit('the server does not answer')
def case(name,cfg,weak,feign=0,after=False):
    x(1,'mp_restartgame_immediate 1'); time.sleep(3); b,p=cc.round(); time.sleep(2); cc.make(b,cfg); p=cc.players()[2]
    v=[c for c,(t,g) in p.items() if g=='-' and t==2][0]
    if feign: x(2,f'cc_class {v} 8')
    n=len(cc.errs()); print(f'-- {name}: {sum(t==2 for t,g in p.values())} enemies, {weak} of them weak'); cc.test(1.5,f'kt_go {b} {v} {weak} {feign}')
    if after: cc.test(1,f'kt_after {b} {v}')
    e=[l for l in cc.errs()[n-1:] if 'Exception' in l]; print('   errors:',len(e),*{re.sub(r'^L .*?\[SM\]\s*','',l)[:120] for l in e},flush=True)
def go(w):
    print('#####',w,time.strftime('%T'),flush=True)
    for k,p in F.items(): cc.put(f'smx/kill-{w}-{k}.smx',p)
    for b in B: cc.put(f'kcfg/{b}.cfg',f'configs/freak_fortress_2/{b}.cfg')
    cc.put('kcfg/list.cfg',cc.L)
    x(3,'sm plugins unload freak_fortress_2','sm plugins unload kill_test','sm plugins load kill_test','sm plugins load freak_fortress_2'); x(6,'tf_bot_quota 0','changelevel arena_lumberyard'); ready()
    x(2,'sm plugins unload cc_test','sm plugins load cc_test'); cc.bots(int(os.environ.get('BOTS','20')))
    case('no ability that hurts','k_none',0,after=True)
    case('chain lightning, one enemy can die','k_chain',0,after=True)
    case('chain lightning, 4 can die','k_chain',3)
    case('chain lightning, all can die','k_chain',30)
    case('two abilities, 4 can die','k_two',3)
    case('an ability that makes weak players kill themselves','k_suicide',3)
    case('chain lightning through a kill streak','k_streak',0)
    case('chain lightning through a kill streak, all can die','k_streak',30)
    case('a spy fakes their death','k_chain',0,1)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX); A={**F,'list':cc.L}
for k,p in A.items(): S.run(f'docker exec {C} cat {T}/{p} > {K}{k}',shell=True,check=True); assert os.path.getsize(K+k)>20
try:
    cc.put('cc_test.smx','plugins/cc_test.smx'); cc.put('smx/kill_test.smx','plugins/kill_test.smx'); x(1,'sm plugins load kill_test')
    for w in sys.argv[1:]: go(w)
finally:
    for k,p in A.items(): cc.put(K+k,p)
    sh(f'rm -f {T}/plugins/cc_test.smx {T}/plugins/kill_test.smx '+' '.join(f'{T}/configs/freak_fortress_2/{b}.cfg' for b in B))
    x(3,'sm plugins unload cc_test','sm plugins unload kill_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','ff2_game_raids 0.02','bot_kick all','changelevel arena_lumberyard')
    print('same files:',all(sh(f'md5sum < {T}/{p}')==S.run(f'md5sum < {K}{k}',shell=True,capture_output=True,text=True).stdout for k,p in A.items()),'RESTORED',flush=True)
