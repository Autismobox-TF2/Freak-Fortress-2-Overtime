"""cc.py [case...]: tests the fixes of "Check FF2R code for bugs" on server #5, on main and on the branch's own build. Start through using.py. Puts the server back."""
import os,re,signal,subprocess as S,sys,time,json
os.chdir(os.path.expanduser('~/ff2-staging/codecheck')); C=os.environ['FF2_SERVER']; T='/home/container/tf/addons/sourcemod'
P='plugins/freak_fortress_2.smx'; D='plugins/ff2r_default_abilities.smx'; M='plugins/ff2r_minion_abilities.smx'; AB={p:f'plugins/ff2r_{p}_abilities.smx' for p in 'weapon minion menu spellmenu trigger attack status'.split()}; L='data/freak_fortress_2/characters.cfg'
FN=json.load(open('fn.json')); BOSS=[f[:-4] for f in os.listdir('cfg') if f.startswith('cc_')]
def put(src,dst): S.run(f"docker exec -i {C} sh -c 'cat > {T}/{dst}.t && mv {T}/{dst}.t {T}/{dst}' < {src}",shell=True,check=True)
def x(t,*c): return S.run(['python3','../con.py',str(t),*c],capture_output=True,text=True,timeout=120).stdout
def test(t,*c,also=None):
    o=[l for l in x(t,*c).split('\n') if ('[TEST]' in l or also and re.search(also,l)) and not l.startswith('cc_')]
    print('  ','\n   '.join(l[:420] for l in o),flush=True); return '\n'.join(o)
def errs(): return S.run(['docker','exec',C,'sh','-c',f'cat {T}/logs/errors_*'],capture_output=True,text=True).stdout.split('\n')
def alive(): return '[TEST]' in x(1,'cc_watch')
def players():
    o=x(1,'cc_who'); b=int(re.search(r'boss=(\d+)',o)[1]) if 'boss=' in o else 0; r=re.search(r'round=(\d+)',o)
    return int(r[1]) if r else -1,b,{int(a):(int(t),g) for a,t,al,g in re.findall(r'TEST\] (\d+) .*? class \d+ team (\d) alive (\d) hp \S+ cfg (\S+)',o) if al=='1'},o
now={}
def bots(reds=8): x(1,'tf_allow_server_hibernation 0','sv_cheats 1','tf_bot_quota 0','mp_autoteambalance 0','mp_teams_unbalance_limit 0','ff2_game_raids 0'); x(1,*['bot -team red -class soldier']*reds,'bot -team blue -class medic')
def round():
    x(1,'mp_waitingforplayers_cancel 1')
    for i in range(40):
        r,b,p,o=players()
        if r==7 and b: break
        time.sleep(1)
    print('   round',r,'boss',b,{k:v[1] for k,v in p.items() if v[1]!='-'},flush=True); return b,p
def build(core='main',default='main-def',minion=None,map='arena_lumberyard',team=3,play=True,ab=()):
    global F,now; F=FN[core]; want=(core,default,minion,ab)
    if now.get('b')!=want:
        put(f'smx/{core}.smx',P); put(f'smx/{default}.smx',D)
        if minion: put(f'smx/{minion}.smx',M)
        for p in AB:
            if (p!='minion' or not minion): put(f'smx/{dict(ab).get(p,"main-"+p)}.smx',AB[p])
        x(2,'sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2'); now['b']=want
    x(6,f'ff2_game_bossteam {team}',f'changelevel {map}'); time.sleep(5); x(1,'sm plugins unload cc_test','sm plugins load cc_test',f'ff2_game_bossteam {team}')
    if play: bots(); b=round()[0]; time.sleep(3); return b
def idx(): return {b:int(i) for i,b in re.findall(r'index (\d+) (\S+)',x(1,'cc_bosses'))}
def uid(c): return f'#{re.search(r"# *(\d+) +.*?", "")}'
def make(b,cfg,clear=True):
    """only client b is a boss"""
    r,_,p,o=players(); I=idx(); names=dict(re.findall(r'TEST\] (\d+) (.*?) class',o))
    c=[f'ff2_makeboss "{names[str(i)]}"' for i,(t,g) in p.items() if g!='-'] if clear else []
    x(1,*c,f'ff2_makeboss "{names[str(b)]}" "#{I[cfg]}"'); time.sleep(1); return I
