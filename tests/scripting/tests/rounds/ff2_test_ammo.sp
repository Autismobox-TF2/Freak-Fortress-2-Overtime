/*
	"rage_endless_ammo"
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_ammo()
{
	AddStep(Step_EndlessAmmo);
	AddStep(Step_EndlessAmmoFilled);
}

// For someone who used up all ammo before
static bool Step_EndlessAmmo()
{
	SetEntProp(FindEnemy(), Prop_Data, "m_iAmmo", 0, _, 1);
	Bosses_UseSlot(Boss, 30, 30);
	Wait(0.5);
	return true;
}

static bool Step_EndlessAmmoFilled()
{
	Check(GetEntProp(FindEnemy(), Prop_Data, "m_iAmmo", _, 1) > 0, "a player with endless ammo has none");
	return true;
}
