"""Scenes that went wrong in the films of 29 December, and the change that should fix each (found by looking at the films and reading the abilities). They replace the ones in more.py.
None of them is filmed yet. When one is good, it can move to more.py"""
def add(scene,SC,M,WIDE,FAR,HIGH):
    S,T,N,H,X,ability,chain,near,effect,sentry,walk,gun=[M[k] for k in 'S T N H X ability chain near effect sentry walk gun'.split()]
    FOUR,HITME,NUM,BLOWS,G,V,Me,SEE,BOSS,ROCKET,WALL,BOSSY,L10,M2,RL,HIT,GO=[M[k] for k in 'FOUR HITME NUM BLOWS G V Me SEE BOSS ROCKET WALL BOSSY L10 M2 RL HIT GO'.split()]
    def plus(n,**k): SC[n.replace(':','-')].update(k)
    EYES=[('heavy',230,0,180),('medic',330,70,180)]; HURT=['clip_mortal 1']
    # ---- With the HUD
    H('rage_countdown',1,{**V,'duration':3,'text':'%d seconds left','type':'hud'},G)                        # a hint doesn't show
    H('rage_drown',1,{'duration':20},EYES,long=5,does=(),more=[*HURT,'clip_go 0']); plus('rage_drown',wait=11)  # TF2 gives 12 seconds of air first
    H('rage_full_meters',1,V,Me('medic'),more=['clip_weapon 1 1']); H('rage_meters',1,V,Me('medic'),more=['clip_weapon 1 1'])
    H('rage_multiply_ammo',1,V,Me('heavy')); H('rage_ammo',1,{**V,'boss':'false','primary':999,'secondary':99},Me('heavy'))  # the client's Soldier has a Cow Mangler
    H('rage_class_damage',0,{'heavy':3},NUM,does=[(.7,HIT),(1.5,'clip_go 0'),(1.9,HIT),(2.9,HIT)],more=['clip_firm 1'])
    H('rage_attributes',0,{'attributes':'2 ; 3','duration':4},NUM,does=[(.7,HIT),(1.5,'clip_go 0'),(1.9,HIT),(2.9,HIT)],more=['clip_firm 1'])
    H('special_class_damage',1,{'heavy':'0.2'},[('heavy',200,0,180)],does=[(.7,'clip_act 1 1 3 0 0 0 180')],more=['clip_firm 0'])  # nothing could hurt the boss, clip_boss fixes that now
    PRESS=f'clip_act 0 {RL} .2 0 0 0 0'
    H('rage_button_uses',0,{'ability':'special_button','uses':3},G,long=5.5,does=[GO,(2,PRESS),(3.2,PRESS),(4.4,PRESS)],extra={**ability('special_button',{'charges':1,'limited':'true','button':13,'cost':0,'cooldown':1,**L10}),**chain(10)})
    H('special_rage_regen',0,{'delay':.5,'amount':25},G,long=7,does=[(2.2,'clip_do 0 "voicemenu 0 0"')],extra={'ragedamage':'2000'})  # it was full already: now the boss uses it first
    H('rage_aura_heal',1,{**V,'target':'false','amount':4,'duration':5},[('heavy',230,0,180),('medic',160,60,180)],does=[(.3,'clip_hurt 1 0 260'),(2,'clip_go 0')],more=HURT,long=5)
    H('rage_heartbeat',1,{**V,'minimum':10,'maximum':20,'duration':5},EYES,more=HURT)
    H('rage_view_kick',1,{**V,'duration':5},EYES,does=[(.5,'clip_act 1 1 4 0 0 0 180'),(2.2,'clip_go 0')],long=5.5,more=['clip_firm 0'])
    H('rage_paranoia',1,{**V,'duration':6,'interval':'0.3 ; 0.5'},EYES,long=5)
    H('rage_next_crit',0,{'boss':'true','target':'false','duration':4},NUM,does=[(.8,HIT),(1.6,'clip_go 0'),(2.6,HIT)],more=['clip_firm 1'])
    # ---- Without the HUD
    S('rage_random_slot',{'low':10,'high':12,'count':1},FOUR,long=6,does=[(.8,'clip_go 0'),(2.4,'clip_go 0'),(4,'clip_go 0')],extra={**chain(10),'rage_condition':{'slot':11,'enemies':'22 ; 1.2','distance':'2000','plugin_name':'ff2r_status_abilities'},'rage_condition_2':{'slot':12,'boss':'5 ; 1.2','plugin_name':'ff2r_status_abilities'}})
    S('rage_trap:throw',{'model':'models/props_junk/sawblade001a.mdl','animation':None,'scale':4,'height':50,'delay':.1,'throw':450},[('soldier',300,0,180),('scout',400,40,180)],long=4,does=[(.8,'clip_go 0')])
    S('rage_pierce',{},[('soldier',85,0,180),('medic',250,60,180)],more=['clip_cond 1 5 20','clip_mortal 1','clip_firm 1'],does=[(.5,HIT),(1.6,'clip_go 0'),(2,HIT),(2.8,HIT)])
    S('rage_reverse',{},[('soldier',220,-40,180),('medic',290,50,180),('heavy',350,-50,180),('scout',410,40,180)],does=[walk(i,.2,180,4,110) for i in (1,2,3,4)]+[(1.5,'clip_go 0')])
    S('rage_swallow',{'duration':2,'radius':600,'pull':900,'throw':350},[('soldier',220,-20,180),('scout',330,20,180)],long=6,does=[(.8,'clip_go 0'),(2.2,'clip_act 1 0 .1 0 0 0 0'),(2.25,'clip_act 2 0 .1 0 0 0 20')])
    S('rage_bad_pickups',{'count':300,'health':3},[('soldier',300,-20,180),('scout',400,60,180)],more=['clip_mortal 1','clip_hurt 1 0 120','clip_item item_healthkit_medium 150 -20','clip_item item_ammopack_medium 230 50'],does=[(.8,'clip_go 0'),walk(1,1.6,180,1.2,200)],long=4.5)
    WALLSPOT='-992 1664 0 180'  # from "clip_walls 1500": a wall of the map, because climbing and wall jumps don't see props
    S('special_climb',{'distance':70,'speed':100},[],does=[(.2,'clip_act 0 0 .9 330 0 0 0'),(1.1,f'clip_act 0 {M2+2} .3 200 0 -50 0'),(1.4,f'clip_act 0 {M2+8} 2.4 200 0 -50 0')],long=4.5,cam=HIGH); plus('special_climb',spot=WALLSPOT)
    S('special_rope',{'up':250,'swing':250},[],does=[(0,'clip_up 0 150'),(.1,f'clip_act 0 {M2} .5 0 0 -85 0'),(.7,'clip_act 0 8 .8 150 0 -60 0'),(1.5,'clip_act 0 16 .9 -150 0 -60 0'),(2.4,'clip_act 0 8 .9 150 0 -60 0'),(3.4,'clip_act 0 2 .1 0 0 0 0')],long=4.5,cam=HIGH)
    S('special_wall_jump:wall',{},[],does=[(.2,'clip_act 0 0 .9 330 0 0 0'),(1.1,'clip_act 0 2 .1 330 0 0 0'),(1.55,'clip_act 0 2 .1 330 0 0 0')],long=3.5,cam=HIGH); plus('special_wall_jump:wall',spot=WALLSPOT)
    S('special_projectile_model',{'tf_projectile_pipe':None,'tf_projectile_rocket':{'model':'models/props_halloween/eyeball_projectile.mdl','scale':2}},[('heavy',420,0,180)],does=[(.8,'clip_act 0 1 2.5 0 0 0 0')],extra=ROCKET)
    S('rage_outline',{'duration':4},more=['clip_prop models/props_urban/urban_shipping_container01.mdl 250 150 0 90'],long=5)   # a container hides them, and the outline shows through it
    S('rage_minions:sentry',{'amount':1},[('soldier',160,-60,180),('scout',420,50,180)],more=[sentry(220,-20,3,0,0),'clip_firm 2'],does=[(.6,'clip_kill 1'),(2,'clip_upgraded 0')],long=5)
    RUNE='90'  # the icon over the boss's head, an Uber doesn't show on Saxton Hale
    S('special_condition:always',{'boss':RUNE,'conditions':RUNE,'low':None,'high':None,'button':-1},FOUR[1:],does=[(.6,'clip_act 0 0 1.2 200 0 0 0')],long=4)
    S('special_condition:button',{'boss':RUNE,'minimum':0,'cost':0,'drain':0},[('heavy',280,0,180)],does=[(1.1,f'clip_act 0 {M2} 2 0 0 0 0')],long=4.5)
    S('rage_revive_boss',{'health':1},[('scout',170,0,180),('medic',400,60,180)],more=['clip_go 0'],does=[(.8,'clip_die 1'),(2.4,'clip_go 12'),(2.8,'clip_act 0 0 .5 300 0 0 0')],long=5,slot=12,extra={**near,**ability('rage_target_boss',{'character':BOSSY},10)})
    S('rage_give_weapon',{'classname':'tf_weapon_rocketlauncher','index':18,'attributes':'2 ; 3.0','clip':4,'max':4,'force switch':'true'},[('scout',330,0,180)])
    S('rage_projectiles:homing',{'homing':200,'count':1,'speed':450,'pitch':0,'turn':0},[('soldier',330,-20,180),('medic',400,70,180)],long=4.5,does=[(.6,'clip_act 0 0 1.5 0 0 -35 -45'),(1,'clip_go 0')],cam=FAR)
    def pace(i,a,t=.6): return [walk(i,round(t+k*.6,2),a+180*(k%2),.6,450) for k in range(7)]
    N('rage_slow_blast',{'speed':1.6,'slowdown':.5},long=5,does=[(.4,'clip_go 0'),*sorted(pace(1,0)+pace(2,180)+pace(3,10)+pace(4,190))])  # with 0.8 the blast comes after more than five seconds
    N('rage_drunk_walk',{},[('soldier',130,-90,20),('medic',380,40,170),('heavy',200,60,0),('scout',400,-60,180)],more=[f'clip_free {i}' for i in (1,2,3,4)],does=[(.4,'clip_go 0')]+[(.6,f'clip_act {i} 0 4 85 0') for i in (1,2,3,4)])
    N('rage_traitor_shots',{'delay':.5},[('soldier',300,0,180)],does=[(.5,'clip_go 0'),(.8,'clip_act 1 1 .3 0 0 -40 180')],cam=FAR,long=5)
    N('rage_heavy_shots',{'gravity':2500},[('heavy',420,0,180)],who=BOSS,does=[(.5,'clip_go 0'),(1,'clip_act 0 1 3 0 0 -35 0')],extra=ROCKET,cam=FAR)
    N('rage_explosive_shots',{},[('heavy',300,0,180),('scout',350,60,180)],who=BOSS,does=[(.5,'clip_go 0'),(1,'clip_act 0 1 1 0 0 0 0'),(2.6,'clip_act 0 1 1 0 0 0 0')],extra={**gun('tf_weapon_compound_bow',56),'class':'sniper'})
