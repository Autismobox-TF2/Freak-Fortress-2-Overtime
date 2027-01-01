/*
	An ability that removes the boss when it loses a life, with a hit that costs more than one
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_remove_life()
{
	AddStep(Step_RemoveLife);
}

static bool Step_RemoveLife()
{
	Hurt(Boss, FindEnemy(), GetClientHealth(Boss) * 2.5);
	Check(!Client(Boss).IsBoss, "the boss is still there after losing a life");
	Check(IsPlayerAlive(Boss), "the player died, and not only the boss");
	
	// Nobody is the boss anymore, so this ends the round
	ForcePlayerSuicide(Boss);
	return true;
}
