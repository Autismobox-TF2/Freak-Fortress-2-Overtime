/*
	"rage_hits", with an ability that hits every enemy
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_hits()
{
	AddStep(Step_Hits);
	AddStep(Step_HitsOnce);
}

// The ability that a hit activates hurts every enemy
static bool Step_Hits()
{
	Bosses_UseSlot(Boss, 27, 27);
	
	int enemy = FindEnemy();
	TF2_RemoveCondition(enemy, TFCond_Ubercharged);
	Hurt(enemy, Boss, 10.0);
	Wait(0.6);
	return true;
}

static bool Step_HitsOnce()
{
	CheckInt(Uses("special_test_hits"), 1, "uses of the ability for hits after one hit");
	return true;
}
