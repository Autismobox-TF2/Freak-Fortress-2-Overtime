"""The scenes of the card clips. Places are FWD (where the boss looks), SIDE (towards the camera) and TURN, seen from the boss.
Each: abilities of the boss, who stands where, the camera, how long it is, and what happens when (seconds, command)"""
# rage_strike turns the screen black with smoke after 3.4 seconds, so its clip ends before that
HALE={"class":"soldier","model":"models/player/saxton_hale_jungle_inferno/saxton_hale.mdl","health_formula":"60000","ragedamage":"9999999","maxspeed":"340","crits":"0","sound_block_vo":"1","fversion":"2"}
SHOVEL={"index":"5","rank":"20","quality":"5","override":"true","show":"true","preserve":"true","attributes":{"damage bonus":"20","cancel falling damage":"1"}}
A,B,C,D,E='attack default minion status trigger'.split()
def p(n): return f'ff2r_{n}_abilities'
WIDE=(165,560,125,165,0,52,38); FAR=(200,700,160,200,0,85,42); HIGH=(250,820,200,250,0,190,40)
SC={}
def scene(name,abilities,enemies,long,does,cam=WIDE,more=(),me=None): SC[name]=dict(abilities=abilities,enemies=enemies,long=long,does=does,cam=cam,more=more,me=me)   # me: whose eyes, 0 the boss, and with HUD
FOUR=[('soldier',130,-40,180),('medic',210,40,180),('heavy',290,-50,180),('scout',370,30,180)]
scene('rage_chain',{'rage_chain':dict(slot=0,damage=12,multiply=1,distance=500,plugin_name=p(A))},FOUR,4,[(1.2,'clip_go 0')])
scene('rage_projectiles-sky',{'rage_projectiles':{'slot':0,'classname':'tf_projectile_rocket','count':24,'interval':0.08,'from':'sky','radius':330,'height':800,'speed':1300,'damage':90,'plugin_name':p(A)}},[('soldier',150,-70,180),('medic',250,50,180),('pyro',190,130,150),('sniper',330,-50,180)],4.5,[(1,'clip_go 0')],cam=FAR)
scene('special_mobility-1',{'special_mobility':dict(slot=1,options=1,button=11,charge=1.0,cooldown=5,delay=0,upward=720,forward=1.0,emergency=0,plugin_name=p(B))},[('scout',330,-60,180)],5,[(.4,'clip_act 0 2048 2 0 0 -30 0'),(1.6,'clip_act 0 0 1 200 0 -40 0')],cam=HIGH)
scene('rage_minions-dead',{'rage_minions':dict(slot=0,amount=3,plugin_name=p(C))},[('soldier',160,-60,180),('pyro',240,40,180),('demoman',330,-40,180)],6,[(.8,'clip_kill 1'),(1,'clip_kill 2'),(1.2,'clip_kill 3'),(3,'clip_go 0'),(3.15,'clip_act 1 0 .55 300 0 0 -35'),(3.2,'clip_act 2 0 .95 300 0 0 0'),(3.25,'clip_act 3 0 .5 300 0 0 40')])
scene('rage_stunsg-disable',{'rage_stunsg':dict(slot=0,delay=0.1,duration=5,distance=800,health=1,ammo=1,rocket=1,particle='yikes_fx',building=1,add=0,max=5,solo=5,plugin_name=p(B))},[('engineer',340,50,180)],4.5,[(1.2,'clip_go 0')],more=['clip_sentry 1 210 -20 3 180'])
scene('rage_condition-give',{'rage_condition':dict(slot=0,enemies='22 ; 5.0',distance=800,plugin_name=p(D))},[('soldier',130,-40,180),('medic',210,40,180),('heavy',290,-50,180),('sniper',370,30,180)],4.5,[(1.2,'clip_go 0'),(1.9,'clip_act 1 0 .45 260 0 0 50'),(2,'clip_act 2 0 .5 260 0 0 200'),(2.1,'clip_act 4 0 .4 260 0 0 150'),(2.6,'clip_act 1 0 .4 260 0 0 230'),(2.8,'clip_act 2 0 .5 260 0 0 20')])
# The lightning comes a moment later, because it would hit the dying player again and again
scene('trigger-4',{'rage_delay':dict(slot=4,delay=.1,low=10,high=10,plugin_name=p(E)),'rage_chain':dict(slot=10,damage=60,multiply=1,distance=500,plugin_name=p(A))},[('soldier',85,0,180),('medic',230,50,180),('heavy',320,-50,180)],4,[(1.2,'clip_act 0 1 0.4 0 0 0 0')],more=['clip_mortal 1'])
scene('rage_strike',{'rage_strike':dict(slot=0,aim='false',nearest='',delay=1.6,damage=800,radius=260,plugin_name=p(A),enemies='true',count=1)},[('soldier',270,0,180),('scout',340,70,180)],3.4,[(.8,'clip_go 0')],cam=FAR)
import more; M=more.add(scene,FOUR,WIDE,FAR,HIGH)
import redo; redo.add(scene,SC,M,WIDE,FAR,HIGH)
import targets; targets.add(scene,SC)
def title(n): return 'Clip %03d'%list(SC).index(n)
def section(name,items,d=0):
    t='\t'*d; o=[f'{t}"{name}"',t+'{']
    for k,v in items.items(): o.append(section(k,v,d+1) if isinstance(v,dict) else f'{t}\t"{k}"\t"{v}"')
    return '\n'.join(o+[t+'}'])
def config(n): return section('character',{k:v for k,v in {'name':title(n),'name_en':title(n),**HALE,'tf_weapon_shovel':SHOVEL,**SC[n]['abilities']}.items() if v is not None})+'\n'
