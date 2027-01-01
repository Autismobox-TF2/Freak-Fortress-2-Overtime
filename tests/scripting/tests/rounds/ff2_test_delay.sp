/*
	The target of a slot that starts later
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_delay()
{
	AddStep(Step_DelayOn);
	AddStep(Step_DelayOnOther);
	AddStep(Step_DelayedOnOther);
}

// A slot about a player, which starts another one later
static bool Step_DelayOn()
{
	Bosses_UseSlotOn(Boss, 32, FindEnemy());
	Wait(0.5);
	return true;
}

// The same, but an ability in between chose another target, here nobody
static bool Step_DelayOnOther()
{
	CheckInt(Uses("special_test_delayed"), 1, "uses of a delayed ability");
	CheckInt(Uses("special_test_delayed", "test targets"), 1, "times that the player of the slot was the target after the delay");
	
	Bosses_UseSlotOn(Boss, 31, FindEnemy());
	Wait(0.5);
	return true;
}

static bool Step_DelayedOnOther()
{
	CheckInt(Uses("special_test_delayed"), 2, "uses of a delayed ability after the second time");
	CheckInt(Uses("special_test_delayed", "test targets"), 1, "times that there was a target after another ability chose nobody");
	return true;
}
