/*
	The hands of a Heavy with a Grenade Launcher, which would cover the screen with the Heavy's own hands
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_clear_view()
{
	AddStep(Step_ClearViewLauncher);
	AddStep(Step_ClearViewFists);
	AddStep(Step_ClearViewDone);
}

static void HoldWeapon(const char[] classname)
{
	FakeClientCommand(Boss, "use %s", classname);
	Wait(0.3);
}

static void CheckHands(const char[] expected, const char[] weapon)
{
	char model[PLATFORM_MAX_PATH];
	GetEntPropString(GetEntPropEnt(Boss, Prop_Send, "m_hViewModel"), Prop_Data, "m_ModelName", model, sizeof(model));
	CheckString(model, expected, "hands with the %s", weapon);
	
	// The game picks the animations from this model, so it has to be the same
	GetEntPropString(GetEntPropEnt(Boss, Prop_Send, "m_hActiveWeapon"), Prop_Data, "m_ModelName", model, sizeof(model));
	CheckString(model, expected, "animations of the %s", weapon);
}

static bool Step_ClearViewLauncher()
{
	HoldWeapon("tf_weapon_grenadelauncher");
	return true;
}

static bool Step_ClearViewFists()
{
	CheckHands("models/weapons/c_models/c_demo_arms.mdl", "Grenade Launcher");
	HoldWeapon("tf_weapon_fists");
	return true;
}

static bool Step_ClearViewDone()
{
	CheckHands("models/weapons/c_models/c_heavy_arms.mdl", "gloves");
	return true;
}
