"""spots.py [check] MAP[:NEAR[:BUMPS]]... : flat places with room for a scene on each map, where players can walk (FF2_SERVER, server without people). check looks at the places of spots.json instead"""
import sys,re,json; from game import Game; import scenes
a=sys.argv[1:]; CHECK='check' in a; S=json.load(open('spots.json'))
g=Game(); g.lock(); g.install()
try:
    for m in (S if CHECK else a):
        m,near,bumps,wide,light=(m.split(':')+['0','24','0','0'][m.count(':'):])[:5]
        g.map(m,bots=0); print(m,re.findall('CLIP flood.*',g.ask('clip_flood',r'CLIP flood \d+',60)),flush=True)
        if CHECK:
            for l in S[m]:
                for n in ('WIDE','FAR','HIGH'):
                    g.out=''; o=g.ask('clip_spot '+l+'\nclip_cam '+' '.join(map(str,getattr(scenes,n)))+'\nclip_view','CLIP view.*\n',20); print(l,n,re.findall('CLIP (?:view|cam).*',o)[-2:],flush=True)
            continue
        o=g.ask(f'clip_find {12 if wide=="1" else 8} {near} {bumps} {wide} {light}',r'CLIP found \d+',120); print('\n'.join(re.findall(r'CLIP (?:sun|spot|why|found).*',o)),flush=True)
finally: g.remove()