def f(n): return F[n]
def others(b): return [i for i,(t,g) in players()[2].items() if g=='-' and i!=b]
# ---- cases, each gets a running round with boss b
def bossmenu(c): return f'cc_call freak_fortress_2.smx "{f("Preference_BossMenu")}" i{c}'
def modifier_by_name(b): print('   client A types ff2_modifier Lunatic'); test(2,f'cc_as {A} "ff2_modifier Lunatic"',f'cc_call freak_fortress_2.smx "{f("Preference_DifficultyMenu")}" i{A}')
def modifier_chance(b): make(b,'cc_multi'); test(2,'sm_cvar ff2_pref_special 0.3',f'cc_diff {b} 400 "{f("Preference_ApplyDifficulty")}"','sm_cvar ff2_pref_special 0')
def party(b,I): # client 2 starts a party for cc_lead
    x(1,bossmenu(A),f'cc_menu "{f("BossMenuH")}" {A} 0 {I["cc_lead"]}',f'cc_menu "{f("BossMenuH")}" {A} 0 2',f'cc_menu "{f("CreatePartyH")}" {A} 0 {I["cc_lead"]}',f'cc_menu "{f("PartyMenuH")}" {A} 0 {I["cc_second"]}')
def kick(c): o=players()[3]; n=re.search(rf'TEST\] {c} (.*?) class',o)[1]; x(2,f'kick "{n}"')
def party_leader_left(b):
    I=idx(); party(b,I); test(1,f'cc_menu "{f("PartyInviteH")}" {A} 0 u{B}',bossmenu(B)); print('   - the leader leaves'); kick(A); test(1,bossmenu(B))
def party_invite_boss(b): I=idx(); party(b,I); x(1,f'cc_menu "{f("PartyInviteH")}" {A} 0 u{B}'); test(1,bossmenu(B))
def old_party_invites(b):
    I=idx(); party(b,I); x(1,f'cc_menu "{f("PartyInviteH")}" {A} 0 u{B}'); print('   - the party was the boss, then the leader leaves'); x(1,f'cc_call freak_fortress_2.smx "{f("Preference_FinishParty")}" i{A}'); test(1,bossmenu(B)); kick(A); test(1,bossmenu(B))
def new_player_settings(b):
    get=[f'cc_call freak_fortress_2.smx "{f("Client.NoChanges.get")}" i{A}',f'cc_call freak_fortress_2.smx "{f("Client.GetLoadout")}" i{A} o O']
    test(1,f'cc_call freak_fortress_2.smx "{f("Client.NoChanges.set")}" i{A} i1',f'cc_call freak_fortress_2.smx "{f("Client.SetLoadout")}" i{A} sLoadoutOfOldPlayer',*get); kick(A); x(3,'bot -team red -class scout'); print('   - new player in the same place'); test(1,*get)
def weapon_attribute_list(b): make(b,'cc_attr'); test(1,f'cc_attrs {b}')
def boss_name_language(b):
    make(b,'cc_lead'); o=others(b)[:2]; test(1,f'cc_lang {o[0]} de',f'cc_lang {o[1]} en'); test(2,'cc_text 1',f'cc_hurt {b} {o[0]} 5100','cc_text 0')
