/*
	"special_razorback_shield", held from the moment the boss gets it
*/

#pragma semicolon 1
#pragma newdecls required

#define RAZORBACK_WEAPON	200	// Item that the Razorback in the hands is made from

public void Steps_ff2_test_razorback()
{
	AddStep(Step_RazorbackHeld);
	AddStep(Step_RazorbackBlocks);
	AddStep(Step_RazorbackPutAway);
	AddStep(Step_RazorbackTakenAgain);
	AddStep(Step_RazorbackBreaks);
}

static bool HoldsRazorback()
{
	int weapon = GetEntPropEnt(Boss, Prop_Send, "m_hActiveWeapon");
	return weapon != -1 && GetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex") == RAZORBACK_WEAPON;
}

// TF2U_SetPlayerActiveWeapon only switches the weapon of a bot when TF2Utils is there
static void SwitchTo(int slot)
{
	char classname[36];
	GetEntityClassname(GetPlayerWeaponSlot(Boss, slot), classname, sizeof(classname));
	FakeClientCommand(Boss, "use %s", classname);
}

// The Razorbacks that the boss wears on the back
static int CountWorn()
{
	int count;
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "tf_wearable")) != -1)
	{
		if(GetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity") == Boss && GetEntProp(entity, Prop_Send, "m_iItemDefinitionIndex") == 57)
			count++;
	}
	return count;
}

// From the front, because the Razorback doesn't block hits in the back
static int HurtInFront(float damage)
{
	int enemy = FindEnemy();
	float pos[3], ang[3], forwards[3];
	GetEntPropVector(Boss, Prop_Send, "m_vecOrigin", pos);
	GetClientEyeAngles(Boss, ang);
	ang[0] = 0.0;
	GetAngleVectors(ang, forwards, NULL_VECTOR, NULL_VECTOR);
	ScaleVector(forwards, 100.0);
	AddVectors(pos, forwards, pos);
	TeleportEntity(enemy, pos, NULL_VECTOR, NULL_VECTOR);
	
	int health = GetClientHealth(Boss);
	Hurt(Boss, enemy, damage);
	return health - GetClientHealth(Boss);
}

static bool Step_RazorbackHeld()
{
	Check(HoldsRazorback(), "the boss doesn't hold the Razorback at the start");
	Wait(0.5);
	return true;
}

static bool Step_RazorbackBlocks()
{
	CheckInt(HurtInFront(300.0), 0, "damage to a boss that holds the Razorback since the start");
	CheckInt(CountWorn(), 0, "Razorbacks on the back of a boss that holds it");
	
	SwitchTo(TFWeaponSlot_Melee);
	Wait(0.5);
	return true;
}

static bool Step_RazorbackPutAway()
{
	Check(!HoldsRazorback(), "the boss didn't switch to the fists");
	Check(HurtInFront(50.0) > 0, "a hit did no damage while the boss holds the fists");
	CheckInt(CountWorn(), 1, "Razorbacks on the back of a boss that holds the fists");
	
	SwitchTo(TFWeaponSlot_Primary);
	Wait(0.5);
	return true;
}

static bool Step_RazorbackTakenAgain()
{
	Check(HoldsRazorback(), "the boss didn't switch back to the Razorback");
	CheckInt(HurtInFront(300.0), 0, "damage to a boss that took the Razorback again");
	return true;
}

// It still counts the damage from before, so this is more than what is left
static bool Step_RazorbackBreaks()
{
	HurtInFront(600.0);
	Check(!HoldsRazorback(), "the Razorback didn't break");
	Check(HurtInFront(50.0) > 0, "a hit did no damage after the Razorback broke");
	CheckInt(CountWorn(), 0, "Razorbacks on the back after it broke");
	return true;
}
