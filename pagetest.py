"""pagetest.py before after : all pages of the boss menu with long descriptions, with a bot. FF2_SERVER as in cc.py. Puts the server back"""
import cc,os,re,subprocess as S,sys,time,fcntl
x=cc.x; C=cc.C; T=cc.T; F={'core':cc.P}; K=f'keep-page-{C[:4]}-'; CF='configs/freak_fortress_2'
def sh(c): return S.run(['docker','exec',C,'sh','-c',c],capture_output=True).stdout.decode('utf8','replace')
def ready(n=60):
    for _ in range(n):
        if 'Filename' in x(2,'sm plugins info page_test'): return
        time.sleep(3)
    sys.exit('the server does not answer')
def h(n):
    b=open(f'smx/page-{n}-core.smx','rb').read(); sys.path.insert(0,'.'); 
    import importlib.util as U,types; m=types.ModuleType('p'); exec(open('pubs.inc').read(),m.__dict__); p=m.pubs(f'smx/page-{n}-core.smx')
    f=lambda s:next((q for q in p if q.endswith('.'+s) or q==s),'none'); return f('BossMenuH'),f('PartyDescMenuH'),f('CreatePartyH'),f('PartyMenuH'),f('PartyInviteH'),f('Weapons_ChangeMenuH')
D=re.compile(r'"?\bdescription(_[a-z]+)?"?\s+"((?:[^"\\]|\\.)*)"')
def texts(t):
    t=re.sub(r'(?m)^\s*//.*$','',t); return {(a or '_en')[1:]:b.replace('\\n','\n').replace('\\t','\t').replace("\\\"",'"') for a,b in D.findall(t)}
def sm(t):
    s=n=0
    for c in t.encode():
        if c not in b' \n\t\r': s=(s*31+c)%1000003; n+=1
    return n,s
raw=sh(f'cd {T}/{CF}; for f in $(find . -name "*.cfg"); do echo "@@@$f"; cat $f; echo; done'); cfg={}
for p in raw.split('@@@')[1:]:
    f,t=p.split('\n',1); 
    if re.search(r'"?\bname',t) and D.search(t): cfg[f[2:-4]]=t