def robots(b): o=others(b)[:2]; test(1,f'cc_lang {o[0]} de',f'cc_lang {o[1]} en','cc_text 1'); make(b,'cc_robot'); test(1,'cc_text 0')
def robots(b): o=others(b)[:2]; n=re.search(rf'TEST\] {b} (.*?) class',players()[3])[1]; I=idx(); test(3,f'cc_lang {o[0]} de',f'cc_lang {o[1]} en','cc_text 1',f'ff2_makeboss "{n}" "#{I["cc_robot"]}"'); x(0,'cc_text 0')
def health_bar_new_map(b):
    make(b,'cc_multi'); print('   the boss is on team',players()[2][b][0]); test(1,f'cc_hurt {b} {others(b)[0]} 2500'); test(1,'cc_bar'); print('   - the game restarts during the round, the next boss is on the other team'); x(1,'ff2_game_bossteam 2','mp_restartgame_immediate 1'); print('   after the restart:',players()[:2])
    for _ in range(30):
        r,b,p,_o=players()
        if r==7 and b and p[b][0]==2: break
        time.sleep(1)
    time.sleep(3); print('   the boss is on team',players()[2][b][0],players()[2][b][1]); test(1,f'cc_hurt {b} {others(b)[0]} 2500'); test(1,'cc_bar'); x(0,'ff2_game_bossteam 3'); now.clear()
def companion_whitelist(b):
    I=idx(); a=others(b)[0]; x(1,bossmenu(a),f'cc_menu "{f("BossMenuH")}" {a} 0 {I["cc_lead"]}'); test(1,f'cc_menu "{f("BossMenuH")}" {a} 0 1')
    for c in others(b)[1:]: x(0,f'cc_as {c} "ff2_boss #{I["cc_multi"]}"')
    print(f'   only {a} chose this boss')
    for i in range(6):
        make(b,'cc_multi'); make(b,'cc_lead'); print('   companion:',[k for k,v in players()[2].items() if v[1]=='cc_second'],flush=True)
def ending_music(b):
    make(b,'cc_lead'); time.sleep(4); print(f'   client {A} picks the song of another boss in the menu, client {B} turns shuffle on'); test(1,f'cc_menu "{f("Music_PlaylistMenuH")}" {A} 0 0',f'cc_call freak_fortress_2.smx "{f("Client.MusicShuffle.set")}" i{B} i1')
    print('   - the round ends (the boss has gamestartup4, the boss of the picked song gamestartup5)'); test(3,'cc_win 2'); now.clear()
def remove_500_points(b): test(1,f'cc_call freak_fortress_2.smx "{f("Client.Queue.set")}" i{B} i1000','cc_pages 1',f'cc_menu "{f("Menu_AddPointsActionH")}" {A} 6 u{B} u{B} u{B} u{B} u{B} u{B} u{B}',f'cc_call freak_fortress_2.smx "{f("Client.Queue.get")}" i{B}')
def database_leftovers(b): test(3,'ff2_query "select 11, 22, 33"',also=r"0-\d '"); kick(A); x(3,'bot -team red -class scout'); print('   - a new player in the place of who left, no change to their ranking'); test(1,f'cc_call freak_fortress_2.smx "{f("Ranking_ShouldUpdate")}" i{A}')
def full_rage_sound(b): make(b,'cc_lead'); a=others(b)[0]; test(1,'cc_watch happy_birthday',*[f'cc_hurt {b} {a} 250']*4,f'cc_call freak_fortress_2.smx "{f("Client.GetCharge")}" i{b} i0','cc_watch')
def full_rage_sound(b): make(b,'cc_lead'); a=others(b)[0]; x(0,'cc_watch happy_birthday'); test(1,*[f'cc_hurt {b} {a} 250']*4,f'ff2test_rage {b}',f'cc_call freak_fortress_2.smx "{f("Client.GetCharge")}" i{b} i0'); test(1,'cc_watch')
def spy_boss_voice(b): make(b,'cc_lead'); a=others(b)[0]; x(3,f'cc_class {a} 8'); print('   not disguised (1 = not replaced)'); test(1,f'cc_voice {a}'); x(4,f'cc_spy {a} {b}'); test(3,f'cc_voice {a}'); print('   server runs:',alive())
def many_buildings(b): make(b,'cc_lead'); test(3,f'cc_build {b} 2 40',f'cc_slot {b} 11'); test(1,'cc_builds')
def multimelee(b): make(b,'cc_multi'); test(1,f'cc_multi {b} {others(b)[0]} 200')
def unlisted_models(b): make(b,'cc_model'); test(3,f'cc_kill {others(b)[0]} {b}'); print('   server runs:',alive())
def unlisted_projectile(b): make(b,'cc_model'); test(3,f'cc_fire {b}'); print('   server runs:',alive())
def remove_only_weapon(b): make(b,'cc_lead'); test(3,f'cc_weapons {b}',f'cc_slot {b} 12'); test(1.6,f'cc_slot {b} 13',f'cc_slot {b} 14',f'cc_weapons {b}'); test(4,f'cc_weapons {b}'); test(1,f'cc_weapons {b}')
def boss_commands(b): n=re.search(rf'TEST\] {b} (.*?) class',players()[3])[1]; test(1,'ff2_checkboss #999',f'ff2_makeboss "{n}" #999',also='Invalid|Created|Exported|created|made')
def folder_handle(b):
    def n(): x(1,'sm_dump_handles cc_h.txt'); o=S.run(f"docker exec {C} sh -c 'cat /home/container/tf/cc_h.txt; rm -f /home/container/tf/cc_h.txt'",shell=True,capture_output=True,text=True).stdout; return sum(1 for l in o.split('\n') if 'freak_fortress_2.smx' in l and 'Directory' in l)
    print('   open folders:',n()); x(3,*['ff2_unloadsubplugins','ff2_loadsubplugins']*3); print('   after loading the abilities 3 more times:',n())
