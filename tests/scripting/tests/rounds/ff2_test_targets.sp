/*
	The "targets" section of abilities. Its tests are in targets.sp, and run in ff2_test_abilities when this boss uses its rage
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_targets()
{
	AddStep(Step_Targets);
}

static bool Step_Targets()
{
	Bosses_UseSlot(Boss, 30, 30);
	CheckInt(Uses("rage_test_targets"), 1, "uses of the ability that tests the targets");
	return true;
}
