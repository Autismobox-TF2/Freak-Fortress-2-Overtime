/*
	"worldmodel" of a weapon in first person. The shovel has one that fits in the hands, the rocket launcher one that doesn't
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_first_person()
{
	AddStep(Step_FirstPersonShovel);
	AddStep(Step_FirstPersonShovelShown);
	AddStep(Step_FirstPersonShotgun);
	AddStep(Step_FirstPersonShotgunShown);
	AddStep(Step_FirstPersonRocketLauncher);
	AddStep(Step_FirstPersonRocketLauncherShown);
	AddStep(Step_FirstPersonShovel);
	AddStep(Step_FirstPersonTaunt);
	AddStep(Step_FirstPersonTauntEnds);
	AddStep(Step_FirstPersonShovelShown);
	AddStep(Step_FirstPersonRemoved);
}

// How many models the boss has in first person, and the last of them
static int CountModels(int &model = -1)
{
	int count;
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "tf_wearable_vm")) != -1)
	{
		if(GetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity") == Boss)
		{
			model = entity;
			count++;
		}
	}
	return count;
}

static void HoldWeapon(int slot)
{
	char classname[36];
	GetEntityClassname(GetPlayerWeaponSlot(Boss, slot), classname, sizeof(classname));
	FakeClientCommand(Boss, "use %s", classname);
	Wait(0.3);
}

static void CheckHolds(int slot, bool custom, const char[] name)
{
	int weapon = GetPlayerWeaponSlot(Boss, slot);
	CheckInt(GetEntPropEnt(Boss, Prop_Send, "m_hActiveWeapon"), weapon, "weapon in hand, %s", name);
	
	int entity = -1;
	CheckInt(CountModels(entity), custom ? 1 : 0, "models in first person with the %s", name);
	CheckInt(GetEntProp(weapon, Prop_Send, "m_bBeingRepurposedForTaunt"), custom ? 1 : 0, "normal model of the %s is hidden", name);
	if(custom && entity != -1)
	{
		CheckInt(GetEntProp(entity, Prop_Send, "m_nModelIndex"), GetEntProp(weapon, Prop_Send, "m_iWorldModelIndex"), "model in first person with the %s", name);
		CheckInt(GetEntPropEnt(entity, Prop_Data, "m_pParent"), GetEntPropEnt(Boss, Prop_Send, "m_hViewModel"), "what the %s is attached to", name);
	}
}

static bool Step_FirstPersonShovel()
{
	HoldWeapon(TFWeaponSlot_Melee);
	return true;
}

static bool Step_FirstPersonShovelShown()
{
	CheckHolds(TFWeaponSlot_Melee, true, "shovel");
	return true;
}

static bool Step_FirstPersonShotgun()
{
	HoldWeapon(TFWeaponSlot_Secondary);
	return true;
}

static bool Step_FirstPersonShotgunShown()
{
	CheckHolds(TFWeaponSlot_Secondary, false, "shotgun");
	CheckInt(GetEntProp(GetPlayerWeaponSlot(Boss, TFWeaponSlot_Melee), Prop_Send, "m_bBeingRepurposedForTaunt"), 0, "normal model of the shovel is hidden while the shotgun is out");
	return true;
}

static bool Step_FirstPersonRocketLauncher()
{
	HoldWeapon(TFWeaponSlot_Primary);
	return true;
}

static bool Step_FirstPersonRocketLauncherShown()
{
	CheckHolds(TFWeaponSlot_Primary, false, "rocket launcher");
	return true;
}

// The game does this at the end of a taunt
static bool Step_FirstPersonTaunt()
{
	TF2_AddCondition(Boss, TFCond_Taunting, 5.0);
	Wait(0.3);
	return true;
}

static bool Step_FirstPersonTauntEnds()
{
	TF2_RemoveCondition(Boss, TFCond_Taunting);
	Wait(0.3);
	return true;
}

static bool Step_FirstPersonRemoved()
{
	TF2_RemoveItem(Boss, GetPlayerWeaponSlot(Boss, TFWeaponSlot_Melee));
	CheckInt(CountModels(), 0, "models in first person after the weapon is gone");
	return true;
}