CV=['tf_arena_first_blood','tf_arena_use_queue','mp_forcecamera','mp_humans_must_join_team','mp_teams_unbalance_limit','mp_waitingforplayers_time']
def cvs(): return re.findall(r'"((?:tf_|mp_)\w+)" (?:=|is) "([^"]*)"',x(1,*CV))
def normal_map_settings(b): print('   on the arena map:',cvs()); x(6,'changelevel cp_badlands'); time.sleep(9); print('   on a normal map:',cvs())
def dome_next_map(b):
    make(b,'cc_multi'); test(6,'ff2_game_capture_dome 1','ff2_game_capture_dome_time 2',f'cc_call freak_fortress_2.smx "{f("Dome_Start")}"'); print('   - next map, a normal one'); x(6,'changelevel cp_badlands'); time.sleep(4)
    x(1,'ff2_game_capture_dome 0','ff2_game_capture_dome_time 0','sm plugins unload cc_test','sm plugins load cc_test'); bots(4); x(1,'mp_waitingforplayers_cancel 1'); time.sleep(8); o=[c for c in players()[2]]; test(0,f'cc_build {o[0]} 2 3'); test(1,'cc_who'); test(3,'cc_builds'); test(1,'cc_who')
# ---- abilities
WE,MI='ff2r_weapon_abilities.smx','ff2r_minion_abilities.smx'
def ab(p,k): return FN[now['b'][2] if p=='minion' and now['b'][2] else dict(now['b'][3]).get(p,'main-'+p)].get(k,k)
def stolen_weapon_body(b):
    make(b,'cc_steal'); x(1,'cc_state 1'); test(1,f'cc_weapons {b}',f'cc_active {b} 0',f'cc_wear {b}'); print('   - takes the shield in hand'); test(1,f'cc_active {b} 1'); test(1,f'cc_wear {b}'); print('   - and the first weapon again'); test(1,f'cc_active {b} 0'); test(1,f'cc_wear {b}'); print('   - three more times'); 
    for _ in range(3): x(.5,f'cc_active {b} 1'); x(.5,f'cc_active {b} 0')
    test(1,f'cc_wear {b}'); print('   - the danmaku boss: gets its weapons three times'); make(b,'cc_dmk'); test(1,f'cc_wear {b}')
    for _ in range(3): x(.6,f'cc_call {WE} FF2R_OnBossEquipped i{b} i1')
    test(1,f'cc_wear {b}')
def weapon_swap_leftovers(b):
    make(b,'cc_multi'); make(A,'cc_steal',clear=False); test(1,f'cc_active {A} 2',f'cc_state {A}'); test(1,f'cc_active {A} 0',f'cc_state {A}'); print('   - this boss leaves, a new player in the same place becomes it'); kick(A); x(2,'bot -team red -class soldier'); x(1,f'cc_class {A} 3'); make(A,'cc_steal',clear=False)
    test(1,f'cc_active {A} 2',f'cc_state {A}'); test(1,f'cc_active {A} 0',f'cc_state {A}')
