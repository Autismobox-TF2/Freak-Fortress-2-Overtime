"""nudge.py MAP X Y Z YAW : tries places close to one, until all three cameras see no holes"""
import sys,re; from game import Game; import scenes
m,x,y,z,w=sys.argv[1],*map(float,sys.argv[2:6]); g=Game(); g.lock(); g.install()
try:
    g.map(m,bots=0); g.ask('clip_flood',r'CLIP flood \d+',60); R=[]
    for dy in (-192,-128,-64,0,64,128):
        for dx in (-128,-64,0,64):
            for dw in (-15,0,15):
                l=f'{x+dx:.0f} {y+dy:.0f} {z:.0f} {w+dw:.0f}'; r=[]
                for n in ('WIDE','FAR','HIGH'):
                    o=g.ask('clip_spot '+l+'\nclip_cam '+' '.join(map(str,getattr(scenes,n)))+'\nclip_view','CLIP view.*\n',20); v=re.findall('CLIP view holes (\\d+) close (\\d+) sky (\\d+) walk (\\d)',o)[-1]; r+=[int(v[0])+999*('BLOCKED' in o),int(v[1])]
                R.append((r[0]*5+r[2]+r[4]+(r[1]+r[3]+r[5])/20,l,r))
    R.sort(); print(*R[:12],sep='\n')
finally: g.remove()