L=sorted(cfg,key=lambda f:-max(map(len,texts(cfg[f]).values()))); pick=L[:60]+[f for f in L[60:] if 'companion' in cfg[f]][:15]+[f for f in L if 'asuna' in f]; pick=list(dict.fromkeys(pick))
own={'cc_long':'cfg/cc_long.cfg','cc_long2':'cfg/cc_long2.cfg','cc_none':'cfg/cc_none.cfg','asuna':'cfg/page_asuna.cfg','asuna_duo':'../batches/15/asuna_duo.cfg',}
for f in own: cfg[f]=open(own[f]).read()
pick=list(dict.fromkeys([*own,*pick])); open('pcfg/list_page.cfg','w').write('"Freak Fortress 2"\n{\n'+''.join(f'\t"{f}"\t""\n' for f in pick)+'}\n')
print(len(pick),'bosses, longest descriptions',[max(len(v.encode()) for v in [*texts(cfg[f]).values(),'']) for f in pick[:12]])
def go(b):
    print('#####',b,time.strftime('%T'),flush=True); cc.put(f'smx/page-{b}-core.smx',cc.P)
    for f in own: cc.put(own[f],f'{CF}/{f}.cfg')
    cc.put('pcfg/list_page.cfg',cc.L)
    x(3,'sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2'); x(6,'tf_bot_quota 0','changelevel arena_lumberyard'); ready()
    a,d,cp,pm,pi,wm=h(b); x(2,'sm plugins unload page_test','sm plugins load page_test',f'pt_handler "{a}" "{d}"','sm_flood_time 0','sv_cheats 1','tf_allow_server_hibernation 0','bot -team red -class soldier','bot -team red -class soldier'); time.sleep(2)
    who=int(re.search(r'TEST\] (\d+)',x(1,'cc_who'))[1]); ids=dict((int(i),n.strip()) for i,n in re.findall(r'(?m)^#(\d+) (.*)$',x(2,'ff2_boss'))); print('  ',len(ids),'bosses loaded, bot',who,'handlers',a,d); n0=len(cc.errs())
    names={}
    for f in pick:
        m=re.search(r'"?\bname(?:_en)?"?\s+"([^"]*)"',cfg[f]); names.setdefault(m[1] if m else f,f)
    if os.environ.get('DUO'):
        I={n:i for i,n in ids.items()}; i=next(q for n,q in I.items() if 'Asuna (DUO)' in n); x(1,'ff2_pref_blacklist 4','ff2_game_ranks 2'); x(1,f'pt_go {who} en 0 {i} {i}')
        for _ in range(3): print('  '+'\n   '.join(l for l in re.sub(r'\n\[TEXT\] ','\n      ',x(1,f'pt_step {who} 6')).split('\n') if l.startswith('      ')),flush=True)
        return
    for mode in ('ff2_pref_blacklist -1;ff2_game_ranks 0','ff2_pref_blacklist 4;ff2_game_ranks 2'):
        x(1,*mode.split(';'))
        for lang in ('en','ru'):
            o='';top=max(ids)
            for i in range(0,top+1,20): o+=x(2,f'pt_go {who} {lang} 0 {i} {min(i+19,top)}')
            R=re.findall(r'\[SUM\] #(\d+) pages (\d+) longest (\d+) cut (\d+) bytes (\d+) sum (\d+)',o); cut=[ids[int(r[0])] for r in R if int(r[3])]; lost=[]; un=0
            for r in R:
                w=ids[int(r[0])]; f=names.get(w) or names.get(w.split(' ',1)[-1]) or (w.split()[0] if w.split()[0] in cfg else None); un+=f is None; t=texts(cfg[f]) if f else {}
                if t and (int(r[4]),int(r[5])) not in [sm(v) for v in t.values()]: lost.append((ids[int(r[0])],int(r[4]),[sm(v)[0] for v in t.values()]))
            print(f'   {mode} {lang}: {len(R)} bosses opened, {sum(int(r[1])>1 for r in R)} with more pages (most {max(int(r[1]) for r in R)}), longest menu {max(int(r[2]) for r in R)} bytes, {len(cut)} cut off {cut[:12]}, text not complete for {len(lost)} {[(a[:18],b,c) for a,b,c in lost if b not in (72,22)]}, not compared {un}',flush=True)
    x(1,'ff2_pref_blacklist 4','ff2_game_ranks 2'); I={n:i for i,n in ids.items()}; full=lambda o:print('  ','\n   '.join(l for l in re.sub(r'\n\[TEXT\] ','\n      ',o).split('\n') if l.startswith('[TEST]') or l.startswith('      ')),flush=True)
    for n in ('CC Long','Asuna','CC None','Kirito','SCP-173'):
        i=next((i for k,i in I.items() if n in k),None)
        if i is None: continue
        for lang in ('en','ru'): print('  --',n,lang); full(x(2,f'pt_go {who} {lang} 1 {i} {i}'))
    if b!='before':
        print('  -- CC Long: all buttons'); i=I['CC Long']; x(1,f'pt_go {who} en 0 {i} {i}')
        for k in (6,-6,-6,-6,-6): print('  press','Next' if k>0 else 'Back'); full(x(1,f'pt_step {who} {k}'))
    x(1,'ff2_pref_blacklist -1','ff2_game_ranks 0'); i=I['CC Long']; j=I['CC Partner']; two=sorted(int(q) for q in re.findall(r'TEST\] (\d+) \S+ class',x(1,'cc_who')))[:2]; print('  -- party of',two)
    A1,B1=two; x(1,f'pt_go {A1} en 0 {i} {i}'); x(1,f'pt_press {A1} "{a}" 2'); x(1,f'pt_press {A1} "{cp}" {i}'); x(1,f'pt_press {A1} "{pm}" {j}'); x(1,f'pt_press {A1} "{pi}" u{B1}')
    for q in (i,j): full(x(1,f'pt_press {B1} "{pm}" {q}')); (b=='before' or full(x(1,f'pt_step {B1} 6')),b=='before' or [full(x(1,f'pt_step {B1} -6')) for _ in range(2)])
    if b in ('after','both','letters'):
        print('  -- closed on page 2 of CC Long, then the party command for it and Back twice'); x(1,'sm_flood_time 0',f'cc_as {A1} "say /ff2boss #{i}"',f'pt_step {A1} 6'); full(x(1,f'cc_as {A1} "ff2_party #{i}"')); full(x(1,f'pt_step {A1} -6'))
    print('  -- a boss with a long and a short description')
    for nm in ('CC Long','Asuna'):
        cc.x(1,'bot -team red -class soldier','bot -team red -class soldier','bot -team blue -class soldier'); r,bs,p,o=cc.players()
        x(3,f'ff2_makeboss "{re.search(rf"TEST. {A1} (.*?) class",o)[1]}" "#{I[nm]}"')
        for lang in ('en','ru'):
            x(1,f'pt_lang {A1} {lang}'); print('  ',nm,lang); full(x(1,f'cc_as {A1} "say /ff2weapons"'))
            if nm=='CC Long' and b in ('after','both','letters'):
                for k in (6,0,0): print('  press',k+1); full(x(1,f'pt_press2 {A1} "{wm}" {k}'))
    e=[re.sub(r'^L .*?\[SM\]\s*','',l)[:150] for l in cc.errs()[n0-1:] if re.search('Exception|Blaming|::',l)]; print('   errors:',sum('Exception' in l for l in e),e[:6],flush=True)
lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX); A={**F,'list':cc.L}
for k,p in A.items(): S.run(f'docker exec {C} cat {T}/{p} > {K}{k}',shell=True,check=True); assert os.path.getsize(K+k)>20
try:
    cc.put('cc_test.smx','plugins/cc_test.smx'); cc.put('smx/page_test.smx','plugins/page_test.smx'); x(1,'sm plugins load page_test','sm plugins load cc_test')
    for b in sys.argv[1:]: go(b)
finally:
    for k,p in A.items(): cc.put(K+k,p)
    sh(f'rm -f {T}/plugins/cc_test.smx {T}/plugins/page_test.smx {T}/{CF}/cc_long*.cfg {T}/{CF}/cc_none.cfg {T}/{CF}/asuna.cfg {T}/{CF}/asuna_duo.cfg'+(f'; cp {T}/{CF}/kirito_duo.cfg.keep {T}/{CF}/kirito_duo.cfg' if 0 else ''))
    x(3,'ff2_pref_blacklist -1','ff2_game_ranks 0','sm_flood_time 0.75','sm plugins unload cc_test','sm plugins unload page_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','bot_kick all','changelevel arena_lumberyard')
    print('same files:',all(sh(f'md5sum < {T}/{p}')==S.run(f'md5sum < {K}{k}',shell=True,capture_output=True,text=True).stdout for k,p in A.items()),'RESTORED',flush=True)
