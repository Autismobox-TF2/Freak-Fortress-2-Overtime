/*
	"rage_block_weapon" on a Spy, who has the Sapper between the knife and the revolver. Without a building to sap, the Sapper can't be taken out
*/

#pragma semicolon 1
#pragma newdecls required

static int Spy;

public void Steps_ff2_test_block_weapon()
{
	AddStep(Step_BlockBefore);
	AddStep(Step_BlockUse);
	AddStep(Step_BlockAfter);
}

static int GetHeldSlot()
{
	int weapon = GetEntPropEnt(Spy, Prop_Send, "m_hActiveWeapon");
	for(int slot; slot < 6; slot++)
	{
		if(weapon != -1 && GetPlayerWeaponSlot(Spy, slot) == weapon)
			return slot;
	}
	return -1;
}

static void TakeKnife()
{
	FakeClientCommand(Spy, "use tf_weapon_knife");
}

static bool Step_BlockBefore()
{
	Spy = FindEnemy();
	TF2_SetPlayerClass(Spy, TFClass_Spy, _, false);
	TF2_RegeneratePlayer(Spy);
	TakeKnife();
	Wait(0.5);
	return true;
}

static bool Step_BlockUse()
{
	CheckInt(GetHeldSlot(), TFWeaponSlot_Melee, "weapon of the Spy before it is blocked");
	Bosses_UseSlot(Boss, 30, 30);
	CheckInt(GetHeldSlot(), TFWeaponSlot_Primary, "weapon of the Spy when the knife is blocked");
	TakeKnife();
	Wait(0.5);
	return true;
}

static bool Step_BlockAfter()
{
	CheckInt(GetHeldSlot(), TFWeaponSlot_Primary, "weapon of the Spy after trying to take the knife");
	return true;
}
