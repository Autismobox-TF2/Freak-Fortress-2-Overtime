/*
	"special_announcer" tells that a robot with "vip" "1", an Engineer, arrives and dies, each time with the right one of four sounds
*/

#pragma semicolon 1
#pragma newdecls required

static const char AnnouncerSounds[][] = { "arrive", "another", "dead_notele", "dead_tele" };

static int AnnouncerHeard[sizeof(AnnouncerSounds)];

public void Steps_ff2_test_announcer()
{
	AddStep(Step_AnnouncerDeath);
	AddStep(Step_AnnouncerFirst);
	AddStep(Step_AnnouncerFirstDies);
	AddStep(Step_AnnouncerSecond);
	AddStep(Step_AnnouncerTeleporter);
	AddStep(Step_AnnouncerSecondDies);
	AddStep(Step_AnnouncerEnd);
}

static Action OnSound(int clients[MAXPLAYERS], int &numClients, char sample[PLATFORM_MAX_PATH], int &entity, int &channel, float &volume, int &level, int &pitch, int &flags, char soundEntry[PLATFORM_MAX_PATH], int &seed)
{
	char buffer[PLATFORM_MAX_PATH];
	for(int i; i < sizeof(AnnouncerSounds); i++)
	{
		FormatEx(buffer, sizeof(buffer), "announcer_mvm_engbot_%s", AnnouncerSounds[i]);
		if(StrContains(sample, buffer) != -1)
			AnnouncerHeard[i]++;
	}
	return Plugin_Continue;
}

// The game plays a sound once for each player, so this doesn't look at how often
static void CheckHeard(const char[] expected, const char[] what)
{
	for(int i; i < sizeof(AnnouncerSounds); i++)
	{
		if(StrEqual(AnnouncerSounds[i], expected))
			Check(AnnouncerHeard[i] > 0, "the announcer doesn't play \"%s\" when %s", AnnouncerSounds[i], what);
		else
			Check(AnnouncerHeard[i] == 0, "the announcer plays \"%s\" when %s", AnnouncerSounds[i], what);
		
		AnnouncerHeard[i] = 0;
	}
}

static int FindMinion()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && IsPlayerAlive(client) && FF2R_GetClientMinion(client))
			return client;
	}
	
	Check(false, "there is no minion");
	return 0;
}

static void KillMinion()
{
	int minion = FindMinion();
	if(minion)
		ForcePlayerSuicide(minion);
}

static bool Step_AnnouncerDeath()
{
	AddNormalSoundHook(OnSound);
	for(int i; i < sizeof(AnnouncerHeard); i++)
	{
		AnnouncerHeard[i] = 0;
	}
	
	Hurt(FindEnemy(), Boss, 10000.0);	// A minion has to be dead first
	Wait(5.0);	// The announcer says one thing every 4 seconds
	return true;
}

static bool Step_AnnouncerFirst()
{
	Bosses_UseSlot(Boss, 30, 30);
	Wait(5.0);
	return true;
}

static bool Step_AnnouncerFirstDies()
{
	CheckHeard("arrive", "the first Engineer arrives");
	KillMinion();
	Wait(6.0);
	return true;
}

static bool Step_AnnouncerSecond()
{
	CheckHeard("dead_notele", "an Engineer without a Teleporter dies");
	Bosses_UseSlot(Boss, 30, 30);
	Wait(5.0);
	return true;
}

static bool Step_AnnouncerTeleporter()
{
	CheckHeard("another", "the second Engineer arrives");
	
	int minion = FindMinion();
	if(minion)
	{
		float pos[3];
		GetClientAbsOrigin(minion, pos);
		int entity = CreateEntityByName("obj_teleporter");
		TeleportEntity(entity, pos);
		SetEntProp(entity, Prop_Send, "m_iTeamNum", GetClientTeam(minion));
		SetEntPropEnt(entity, Prop_Send, "m_hBuilder", minion);
		SetEntProp(entity, Prop_Data, "m_spawnflags", 4);
		DispatchSpawn(entity);
		SetEntProp(entity, Prop_Send, "m_bPlacing", false);
		SetEntProp(entity, Prop_Send, "m_bBuilding", false);
		SetEntProp(entity, Prop_Send, "m_bDisabled", false);
		SetEntPropFloat(entity, Prop_Send, "m_flPercentageConstructed", 1.0);
	}
	
	Wait(3.0);	// "special_mvm_teleporter" looks every 2 seconds if it is ready
	return true;
}

static bool Step_AnnouncerSecondDies()
{
	KillMinion();
	Wait(6.0);
	return true;
}

static bool Step_AnnouncerEnd()
{
	RemoveNormalSoundHook(OnSound);
	CheckHeard("dead_tele", "an Engineer dies and leaves a Teleporter");
	return true;
}
