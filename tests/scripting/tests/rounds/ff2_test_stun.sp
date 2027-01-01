/*
	"rage_stun" and "rage_stunsg", with and without "scaling"
*/

#pragma semicolon 1
#pragma newdecls required

enum struct StunCase
{
	int Slot;
	int Health;		// Of the player, or the level of the sentry gun, which is 0 for a mini-sentry
	bool Marked;	// For death
	float Taken;	// Damage multiplier of the player
	float Expected;	// Seconds
}

// The first slot of both abilities leaves "scaling" out, the second one turns it off. Their duration is 2 seconds
static const StunCase StunCases[] =
{
	{30, 150, false, 1.0, 2.0},
	{30, 10, false, 1.0, 2.28},
	{30, 300, false, 1.0, 1.7},
	{30, 2000, false, 1.0, 1.25},
	{30, 150, true, 1.0, 2.7},
	{30, 150, false, 0.5, 1.0},
	{31, 10, false, 1.0, 2.0},
	{31, 2000, false, 1.0, 2.0},
	{31, 150, true, 1.0, 2.0},
	{31, 150, false, 0.5, 2.0},
	{32, 0, false, 1.0, 1.6},
	{32, 1, false, 1.0, 2.0},
	{32, 3, false, 1.0, 2.4},
	{33, 0, false, 1.0, 2.0},
	{33, 3, false, 1.0, 2.0}
};

static int StunTried;
static int StunTarget;	// Player or sentry gun
static float StunSince;

public void Steps_ff2_test_stun()
{
	StunTried = 0;
	for(int i; i < sizeof(StunCases); i++)
	{
		AddStep(Step_Stun);
		AddStep(Step_StunOver);
	}
}

static bool Step_Stun()
{
	StunCase stun;
	stun = StunCases[StunTried];
	
	if(stun.Slot > 31)
	{
		float pos[3];
		GetClientAbsOrigin(Boss, pos);
		pos[2] += 200.0;
		
		StunTarget = CreateEntityByName("obj_sentrygun");
		DispatchKeyValueVector(StunTarget, "origin", pos);
		DispatchSpawn(StunTarget);
		SetEntProp(StunTarget, Prop_Send, "m_iTeamNum", GetClientTeam(FindEnemy()));
		SetEntProp(StunTarget, Prop_Send, "m_bPlacing", false);
		SetEntProp(StunTarget, Prop_Send, "m_bCarried", false);
		SetEntProp(StunTarget, Prop_Send, "m_bDisabled", false);
		SetEntProp(StunTarget, Prop_Send, "m_bMiniBuilding", stun.Health == 0);
		SetEntProp(StunTarget, Prop_Send, "m_iUpgradeLevel", stun.Health ? stun.Health : 1);
	}
	else
	{
		StunTarget = FindEnemy();
		SetEntityHealth(StunTarget, stun.Health);
		if(stun.Marked)
			TF2_AddCondition(StunTarget, TFCond_MarkedForDeath);
		if(stun.Taken != 1.0)
			Attrib_Set(StunTarget, "dmg taken increased", 412, stun.Taken);
	}
	
	StunSince = GetGameTime();
	Bosses_UseSlot(Boss, stun.Slot, stun.Slot);
	
	// The ability starts a frame later
	Wait(0.3);
	return true;
}

static bool Step_StunOver()
{
	StunCase stun;
	stun = StunCases[StunTried];
	
	bool building = stun.Slot > 31;
	float time = GetGameTime() - StunSince;
	bool stunned = building ? view_as<bool>(GetEntProp(StunTarget, Prop_Send, "m_bDisabled")) : TF2_IsPlayerInCondition(StunTarget, TFCond_Dazed);
	if(stunned && time < 5.0)
		return false;
	
	// The timers that start the ability and end a stun can each be a tenth of a second late
	float late = time - stun.Expected;
	Check(late > -0.05 && late < 0.25, "stun of slot %d, with %s %d%s and damage taken x%.1f: expected %.2f seconds, found %.2f",
		stun.Slot, building ? "level" : "health", stun.Health, stun.Marked ? ", marked for death" : "", stun.Taken, stun.Expected, time);
	
	if(building)
	{
		RemoveEntity(StunTarget);
	}
	else
	{
		TF2_RemoveCondition(StunTarget, TFCond_MarkedForDeath);
		if(stun.Taken != 1.0)
			Attrib_Remove(StunTarget, "dmg taken increased", 412);
	}
	
	StunTried++;
	Wait(0.3);
	return true;
}
