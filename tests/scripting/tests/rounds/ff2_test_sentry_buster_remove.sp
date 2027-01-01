/*
	"rage_sentry_buster" of a boss that is removed before the explosion, like at the start of the next round
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_sentry_buster_remove()
{
	AddStep(Step_BusterStarts);
	AddStep(Step_BusterRemoved);
	AddStep(Step_BusterStays);
}

static bool Step_BusterStarts()
{
	Bosses_UseSlot(Boss, 30, 30);
	Wait(1.0);
	return true;
}

static bool Step_BusterRemoved()
{
	Check(GetEntityMoveType(Boss) == MOVETYPE_NONE, "the boss didn't start to explode");
	
	Bosses_UseSlot(Boss, 31, 31);
	Check(!Client(Boss).IsBoss, "the boss is still there after an ability removed it");
	Check(GetEntityMoveType(Boss) == MOVETYPE_WALK, "the player can't walk after the boss is removed");
	Wait(3.0);
	return true;
}

static bool Step_BusterStays()
{
	Check(IsPlayerAlive(Boss), "the player exploded after the boss was removed");
	
	// Nobody is the boss anymore, so this ends the round
	ForcePlayerSuicide(Boss);
	return true;
}
