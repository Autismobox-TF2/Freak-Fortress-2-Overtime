"""endtest.py before|after ...: errors of the ability plugins when the server stops during a round, or only FF2 is unloaded. FF2_SERVER as in cc.py. Puts the plugins back"""
import cc,os,re,subprocess as S,sys,time,fcntl
x=cc.x; C=cc.C; T=cc.T; F=sorted(os.listdir('smx/end-before')); K='keep-end/'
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
def play():
    x(6,'tf_bot_quota 0','changelevel arena_lumberyard'); time.sleep(5); x(1,'sm plugins unload cc_test','sm plugins load cc_test'); cc.bots(6); b,p=cc.round(); time.sleep(3); return b
def go(b):
    print('#####',b,time.strftime('%T'),flush=True)
    for f in F: cc.put(f'smx/end-{b}/{f}','plugins/'+f)
    x(3,*[f'sm plugins unload {f[:-4]}' for f in F],*[f'sm plugins load {f[:-4]}' for f in F]); play()
    print('-- FF2 is unloaded, then the ability plugins'); n=len(cc.errs()); x(3,'sm plugins unload freak_fortress_2'); x(3,*[f'sm plugins unload {f[:-4]}' for f in F if f!='freak_fortress_2.smx']); show(n)
    x(3,*[f'sm plugins load {f[:-4]}' for f in F]); play()
    print('-- the ability plugins are unloaded, with FF2 still there'); n=len(cc.errs()); x(3,*[f'sm plugins unload {f[:-4]}' for f in F if f!='freak_fortress_2.smx']); show(n)
    x(3,*[f'sm plugins load {f[:-4]}' for f in F]); play()
    print('-- the map changes during the round'); n=len(cc.errs()); x(6,'changelevel arena_lumberyard'); show(n)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX); os.makedirs('keep-end',exist_ok=True)
for f in F: S.run(f'docker exec {C} cat {T}/plugins/{f} > {K}{f}',shell=True,check=True); assert os.path.getsize(K+f)>1000
try:
    cc.put('cc_test.smx','plugins/cc_test.smx')
    for b in sys.argv[1:]: go(b)
finally:
    for f in F: cc.put(K+f,'plugins/'+f)
    sh(f'rm -f {T}/plugins/cc_test.smx')
    x(3,'sm plugins unload cc_test',*[f'sm plugins unload {f[:-4]}' for f in F],*[f'sm plugins load {f[:-4]}' for f in F],'ff2_game_raids 0.02','bot_kick all','changelevel arena_lumberyard')
    a=sh(f'cd {T}/plugins; md5sum '+' '.join(F)); k=S.run('cd keep-end; md5sum '+' '.join(F),shell=True,capture_output=True,text=True).stdout; print('same files:',a==k,'RESTORED',flush=True)