def danmaku_old_hats(b):
    make(b,'cc_multi'); I=idx(); x(1,f'cc_hat {A}',f'cc_hat {B}'); make(b,'cc_dmk'); x(1,f'cc_call {WE} FF2R_OnBossRemoved i{b}'); x(1,f'cc_hat {b}',f'cc_hat {A}',f'cc_hat {B}'); test(1,*[f'cc_wear {k}' for k in (b,A,B)]); print('   - the ability starts'); test(1,f'cc_call {WE} FF2R_OnBossCreated i{b} b{b} i0'); test(1,*[f'cc_wear {k}' for k in (b,A,B)])
def danmaku_rank_loss(b):
    q='ff2_query "select map, rank from ff2_danmaku_v1 where boss=\'cc_dmk\'"'; x(0,'sm_cvar ff2_game_ranks_lose 1')
    make(b,'cc_multi'); I=idx(); x(1,f'cc_call {WE} FF2R_OnBossPrecached b{b} i1 i0'); make(b,'cc_dmk'); x(1,f'cc_call {WE} FF2R_OnBossCreated i{b} b{b} i1'); test(1,q,also=r"0-1 '"); print('   - the boss wins'); test(4,'cc_win 3'); test(2,q,also=r"0-1 '"); x(1,'ff2_query "delete from ff2_danmaku_v1 where boss=\'cc_dmk\'"','sm_cvar ff2_game_ranks_lose 0'); now.clear()
def danmaku_difficulty_text(b): make(b,'cc_dmk'); print('   boss is client',b); test(2,f'cc_slot {b} 21')
def medic_revives(b):
    make(b,'cc_wave'); x(2,f'cc_class {B} 5'); test(1,f'cc_state {B}','cc_markers')
    for i in range(3):
        print(f'   - {A} dies, time {i+1}, one revive for the whole team'); test(1,f'cc_kill {A} {b}'); test(1,'cc_markers',f'cc_medic {B} {A}'); test(.3,'cc_state 1')
        for _ in range(12):
            if 'alive 1' in x(.5,f'cc_state {A}').split(f'TEST]')[-1]: break
        test(1,f'cc_state {A}','cc_medic 0 0')
def revive_in_hazard(b):
    make(b,'cc_wave'); m=[c for c in others(b) if c!=A]; x(0,f'cc_call {MI} "{ab("minion","RevivePlayer")}" i{A} i1 i0',f'cc_move {A} 300'); o=[f'cc_state {k}' for k in (A,max(m))]; test(.3,*o,f'cc_zap {A}',*o)
def minion_refund(b):
    I=idx(); make(b,'cc_gray'); x(2,f'cc_minion {A} {I["cc_multi"]} 3'); 
    for h in (5000,500):
        x(2,f'cc_minion {A} {I["cc_multi"]} 3'); x(.5,f'cc_set {b} charge0 0.0'); test(1,f'cc_hp {A} {h}',f'cc_call {MI} "{ab("minion","OnTraceAttack")}" i{A} r{b} r{b} R50.0 r128 r0 i0 i0',f'cc_key {b} charge0')
def bomb_return(b):
    I=idx(); make(b,'cc_gray'); x(2,f'cc_minion {A} {I["cc_robot"]} 3'); test(2,'cc_flag enable'); test(1,f'cc_flag touch {A}'); test(1,'cc_flag show'); print('   - drops it, and the bomb returns'); test(1,'cc_flag drop'); test(2,'cc_flag reset')
