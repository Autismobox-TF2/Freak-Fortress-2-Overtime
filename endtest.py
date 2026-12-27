"""endtest.py before|after ...: errors of the ability plugins when the server stops during a round, or only FF2 is unloaded. FF2_SERVER as in cc.py. Puts the plugins back"""
import os
D=os.environ.get('SMXDIR','smx/')
import cc,re,subprocess as S,sys,time,fcntl
x=cc.x; C=cc.C; T=cc.T; F=sorted(os.listdir(D+'end-before')); K=f'keep-end-{C[:4]}/'
def sh(c): return S.run(['docker','exec',C,'sh','-c',c],capture_output=True,text=True).stdout
def show(n):
    e=cc.errs()[n-1:]; print('   exceptions:',sum('Exception' in l for l in e)); w={}
    for i,l in enumerate(e):
        if 'Exception' in l: k=' | '.join(re.sub(r'^L .*?\[SM\]\s*','',q) for q in e[i:i+7] if re.search(r'Exception|Blaming|Line',q)); w[k]=w.get(k,0)+1
    for k,v in w.items(): print('    ',v,'x',k[:330])
    sys.stdout.flush()
def up():
    for _ in range(40):
        if 'hostname' in x(1,'status'): return
        time.sleep(3)
    print('NOT UP')
def ready(n=60):
    for _ in range(n):
        if 'Filename' in x(2,'sm plugins info end_look'): return
        time.sleep(3)
    sys.exit('the server does not answer')
def play():
    x(6,'tf_bot_quota 0','changelevel arena_lumberyard'); ready(); x(1,'sm plugins unload cc_test','sm plugins load cc_test'); cc.bots(6); b,p=cc.round(); time.sleep(3); return b
def look(b): print('  ','\n   '.join(l[:150] for l in x(.6,f'el_look {b}').split('\n') if '[TEST]' in l),flush=True)
AB=[f for f in F if f!='freak_fortress_2.smx']
def go(b):
    print('#####',b,time.strftime('%T'),flush=True)
    for f in F: cc.put(f'{D}end-{b}/{f}','plugins/'+f)
    cc.put('pcfg/cc_end.cfg','configs/freak_fortress_2/cc_end.cfg'); cc.put('pcfg/list_end.cfg',cc.L)
    un=lambda l:[f'sm plugins unload {f[:-4]}' for f in l]; ld=[f'sm plugins load {f[:-4]}' for f in F]
    x(3,*un(F),*ld)
    if len(sys.argv)<2: return
    for name,slot,first in (('FF2 stops first, normal',0,1),('FF2 stops first, rage_slow_time going',11,1),('FF2 stops first, rage_dodge_hitscan going',12,1),('FF2 stops first, rage_matrix_attack going',13,1),('only the ability plugins stop, rage_slow_time going',11,0)):
        c=play(); assert c,'no round, the server does not answer'; print('--',name); look(c)
        if slot: x(.5,f'cc_slot {c} {slot}'); look(c)
        n=len(cc.errs())
        if first: x(2,*un(['freak_fortress_2.smx']))
        x(2,*un(AB)); look(c); show(n); x(1,'host_timescale 1'); x(3,*un(F),*ld)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX); os.makedirs(K,exist_ok=True)
for f in F: S.run(f'docker exec {C} cat {T}/plugins/{f} > {K}{f}',shell=True,check=True); assert os.path.getsize(K+f)>1000
S.run(f'docker exec {C} cat {T}/{cc.L} > keep-endlist-{C[:4]}',shell=True,check=True); assert os.path.getsize(f'keep-endlist-{C[:4]}')>20
try:
    cc.put('cc_test.smx','plugins/cc_test.smx'); cc.put('smx/end_look.smx','plugins/end_look.smx'); x(1,'sm plugins load end_look')
    ready()
    for b in sys.argv[1:]: go(b)
finally:
    for f in F: cc.put(K+f,'plugins/'+f)
    sh(f'rm -f {T}/plugins/cc_test.smx {T}/plugins/end_look.smx {T}/configs/freak_fortress_2/cc_end.cfg')
    cc.put(f'keep-endlist-{C[:4]}',cc.L); x(3,'host_timescale 1','sm plugins unload cc_test','sm plugins unload end_look',*[f'sm plugins unload {f[:-4]}' for f in F],*[f'sm plugins load {f[:-4]}' for f in F],'ff2_game_raids 0.02','bot_kick all','changelevel arena_lumberyard')
    a=sh(f'cd {T}/plugins; md5sum '+' '.join(F)); k=S.run(f'cd {K}; md5sum '+' '.join(F),shell=True,capture_output=True,text=True).stdout; print('list',sh(f'cat {T}/{cc.L}')==open(f'keep-endlist-{C[:4]}').read(),'same files:',a==k,'RESTORED',flush=True)
