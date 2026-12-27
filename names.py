import json,glob,os
exec(open('pubs.inc').read())
want=set('BossMenuH PartyMenuH PartyInviteH CreatePartyH Preference_FinishParty Preference_ApplyDifficulty AddPointsMenu Menu_AddPointsActionH Client.Queue.get Client.Queue.set Client.NoChanges.get Client.NoChanges.set Client.GetLoadout Client.SetLoadout Client.MusicShuffle.set Music_PlaylistMenuH Client.GetCharge Ranking_ShouldUpdate Dome_Start Preference_BossMenu Preference_DifficultyMenu FF2R_OnBossCreated RevivePlayer OnTraceAttack RequestAnnouncement ShowMenuH'.split())
m={}
for f in glob.glob('smx/*.smx'):
    d={}
    for n in pubs(f):
        s=n.split('.',2)
        if n[0]=='.' and s[2] in want: d[s[2]]=n
    m[os.path.basename(f)[:-4]]=d
json.dump(m,open('fn.json','w'))