def announce(b,n): return f'cc_call {MI} "{ab("minion","RequestAnnouncement")}" i{n} f0.2 i0'
def engineer_robot_teleporter(b): make(b,'cc_gray'); time.sleep(4); x(0,'cc_sounds 1','cc_watch mvm_'); print('   an Engineer robot dies, there is no teleporter'); test(6,announce(b,1)); x(0,'cc_sounds 0','cc_watch @')
def announcer_another(b):
    make(b,'cc_gray'); time.sleep(4); x(0,'cc_sounds 1')
    for i in range(2): x(0,'cc_watch mvm_'); print(f'   Engineer robot {i+1} arrives'); test(9,announce(b,0))
    x(0,'cc_sounds 0','cc_watch @')
def player_count_formula(b):
    print('   mana starts with "n*10", the timer runs "n" seconds,',len(players()[2]),'players are alive'); make(b,'cc_menu'); test(1,f'cc_key {b} charge9'); make(b,'cc_spell'); test(1,f'cc_key {b} charge9'); make(b,'cc_timed'); x(1,'cc_used rage_cc_timed 0'); time.sleep(2); test(1,'cc_used rage_cc_timed'); print('   - ten seconds later'); time.sleep(10); test(1,'cc_used rage_cc_timed')
def interval_many_players(b):
    TR='ff2r_trigger_abilities.smx'; make(b,'cc_many'); print('   the time is "40-n" to "41-n"')
    for n in (20,33,45): x(.6,f'cc_call {TR} FF2R_OnBossRemoved i{b}',f'cc_call {TR} FF2R_OnAliveChanged2 A0,0,{n-1},1 A0,0,{n-1},1 i4',f'cc_call {TR} FF2R_OnBossCreated i{b} b{b} i0','cc_used rage_cc_timed 0'); print(f'   {n} players alive, 22 seconds'); time.sleep(22); test(1,'cc_used rage_cc_timed')
def steal_weapon(b):
    make(b,'cc_steal'); v=others(b)[0]; x(1,f'cc_class {v} 8'); test(1,f'cc_weapons {b}',f'cc_weapons {v}'); print('   - the boss uses its rage and hits a Spy who holds a revolver'); x(.5,f'cc_active {v} 0'); test(1,f'cc_slot {b} 0',f'cc_hurt {v} {b} 50'); test(1,f'cc_weapons {b}',f'cc_weapons {v}')
def partner_spells(b):
    make(b,'cc_menu'); x(1,'cc_used rage_cc_together 0'); go=f'cc_menup ff2r_menu_abilities.smx {ab("menu","ShowMenuH")} {b} 0'; print('   alone'); test(1,go,'cc_used rage_cc_together 0'); n=dict(re.findall(r'TEST\] (\d+) (.*?) class',players()[3]))[str(A)]; x(1,f'ff2_makeboss "{n}" "#{idx()["cc_multi"]}" 3'); time.sleep(1); print('   with another boss in the team',{k:v for k,v in players()[2].items() if v[1]!='-'}); test(1.5,go,'cc_used rage_cc_together 0')
def heal_over_lives(b):
    make(b,'cc_heal'); print('   boss with 2 lives of 5000 health'); s=f'cc_state {b}'; test(1,s); print('   - rage_damage that heals, at 2000 and at full health'); x(.5,f'cc_hp {b} 2000'); test(1,s,f'cc_slot {b} 15'); test(.5,s); x(.5,f'cc_hp {b} 5000',f'cc_slot {b} 15'); test(.5,s)
    print('   - a shield that heals'); x(1,f'cc_hp {b} 4000',f'cc_slot {b} 16'); test(1,*[f'cc_hurt {b} {A} 700']*4); test(.5,s)
# ---- File Network, with cc_files.smx in its place
def filenet_command_twice(b):
    for _ in range(2):
        x(9,'changelevel arena_lumberyard')
        for _ in range(20):
            if alive(): break
            time.sleep(1)
    time.sleep(3); o=x(3,'ff2_filenetwork','cc_who'); print('   ff2_filenetwork after two map changes prints its list',len(re.findall('Listing',o)),'times; console:',[l for l in o.split('\n') if 'cc_' not in l and 'TEST' not in l][:9])
