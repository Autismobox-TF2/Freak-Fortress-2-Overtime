/*
	The abilities for a kill, of which one kills someone else
*/

#pragma semicolon 1
#pragma newdecls required

static int KillsBefore;

public void Steps_ff2_test_kills()
{
	AddStep(Step_Weaken);
	AddStep(Step_KillEnemy);
	AddStep(Step_KilledEnemy);
	AddStep(Step_KilledBoth);
}

// The ability kills this one too
static bool Step_Weaken()
{
	KillsBefore = PlayersAlive[TFTeam_Red];
	
	int enemy = FindEnemy();
	for(int client = 1; client <= MaxClients; client++)
	{
		if(client != enemy && IsClientInGame(client) && !Client(client).IsBoss && IsPlayerAlive(client) && GetClientTeam(client) == TFTeam_Red)
		{
			SetEntityHealth(client, 10);
			break;
		}
	}
	return true;
}

static bool Step_KilledBoth()
{
	CheckInt(KillsBefore - PlayersAlive[TFTeam_Red], 2, "enemies killed by a hit and the ability for kills");
	CheckInt(Uses("special_test_kill"), 2, "uses of the ability for kills");
	CheckInt(Uses("special_test_kill_chain"), 2, "uses of an ability for kills that kills");
	CheckInt(Uses("special_test_kill", "test targets killed"), 2, "times that the killed enemy was the target of the ability for kills");
	
	int target;
	Client(Boss).Cfg.GetInt("target userid", target);
	CheckInt(target, 0, "target of the boss after the abilities for kills");
	return true;
}
