"""FF2 parks the other bots of the red team out of view, and they are enemies too. So scenes that could pick them have a distance.
The film that shows who the "targets" section of abilities picks (engine PR 461). Whoever is picked shines and gets an icon over the head.
Record with clip_start targets. captions() gives the subtitles. "?" in "does" is what "film.py 20 try" compares"""
CAP={}
CAM=(190,600,190,190,0,55,44)
MARK='5 ; %s ; 90 ; %s'
ROW=[('soldier',140,-70,180),('medic',230,60,180),('heavy',320,-60,180),('scout',400,70,180)]
def add(scene,SC):
    def T(name,text,parts,who,want,at=(1.2,),long=4,more=(),boss=(0,0,0),look=None,cam=CAM,extra={},spot=None,last=2.4,key='rage_condition',kind=None):
        if isinstance(parts,dict): parts=[parts]
        parts={str(i):({**x,'amount':MARK%(last,last)} if kind is None else x) for i,x in enumerate(parts,1)}
        ability=dict(slot=0,targets=parts,plugin_name='ff2r_status_abilities') if kind is None else {**kind,'slot':0,'targets':parts}
        does=[]
        if look: does.append((.1,f'clip_act 0 0 {long} 0 0 {look[0]} {look[1]}'))
        for t in at:
            does.append((t,'clip_go 0'))
            if want is not None: does.append((t+.35,'? '+want))
        n='targets-'+name; CAP[n]=text
        scene(n,{key:ability,**extra},who,long,does,cam=cam,more=[f'clip_boss {boss[0]} {boss[1]} {boss[2]}',*more])
        if spot: SC[n]['spot']=spot
    E={'who':'enemies'}
    ALLIES=['clip_ally 5 medic 180 40 180','clip_ally 6 pyro 330 50 180']; TWO=[('soldier',130,-60,180),('heavy',280,-60,180)]
    CONE='models/props_gameplay/orange_cone001.mdl'
    def cone(f,s=0): return f'clip_prop {CONE} {f} {s} 0 0'
    # ---- Who
    T('enemies','Who: enemies. All four red players.',E,ROW,'1 2 3 4')
    T('allies','Who: allies. Only the two blue players, not the boss.',{'who':'allies'},TWO,'5 6',more=ALLIES)
    T('boss','Who: the boss. Only an icon over the boss.',{'who':'boss'},ROW,'0')
    T('target','Who: the target. The boss has the Medic as its target.',{'who':'target'},ROW,'2',more=['clip_target 2'])
    T('bosses','Who: other bosses. The Demoman is a boss on each team. Not the boss itself, and not the normal players.',{'who':'other bosses'},[('soldier',130,-70,180),('heavy',250,-70,180)],'2 6',more=[*ALLIES,'clip_rival 2 demoman','clip_rival 6 demoman'])
    T('minions','Who: minions. The Scouts are minions, one on each team.',{'who':'minions'},[('soldier',130,-60,180),('scout',260,-60,180)],'2 6',more=['clip_ally 5 medic 170 50 180','clip_ally 6 scout 330 50 180','clip_minion 2','clip_minion 6'])
    SAW=dict(model='models/props_forest/sawblade_moving.mdl',scale=.6,height=5,delay=9,duration=4,throw=0,plugin_name='ff2r_attack_abilities')
    T('spot','Who: the spot itself. A saw appears where the boss looks, at the cone.',{'who':'spot','around':'look'},[('soldier',330,-110,180)],None,look=(12,0),more=[cone(320)],key='rage_trap',kind=SAW)
    T('random-spot','Who: random spots. Five saws at random places around the cone.',{'who':'random spot','around':'look','distance':150,'count':5},[('soldier',420,-130,180)],None,look=(14.5,0),more=[cone(270)],key='rage_trap',kind=SAW)
    # ---- Around
    NEAR=[('soldier',100,-60,180),('medic',300,70,180),('heavy',320,-60,180),('scout',400,10,180)]
    T('around-boss','Around: the boss, up to 250 units away. The two in front.',{**E,'distance':250},[('soldier',140,-70,180),('medic',210,60,180),('heavy',330,-60,180),('scout',410,70,180)],'1 2')
    T('around-look','Around: where the boss looks (the cone), up to 150 units. Not the Soldier.',{**E,'around':'look','distance':150},NEAR,'2 3 4',look=(12,0),more=[cone(320)])
    T('random-look','A random enemy near where the boss looks. Three times, each time one of the three at the cone.',{**E,'around':'look','distance':150,'count':1,'order':'random'},NEAR,'2|3|4',at=(1,2.8,4.6),long=6.5,last=1.3,look=(12,0),more=[cone(320)])
    T('around-target','Around: the target, which is the Heavy, up to 130 units. The Heavy and the Scout next to him.',{**E,'around':'target','distance':130},[('soldier',110,-60,180),('medic',200,70,180),('heavy',330,-60,180),('scout',390,30,180)],'3 4',more=['clip_target 3'])
    T('around-enemies','Around: enemies. The ally who is near an enemy, not the other one.',{'who':'allies','around':'enemies','distance':120},[('soldier',330,-60,180)],'6',more=['clip_ally 5 medic 130 50 180','clip_ally 6 pyro 360 30 180'])
    T('around-allies','Around: an ally. The two enemies next to the blue Medic.',{**E,'around':'allies','distance':130},[('soldier',110,-60,180),('heavy',300,-80,180),('scout',390,20,180)],'2 3',more=['clip_ally 5 medic 310 20 180'])
    T('around-aimed','Around: the enemy under the crosshair, which is the Heavy. He and the Scout next to him.',{**E,'around':'aimed enemy','distance':130},[('soldier',160,90,180),('medic',260,110,180),('heavy',320,-60,180),('scout',390,10,180)],'3 4',look=(3,10.6))
    T('around-nearest','Around: the nearest enemy, which is the Soldier. He and the Medic next to him.',{**E,'around':'nearest enemy','distance':130},[('soldier',130,-50,180),('medic',190,40,180),('heavy',350,-60,180),('scout',410,60,180)],'1 2')
    T('around-random','Around: a random enemy, up to 130 units. Twice, each time one of the two pairs.',{**E,'around':'random enemy','around distance':700,'distance':130},[('soldier',110,-50,180),('medic',160,40,180),('heavy',350,-50,180),('scout',410,40,180)],'1 2/3 4',at=(1,3.2),long=5.2,last=1.5)
    T('behind','200 units behind the boss, up to 120 units from there. Only the two behind.',{**E,'forward':-200,'distance':120},[('soldier',40,-60,0),('medic',20,60,0),('heavy',400,-50,180),('scout',420,60,180)],'1 2',boss=(230,0,0))
    # ---- Area
    T('min-distance','From 180 to 350 units away. Not the closest, and not the farthest.',{**E,'min distance':180,'distance':350},[('soldier',120,-70,180),('medic',220,60,180),('heavy',310,-60,180),('scout',420,50,180)],'2 3')
    T('cone','In a cone: up to 20 degrees from where the boss looks.',{**E,'angle':20},[('soldier',170,20,180),('medic',160,140,180),('heavy',360,-60,180),('scout',230,-180,180)],'1 3')
    T('line','In a line of 60 units wide in front of the boss.',{**E,'width':60},[('soldier',130,0,180),('medic',210,90,180),('heavy',300,10,180),('scout',390,-90,180)],'1 3')
    # ---- Order
    T('closest','Order: closest, two players.',{**E,'count':2,'order':'closest'},ROW,'1 2')
    T('farthest','Order: farthest, one player, up to 700 units away.',{**E,'distance':700,'count':1,'order':'farthest'},ROW,'4')
    T('crosshair','Order: crosshair, one player. The boss looks past the Scout.',{**E,'count':1,'order':'crosshair'},[('soldier',140,70,180),('medic',230,110,180),('heavy',330,60,180),('scout',330,-90,180)],'4',look=(0,24))
    T('random','Order: random, one player. Three times.',{**E,'distance':700,'count':1,'order':'random'},ROW,'1|2|3|4',at=(1,2.8,4.6),long=6.5,last=1.3)
    FULL=[f'clip_health {i} {h}' for i,h in enumerate((200,150,40,125),1)]
    T('lowest-health','Order: lowest health, one player. The Heavy has 40 left, the others are fine.',{**E,'count':1,'order':'lowest health'},ROW,'3',more=FULL)
    T('highest-health','Order: highest health, one player. The Heavy has 40 left, the Soldier has the most.',{**E,'count':1,'order':'highest health'},ROW,'1',more=FULL)
    T('most-damage','Order: most damage, one player. The Medic has done the most damage to the boss.',{**E,'count':1,'order':'most damage'},ROW,'2',more=['clip_hurt 0 2 900'])
    T('half','Count: 50%. The closest half.',{**E,'distance':700,'count':'50%'},ROW,'1 2')
    T('skip','Skip 1, one player. The second closest.',{**E,'count':1,'skip':1},ROW,'2')
    T('two-parts','Two parts: the closest enemy, and all allies.',[{**E,'count':1},{'who':'allies'}],TWO,'1 5 6',more=ALLIES)
    # ---- A wall. Two of the four are behind it for the boss, and the camera sees everybody. clip_corner found the places
    BOTH=[('soldier',300,-150,180),('medic',300,150,180),('heavy',300,-230,180),('scout',300,230,180)]
    for k,(spot,seen,c) in WALLS.items():
        T('wall-'+k,'With a wall between, and "visible" off. All four.',E,BOTH,'1 2 3 4',spot=spot,cam=c)
        T('visible-'+k,'With a wall between, and "visible" on. Only those the boss can see.',{**E,'visible':'true'},BOTH,seen,spot=spot,cam=c)
L=(165,560,200,230,0,40,60); R=(165,-560,200,230,0,40,60)
WALLS={'a':('-1892 2864 33 180','1 3',R),'b':('-1842 2164 51 240','2 4',L),'c':('-1842 3614 -30 0','1 3',R),'d':('-2242 1764 33 240','1 3',R)}
def captions(reel):
    "Subtitles for a film that starts with the curtain. reel is reel-*.json with the start of each scene, in seconds"
    f=lambda t:'%02d:%02d:%02d,%03d'%(t//3600,t//60%60,t%60,t*1000%1000)
    return '\n'.join(f'{i}\n{f(a)} --> {f(a+l)}\n{CAP[n]}\n' for i,(n,l,a) in enumerate(reel,1))
