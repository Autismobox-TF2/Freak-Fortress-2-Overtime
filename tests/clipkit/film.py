"""film.py MINUTES [try] [MAP X Y Z YAW] : the card clips. Waits until the client asks with clip_start [spots | NAME...], and films the scenes in scenes.py, or looks at every spot.
"try" plays each scene once with bots only. Log film.log, stops when film.stop exists or the client is gone at the end, and puts the server back. The client may leave and come back in between. reel.json has the order and length of the clips"""
import sys,os,re,time,json,signal; from game import *; import scenes
signal.signal(signal.SIGTERM,lambda *_:sys.exit('stopped'))
a=sys.argv[1:]; TRY='try' in a; a=[x for x in a if x!='try']; ONLY=[x for x in a if x in scenes.SC]; a=[x for x in a if x not in ONLY]; end=time.time()+float(a[0])*60
PLACE=a[1:6] if len(a)>5 else ['arena_lumberyard','-992','2464','8','330']
def say(*x): print(time.strftime('%T'),*x,flush=True)
g=Game(); g.lock(); g.install({'clip_'+n.lower().replace('-','_'):scenes.config(n) for n in (ONLY if TRY and ONLY else scenes.SC)})
def boss(title):
    # The blue bot is made the boss of the scene, and it has to stay it
    ok=0
    for _ in range(25):
        s=g.state()
        if s['round']!=7 or not s['blue']: ok=0; time.sleep(1); continue
        if s['boss'] and s['name']==title:
            ok+=1
            if ok==2: return True
            time.sleep(.4); continue
        ok=0; g.do(f'ff2_makeboss "#{s["blue"]}" "{title}" 3'); time.sleep(1)
    say(s); return False
def fresh():
    # TF2 lays "Sit back and relax" over the health bar for somebody who joined during a round, until the next one starts
    g.do('clip_curtain 1','clip_clear','clip_me 1 soldier'); time.sleep(1); g.do('sm_slay @red'); t=time.time(); old=True
    while time.time()-t<60:
        r=g.state()['round']; old&=r==7
        if not old and r==7: break
        time.sleep(.3)
    say('new round',not old,round(time.time()-t,1)); time.sleep(3)
def until(t0,end):
    # Waits. "try" looks at everybody a few times a second meanwhile, without making the next step late
    while TRY and end-time.time()>.35: g.state(); say(' ',round(time.time()-t0,2),' | '.join(re.sub(r'CLIP who \d+ cast (\d+) alive (\d) class (\d) health (\d+) at (.*) conds.*',r'\1: \5 hp \4 alive \2',x)[:60] for x in re.findall(r'CLIP who.*',g.last)[-6:]),*re.findall(r'CLIP upgraded.*|CLIP \w+ .*FAILED',g.out.rsplit('CLIP state',2)[-2])); time.sleep(max(0,min(.15,end-time.time())))
    time.sleep(max(0,end-time.time()))
def film(n):
    c=scenes.SC[n]
    g.do('clip_curtain 1'); time.sleep(.5)
    if c['me'] is not None: g.do(f"clip_me {-1 if c['me'] else 0}"); time.sleep(.3)
    if not boss(scenes.title(n)): say('NOT',n); return
    g.do('clip_clear'); time.sleep(.3)
    if (c['me'] or 0)>0: g.do(f"clip_me {c['me']} {c['enemies'][c['me']-1][0]}")
    g.do('clip_spot '+(c.get('spot') or ' '.join(PLACE[1:5])))
    g.do('clip_boss 0 0 0','clip_cam '+' '.join(map(str,c['cam'])))
    for i,(k,f,s,t) in enumerate(c['enemies'],1): g.do(f'clip_enemy {i} {k} {f} {s} {t}')
    g.do(*c['more']); time.sleep(1.2+c.get('wait',0)); g.state()
    if TRY: g.do('clip_parts')
    t0=time.time(); g.do('clip_curtain 0'); mark=len(g.out)
    for at,cmd in c['does']:
        until(t0,t0+at)
        if cmd[0]=='?':   # who should shine now, only looked at by "try": "? 1 2" is both of them, "? 1|2" one of them
            if TRY:
                g.state(); got={int(k)-1 for k,v in re.findall(r'CLIP who \d+ cast (\d+) .* conds ([0-9a-f]+)',g.last) if int(v,16)>>5&1}; w=cmd[1:].split()
                ok=len(got)==1 and got<={int(x) for x in w[0].split('|')} if len(w)==1 and '|' in w[0] else got=={int(x) for x in w}
                say(re.findall(r"CLIP parts.*",g.out)[-5:]); say('CHECK',n,'ok' if ok else 'WRONG','wanted',cmd[1:],'got',sorted(got))
            continue
        g.do(cmd)
        if TRY: say(n,round(time.time()-t0,2),cmd)
    until(t0,t0+c['long']); g.do('clip_curtain 1'); time.sleep(.4)
    if TRY: g.state(); say(n,'end',re.findall(r'CLIP who.*|CLIP cam.*',g.last)[-6:])
    reel.append((n,c['long'])); json.dump(reel,open('reel.json','w'))