def filenet(files,fail,t):
    s=open('cfg/cc_second.cfg').read().rstrip(); open('cc_net.cfg','w').write(s[:s.rindex('}')]+'"filenetwork"\n{\n'+''.join(f'"{i+1}" "{f}"\n' for i,f in enumerate(files))+'}\n}\n')
    put('cc_net.cfg','configs/freak_fortress_2/cc_second.cfg'); put('smx/cc_files.smx','plugins/cc_files.smx'); x(2,'sm plugins load cc_files',f'cc_files_fail {fail}'); x(6,'changelevel arena_lumberyard'); time.sleep(4); test(t,'tf_allow_server_hibernation 0','sv_cheats 1','tf_bot_quota 0','bot -team red -class scout')
    x(1,'bot_kick all','sm plugins unload cc_files'); S.run(['docker','exec',C,'rm','-f',T+'/plugins/cc_files.smx']); put('cfg/cc_second.cfg','configs/freak_fortress_2/cc_second.cfg'); now.clear()
def filenet_retry(b): print('   the first two times, a file is not sent'); filenet(['models/player/soldier.mdl','models/player/scout.mdl'],2,28)
def filenet_custom_folder(b):
    d='/home/container/tf/models/bots'; had=S.run(['docker','exec',C,'test','-e',d]).returncode==0; print('   models/bots is a folder of the server itself:',had)
    try: filenet(['models/bots/heavy/bot_heavy.mdl','models/bots/scout/bot_scout.mdl'],0,6)
    finally:
        if not had: S.run(['docker','exec',C,'rm','-rf',d])
NET=['filenet-command-twice','filenet-retry','filenet-custom-folder']
ABI={'heal-over-lives':'attack','stolen-weapon-body':'weapon','weapon-swap-leftovers':'weapon','danmaku-old-hats':'weapon','danmaku-rank-loss':'weapon','danmaku-difficulty-text':'weapon','medic-revives':'minion','revive-in-hazard':'minion','minion-refund':'minion','bomb-return':'minion','engineer-robot-teleporter':'minion','announcer-another':'minion','player-count-formula':'','partner-spells':'menu','interval-many-players':'trigger','steal-weapon':'weapon'}
def abi(c,when):
    if c in ('engineer-robot-teleporter','announcer-another'): return (('minion','sound-'+(c if when=='after' else 'main')),)
    if c=='steal-weapon': return (('weapon','steal-debug'),)
    if c=='interval-many-players': return (('trigger','player-count-formula-trigger' if when=='before' else 'interval-cap'),)
    if when=='before': return (('weapon','text-main'),) if c=='danmaku-difficulty-text' else ()
    if c=='player-count-formula': return tuple((p,f'{c}-{p}') for p in ('menu','spellmenu','trigger'))
    if c=='heal-over-lives': return tuple((p,f'{c}-{p}') for p in ('attack','status'))
    return ((ABI[c],('text-' if c=='danmaku-difficulty-text' else '')+c),)
CORE=['modifier-by-name','modifier-chance','remove-500-points','database-leftovers','boss-commands','weapon-attribute-list','companion-whitelist','new-player-settings','folder-handle','party-leader-left','ending-music','health-bar-new-map','normal-map-settings','dome-next-map']
DEF=['multimelee','remove-only-weapon','many-buildings']; BOTS=['boss-name-language','party-invite-boss','old-party-invites']; ROB=['robots']; SND=['full-rage-sound']; CRASH=['spy-boss-voice','unlisted-models','unlisted-projectile']
def hold(b):
    print('HOLD',b,flush=True)
    for _ in range(600):
        if os.path.exists('stop'): os.remove('stop'); return
        time.sleep(1)
def do(case,b):
    global A,B; A,B=others(b)[:2]
    n=len(errs()); print(f'-- {case} {time.strftime("%T")}',flush=True)
    try: globals()[case.replace('-','_')](b)
    except Exception as e: print('   FAILED',repr(e)[:300],flush=True)
    l=[re.sub(r'^L \S+ - \S+ ','',l)[:190] for l in errs()[n:] if l.strip() and 'issing file' not in l and 'Info (map' not in l and 'session' not in l]; print('   error log:',l[:9],flush=True)
