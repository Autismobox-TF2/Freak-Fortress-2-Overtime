/*
	An ability that makes another boss of the player who uses it, and one that removes the boss.
	The abilities on the same slot come before and after it. When something goes wrong, it is in the error log
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_remove()
{
	AddStep(Step_Replace);
	AddStep(Step_Remove);
}

static bool Step_Replace()
{
	ConfigMap before = Client(Boss).Cfg;
	Bosses_UseSlot(Boss, 25, 25);
	Check(Client(Boss).IsBoss, "the boss is gone after an ability changed it");
	Check(Client(Boss).Cfg != before, "the ability didn't change the boss");
	Wait(0.2);
	return true;
}

static bool Step_Remove()
{
	Bosses_UseSlot(Boss, 26, 26);
	Check(!Client(Boss).IsBoss, "the boss is still there after an ability removed it");
	
	// Nobody is the boss anymore, so this ends the round
	ForcePlayerSuicide(Boss);
	return true;
}
