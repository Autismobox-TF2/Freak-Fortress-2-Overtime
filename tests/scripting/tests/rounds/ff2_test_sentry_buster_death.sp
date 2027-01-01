/*
	"rage_sentry_buster" on the slot of the boss's death. It may not explode once that player is alive again
*/

#pragma semicolon 1
#pragma newdecls required

static int BonusTime;

public void Steps_ff2_test_sentry_buster_death()
{
	AddStep(Step_BusterDies);
	AddStep(Step_BusterRespawns);
	AddStep(Step_BusterLives);
}

static bool Step_BusterDies()
{
	// Enough time to look at the player before the next round
	ConVar cvar = FindConVar("mp_bonusroundtime");
	BonusTime = cvar.IntValue;
	cvar.IntValue = 10;
	
	Hurt(Boss, FindEnemy(), 1000000.0);
	Check(!IsPlayerAlive(Boss), "the boss survived");
	Wait(0.5);
	return true;
}

static bool Step_BusterRespawns()
{
	TF2_RespawnPlayer(Boss);
	Check(IsPlayerAlive(Boss), "the player didn't respawn");
	Wait(4.0);
	return true;
}

static bool Step_BusterLives()
{
	Check(IsPlayerAlive(Boss), "the player exploded after the respawn");
	FindConVar("mp_bonusroundtime").IntValue = BonusTime;
	return true;
}
