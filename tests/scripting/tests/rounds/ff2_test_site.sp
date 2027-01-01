/*
	The examples of the boss creator for release 1.3.1323. Only for a test, never merge this
*/

#pragma semicolon 1
#pragma newdecls required

static int SiteHealth[MAXPLAYERS + 1];

public void Steps_ff2_test_site()
{
	AddStep(Step_SiteRage);
	AddStep(Step_SiteRaged);
	AddStep(Step_SiteKill);
	AddStep(Step_SiteLife);
}

static float SiteNumber(const char[] key)
{
	float value = -1.0;
	Client(Boss).Cfg.GetFloat(key, value);
	return value;
}

static bool Step_SiteRage()
{
	float pos[3];
	GetClientAbsOrigin(Boss, pos);
	int near;
	for(int client = 1; client <= MaxClients; client++)
	{
		SiteHealth[client] = 0;
		if(client == Boss || !IsClientInGame(client) || !IsPlayerAlive(client) || GetClientTeam(client) == GetClientTeam(Boss))
			continue;
		
		// Two nearby, the others far away
		float to[3];
		to = pos;
		to[0] += near < 2 ? 100.0 * (near + 1) : 1500.0;
		near++;
		TeleportEntity(client, to, NULL_VECTOR, {0.0, 0.0, 0.0});
		// Not more than their normal health, as that drops by itself
		SetEntityHealth(client, GetEntProp(client, Prop_Data, "m_iMaxHealth"));
		SiteHealth[client] = near <= 2 ? 1 : 2;
	}
	Check(near > 2, "only %d enemies", near);
	
	CheckFloat(SiteNumber("special_timer.interval"), 20.0, "time of the timer before a rage");
	Bosses_UseSlot(Boss, 0, 0);
	
	TF2_AddCondition(Boss, TFCond_Dazed, 3.0);
	TF2_AddCondition(Boss, TFCond_OnFire, 3.0);
	TF2_IgnitePlayer(Boss, FindEnemy());
	return true;
}

static bool Step_SiteRaged()
{
	CheckFloat(SiteNumber("special_timer.interval"), 18.0, "time of the timer after a rage");
	Check(!TF2_IsPlayerInCondition(Boss, TFCond_Dazed), "the boss is stunned");
	Check(!TF2_IsPlayerInCondition(Boss, TFCond_OnFire), "the boss burns");
	
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!SiteHealth[client] || !IsClientInGame(client))
			continue;
		
		bool near = SiteHealth[client] == 1;
		CheckInt(GetEntProp(client, Prop_Data, "m_iMaxHealth") - GetClientHealth(client), near ? 50 : 0, "damage of a %s enemy", near ? "near" : "far");
		Check((GetEntityMoveType(client) == MOVETYPE_NONE || TF2_IsPlayerInCondition(client, TFCond_FreezeInput) || (GetEntityFlags(client) & FL_FROZEN)) == near, "a %s enemy is%s frozen", near ? "near" : "far", near ? " not" : "");
		
		// So that the rages below don't kill anyone
		SetEntityHealth(client, 1000);
	}
	
	for(int i; i < 10; i++)
	{
		Bosses_UseSlot(Boss, 0, 0);
	}
	CheckFloat(SiteNumber("special_timer.interval"), 6.0, "time of the timer after many rages");
	return true;
}

static bool Step_SiteKill()
{
	CheckFloat(SiteNumber("special_mobility.upward"), 750.0, "speed of the jump before a kill");
	Bosses_UseSlot(Boss, 4, 4);
	CheckFloat(SiteNumber("special_mobility.upward"), 900.0, "speed of the jump after a kill");
	for(int i; i < 10; i++)
	{
		Bosses_UseSlot(Boss, 4, 4);
	}
	CheckFloat(SiteNumber("special_mobility.upward"), 1500.0, "speed of the jump after many kills");
	return true;
}

static bool Step_SiteLife()
{
	Client(Boss).SetCharge(0, 20.0);
	Hurt(Boss, FindEnemy(), GetClientHealth(Boss) + 100.0);
	CheckInt(Client(Boss).Lives, 1, "lives");
	CheckFloat(Client(Boss).GetCharge(0), 100.0, "rage after losing a life");
	return true;
}
