/*
	Abilities that start other slots, in a config that doesn't say which
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_no_slot()
{
	AddStep(Step_NoSlot);
	AddStep(Step_NoSlotUsed);
}

static bool Step_NoSlot()
{
	Bosses_UseSlot(Boss, 40, 44);
	Wait(2.0);	// "special_interval" goes on by itself
	return true;
}

static bool Step_NoSlotUsed()
{
	CheckInt(Uses("rage_random_slot", "test forwards"), 1, "uses of \"rage_random_slot\"");
	CheckInt(Uses("special_test_rage"), 0, "uses of slot 0, which nothing should start");
	CheckInt(Uses("special_test_ten"), 0, "uses of slot 10, which nothing should start");
	CheckInt(Uses("special_test_twenty"), 0, "uses of slot 20, which nothing should start");
	CheckInt(Uses("special_test_random"), 1, "uses of slot 45, from a \"rage_random_slot\" with only \"low\"");
	return true;
}
