/*
	"special_announcer" tells that a robot with "vip" "1", an Engineer, arrives and dies
*/

#pragma semicolon 1
#pragma newdecls required

static int EngineerArrives;
static int EngineerDies;

public void Steps_ff2_test_announcer()
{
	AddStep(Step_AnnouncerDeath);
	AddStep(Step_AnnouncerMinion);
	AddStep(Step_AnnouncerArrives);
	AddStep(Step_AnnouncerDies);
}

static Action OnSound(int clients[MAXPLAYERS], int &numClients, char sample[PLATFORM_MAX_PATH], int &entity, int &channel, float &volume, int &level, int &pitch, int &flags, char soundEntry[PLATFORM_MAX_PATH], int &seed)
{
	if(StrContains(sample, "announcer_mvm_engbot_arrive") != -1 || StrContains(sample, "announcer_mvm_engbot_another") != -1)
		EngineerArrives++;
	else if(StrContains(sample, "announcer_mvm_engbot_dead") != -1)
		EngineerDies++;
	
	return Plugin_Continue;
}

static int FindMinion()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && IsPlayerAlive(client) && FF2R_GetClientMinion(client))
			return client;
	}
	return 0;
}

static bool Step_AnnouncerDeath()
{
	AddNormalSoundHook(OnSound);
	EngineerArrives = 0;
	EngineerDies = 0;
	
	Hurt(FindEnemy(), Boss, 10000.0);
	Wait(5.0);	// The announcer says one thing every 4 seconds
	return true;
}

static bool Step_AnnouncerMinion()
{
	Bosses_UseSlot(Boss, 30, 30);
	Wait(5.0);
	return true;
}

static bool Step_AnnouncerArrives()
{
	CheckInt(EngineerArrives, 1, "times that the announcer tells that an Engineer arrives");
	
	int minion = FindMinion();
	Check(minion != 0, "there is no minion");
	if(minion)
		ForcePlayerSuicide(minion);
	
	Wait(9.0);
	return true;
}

static bool Step_AnnouncerDies()
{
	RemoveNormalSoundHook(OnSound);
	CheckInt(EngineerDies, 1, "times that the announcer tells that the Engineer died");
	return true;
}
