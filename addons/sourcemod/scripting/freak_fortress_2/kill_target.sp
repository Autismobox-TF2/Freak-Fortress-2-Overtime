/*
	Who a boss just killed, for the parts that slot 4 starts. They run before the plugins hear of the death

	Also works for what starts later: a part that waits keeps GetKilledUserId, and gives it to DoSlotsForKill
*/

#pragma semicolon 1
#pragma newdecls required

static int JustKilled[MAXTF2PLAYERS];	// Userid of who this player killed last
static int JustKilledTick[MAXTF2PLAYERS];	// When

void KillTarget_PluginStart()
{
	HookEvent("player_death", OnKillTarget, EventHookMode_Pre);
}

// Before FF2 Rewrite starts slot 4, so its parts know who died
static Action OnKillTarget(Event event, const char[] name, bool dontBroadcast)
{
	int client = GetClientOfUserId(event.GetInt("userid"));
	int attacker = GetClientOfUserId(event.GetInt("attacker"));
	if(client && attacker && attacker != client)
	{
		JustKilled[attacker] = event.GetInt("userid");
		JustKilledTick[attacker] = GetGameTickCount();
	}
	return Plugin_Continue;
}

// 0 when the slot that runs now has nothing to do with a kill. The player can have left since then
stock int GetKilledUserId(int client)
{
	BossData boss = FF2R_GetBossData(client);
	int userid = boss ? boss.GetInt("killed userid") : 0;
	if(userid)
		return userid;
	
	return JustKilledTick[client] == GetGameTickCount() ? JustKilled[client] : 0;
}

// Activates slots for a kill from a while ago. The normal target of the boss stays the same
stock void DoSlotsForKill(int client, int userid, ConfigData cfg, const char[] lowKey, const char[] highKey)
{
	BossData boss = FF2R_GetBossData(client);
	int before = boss.GetInt("killed userid");
	boss.SetInt("killed userid", userid);
	DoSlots(client, cfg, lowKey, highKey);
	
	// The slots can have changed the boss
	boss = FF2R_GetBossData(client);
	if(boss)
		boss.SetInt("killed userid", before);
}
