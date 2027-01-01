/*
	"rage_target_each". Its tests are in targets.sp, and run in ff2_test_abilities when this boss uses these slots
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_each()
{
	AddStep(Step_Each);
	AddStep(Step_EachAimed);
	AddStep(Step_EachDelay);
}

static bool Step_Each()
{
	Bosses_UseSlot(Boss, 30, 30);
	CheckInt(Uses("rage_test_each"), 1, "uses of the ability that tests each target");
	return true;
}

static bool Step_EachAimed()
{
	Bosses_UseSlot(Boss, 32, 32);
	CheckInt(Uses("rage_test_each_aimed"), 1, "uses of the ability that tests the enemy under the crosshair");
	Wait(1.0);
	return true;
}

static bool Step_EachDelay()
{
	Bosses_UseSlot(Boss, 31, 31);
	CheckInt(Uses("rage_test_each_delay"), 1, "uses of the ability that tests delays");
	Wait(1.0);
	return true;
}