def fresh(b,**k):
    r,b2,p,_=players(); w=now.get('b',('main','main-def',None,())); return b2 if now and r==7 and b2 and len(p)>4 else build(*w[:3],ab=w[3],**k)
def main(want,when):
    if 'hold' in want: hold(build(*[a for a in want if a!='hold'],ab=tuple(tuple(q.split('=')) for q in os.environ.get('AB','').split() ))); return
    w=lambda l:[c for c in l if not want or c in want]
    if 'before' in when:
        print('##### BEFORE',flush=True)
        for core,mi,L_ in (('main',None,w(CORE)+w(DEF)),('bots-main',None,w(BOTS)),('sound-core-main',None,w(SND)),('main','robot-main',w(ROB))):
            b=None
            for c in L_:
                if b is None: b=build(core,'main-def',mi)
                else: b=fresh(b)
                do(c,b)
        for c in w(list(ABI)):
            q=('main','main-def',None,abi(c,'before')); do(c,fresh(0) if now.get('b')==q else build(*q[:3],ab=q[3]))
        for c in w(CRASH): now.clear(); b=build(); do(c,b); up()
        for c in w(NET): do(c,build('files-main'))
    if 'after' in when:
        for c in w(NET): print('##### AFTER',c,flush=True); do(c,build('files-'+c))
        for c in w(list(ABI)): print('##### AFTER',c,flush=True); do(c,build(ab=abi(c,'after')))
        for c in w(CORE+DEF+BOTS+ROB+SND+CRASH):
            print('##### AFTER',c,flush=True)
            a=('sound-core-'+c,'main-def') if c in SND else ('main','unlisted-models' if c=='unlisted-projectile' else c) if c in DEF+['unlisted-models','unlisted-projectile'] else ('bots-'+c,'main-def') if c in BOTS else ('boss-name-language','main-def','robot-boss-name-language') if c in ROB else (c,'main-def')
            do(c,build(*a))
def up():
    for i in range(30):
        if alive(): return
        time.sleep(3)
    print('   server is down, starting it'); S.run(['docker','start',C]); time.sleep(40)
if __name__=='__main__':
    import fcntl; lock=open(f'/tmp/boss-test-{C[:8]}.lock','a'); fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)  # the same as boss-test.py
    K='keep-'+C[:4]; os.makedirs(K,exist_ok=True); os.environ['PYTHONUNBUFFERED']='1'
    keep={P:K+'/core',D:K+'/def',L:K+'/list',**{v:K+'/'+k for k,v in AB.items()}}
    for k,v in keep.items(): S.run(f"docker exec {C} cat {T}/{k} > {v}",shell=True,check=True); assert os.path.getsize(v)>20
    signal.signal(signal.SIGTERM,signal.default_int_handler); a=sys.argv[1:]; when=[z for z in a if z in('before','after')] or ['before','after']
    try:
        for b in BOSS: put(f'cfg/{b}.cfg',f'configs/freak_fortress_2/{b}.cfg')
        put('cfg/characters.cfg',L); put('cc_test.smx','plugins/cc_test.smx'); main([z for z in a if z not in when],when)
    finally:
        up()
        for k,v in keep.items(): put(v,k)
        S.run(['docker','exec',C,'sh','-c',f'cd {T}; rm -f plugins/cc_test.smx plugins/cc_files.smx configs/freak_fortress_2/cc_*.cfg'])
        x(3,'sm plugins unload cc_test','sm plugins unload freak_fortress_2','sm plugins load freak_fortress_2','ff2_game_capture_dome 0','ff2_game_capture_dome_time 0','ff2_game_bossteam 3','sm_cvar ff2_pref_special 0','sm_cvar ff2_game_ranks_lose 0','ff2_game_raids 0.02','tf_bot_quota 0','bot_kick all','changelevel arena_lumberyard')
        print(S.run(['docker','exec','-w',T,C,'md5sum',*keep],capture_output=True,text=True).stdout,S.run(['md5sum',*keep.values()],capture_output=True,text=True).stdout,'RESTORED',flush=True)