SPOTS=json.load(open('spots.json')); reel=[]
g.do('sm_cvar sm_show_activity 0')
def order():
    # Plugins see the buttons in the order in which they were loaded, so clip_cam has to come before the abilities
    for f in g.sh(f'cd {SM}/plugins && ls ff2r_*.smx').split(): g.do(f'sm plugins unload {f[:-4]}',f'sm plugins load {f[:-4]}')
def change(m):
    had=g.humans(); g.map(m); g.do('sm_cvar tf_forced_holiday 0','sm_cvar tf_spells_enabled 0','sm_cvar tf_player_spell_drop_on_death_rate 0'); t=time.time()
    while had and g.state()['human']==0 and time.time()-t<90: time.sleep(1)
    time.sleep(6); g.do('clip_curtain 1')
def start(m):
    g.map(m); g.do('sm_cvar tf_forced_holiday 0','sm_cvar tf_spells_enabled 0','sm_cvar tf_player_spell_drop_on_death_rate 0'); order(); time.sleep(16)
try:
    start(PLACE[0]); g.do('clip_spot '+' '.join(PLACE[1:5])); say(g.state(), re.findall(r'CLIP spot.*',g.out)[-1:])
    if TRY:
        for n in ONLY or scenes.SC: film(n)
    else:
        g.do('clip_curtain 0'); say(S.run(['bash','../client/check.sh',{'e4e':'3','560':'2','17b':'5'}[C[:3]]],capture_output=True,text=True).stdout)
        seen=False
        while time.time()<end and not os.path.exists('film.stop'):
            q=g.sh(f'F={SM}/data/clip_request.txt; [ -e $F ] && cat $F && rm $F').split()
            if q:
                say('asked',q); names=[x for x in scenes.SC if x.startswith('targets-')] if 'targets' in q else [x for i,x in enumerate(q[1:]) if x in scenes.SC and q[i]!='from'] or [x for x in scenes.SC if (scenes.SC[x]['me'] is not None)==('hud' in q)]
                if 'part' in q: k=int(q[q.index('part')+1])-1; names=names[k*56:k*56+56]   # parts of about 8 minutes
                if 'again' in q:   # the scenes in again.txt: "again hud" those with the HUD, "again" the others. "again 2" is the second part of about 8 minutes
                    names=[n for n in open('again.txt').read().split() if (scenes.SC[n]['me'] is not None)==('hud' in q)]; k=[int(x) for x in q if x.isdigit()]
                    if k: names=names[k[0]*56-56:k[0]*56]
                if 'from' in q: names=names[names.index(q[q.index('from')+1]):]
                reel.clear()
                if 'place' in q:
                    m,l=[(m,l) for m in SPOTS for l in SPOTS[m]][int(q[q.index('place')+1])-1]
                    if m!=PLACE[0]: change(m); order(); time.sleep(8)
                    PLACE[:]=[m]+l.split(); say('place',PLACE); g.do('clip_spot '+l)
                if 'spots' in q:
                    for m in SPOTS:
                        if m!=PLACE[0]: change(m)
                        g.do('clip_curtain 1'); hale=boss(scenes.title('rage_chain')); say(m,'boss',hale)
                        for l in SPOTS[m]:
                            for _ in range(20):
                                g.do('clip_spot '+l,'clip_clear','clip_cam '+' '.join(map(str,scenes.WIDE)),'clip_boss 0 0 0' if hale else 'clip_enemy 1 heavy 0 0 0','clip_enemy 2 soldier 180 -40 180','clip_enemy 3 scout 330 40 180'); time.sleep(.6); g.state()
                                w=[[float(v) for v in p.split()] for p in re.findall(r'(?<= at )\S+ \S+ \S+',g.last)[-3:]]
                                if len(w)==3 and all(max(map(abs,p))<450 for p in w): break   # not when the round has just put them back at their spawns
                                time.sleep(1)
                            for view in ('WIDE','FAR','HIGH'):
                                g.do('clip_cam '+' '.join(map(str,getattr(scenes,view)))); time.sleep(.4)
                                g.do('clip_curtain 0'); time.sleep(2); g.do('clip_curtain 1'); time.sleep(.5); reel.append((m+' '+l+' '+view,2)); g.state()
                                say('spot',len(reel),m,l,view,re.findall(r'CLIP cam.*',g.out)[-1:],re.findall(r'(?<= at )\S+ \S+ \S+',g.last)[-3:]); json.dump(reel,open('reel-spots.json','w'))
                    order(); time.sleep(8); reel.clear(); PLACE[0]=m; g.do('clip_spot '+' '.join(PLACE[1:5]),'clip_curtain 0')
                else:
                    if any(scenes.SC[n]['me'] is not None for n in names): fresh()
                    for n in names:
                        if not g.humans(): say('the client left before',n); break
                        film(n)
                    g.do('clip_me -1')
                    g.do('clip_curtain 0')
                say('FILM DONE',len(reel)); json.dump(reel,open('reel-%s.json'%time.strftime('%H%M%S'),'w')); g.do('say "FILM DONE, stop the recording"')
            h=g.humans()
            if seen and not h: say('the client left, the stage stays')
            seen=h>0; time.sleep(1)
finally:
    while g.humans(): time.sleep(5)
    if os.path.exists('film.stop'): os.remove('film.stop')
    g.remove(); say('CLIPS OFF')
