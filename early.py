"""early.py before|after ...: a player who is still joining sends team commands during a round. FF2_SERVER as in cc.py. Puts the plugins back"""
import cc,os,re,subprocess as S,sys,time,fcntl
x=cc.x; C=cc.C; T=cc.T; F={'core':cc.P,'minion':cc.M,'weapon':cc.AB['weapon']}
def sh(c): return S.run(['docker','exec',C,'sh','-c',c],capture_output=True,text=True).stdout
def go(b):
    print('#####',b,time.strftime('%T'),flush=True)
    for k,p in F.items(): cc.put(f'smx/early-{b}-{k}.smx',p)
    x(3,'sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2'); x(6,'tf_bot_quota 0','changelevel arena_lumberyard'); time.sleep(5)
    x(1,'sm plugins unload cc_test','sm plugins load cc_test','sm plugins unload early_test','sm plugins load early_test'); cc.bots(6); boss,p=cc.round(); time.sleep(3)
    for n in ('minion','weapon'): print('  ',re.findall(r'Status: .*',x(1,f'sm plugins info ff2r_{n}_abilities'))[:1])
    n=len(cc.errs()); o=x(4,'et_on 1','bot -team red -class scout','et_on 0'); print('  ','\n   '.join(l[:150] for l in o.split('\n') if '[TEST]' in l))
    e=cc.errs()[n-1:]; print('   errors:',sum('Exception' in l for l in e)); print('   ','\n    '.join(sorted({re.sub(r'^L .*?\[SM\]\s*','',l) for l in e if re.search(r'Exception|::|Blaming',l)})))
    a=[c for c,(t,g) in p.items() if g=='-' and t==2][0]; n=len(cc.errs())
    for c in (f'et_as {a} "jointeam blue"',f'et_as {boss} "jointeam red"',f'et_as {boss} "spectate"',f'et_as {a} "spectate"'): cc.test(1,c)
    print('   errors in game:',sum('Exception' in l for l in cc.errs()[n-1:]),flush=True)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX); K='keep-early-'
for k,p in F.items(): S.run(f'docker exec {C} cat {T}/{p} > {K}{k}',shell=True,check=True); assert os.path.getsize(K+k)>1000
try:
    cc.put('cc_test.smx','plugins/cc_test.smx'); cc.put('smx/early_test.smx','plugins/early_test.smx')
    for b in sys.argv[1:]: go(b)
finally:
    for k,p in F.items(): cc.put(K+k,p)
    sh(f'rm -f {T}/plugins/cc_test.smx {T}/plugins/early_test.smx')
    x(3,'sm plugins unload cc_test','sm plugins unload early_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','ff2_game_raids 0.02','bot_kick all','changelevel arena_lumberyard')
    print(sh(f'cd {T}; md5sum '+' '.join(F.values())),S.run('md5sum keep-early-*',shell=True,capture_output=True,text=True).stdout,'RESTORED',flush=True)
