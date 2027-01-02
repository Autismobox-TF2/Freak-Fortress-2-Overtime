/*
	The "targets" section of abilities. Its tests are in targets.sp, and run in ff2_test_abilities when this boss uses its rage
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_targets()
{
	AddStep(Step_Targets);
	AddStep(Step_Settled);
}

static bool Step_Targets()
{
	Bosses_UseSlot(Boss, 30, 30);
	CheckInt(Uses("rage_test_targets"), 1, "uses of the ability that tests the targets");
	return true;
}

// The random tests with everyone still take half a minute
static bool Step_Settled()
{
	return Uses("rage_test_targets", "test settled") > 0;
}
