/*
	"special_interval" uses an ability that makes a new boss of the same player, who has "special_interval" too
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_interval()
{
	AddStep(Step_IntervalWait);
	AddStep(Step_IntervalUses);
}

static bool Step_IntervalWait()
{
	Wait(3.3);
	return true;
}

static bool Step_IntervalUses()
{
	// Every half second, and a bit before this test started
	int uses = Uses("special_test_replace");
	Check(uses > 3 && uses < 10, "used %d times in 3.3 seconds, with half a second between", uses);
	return true;
}
