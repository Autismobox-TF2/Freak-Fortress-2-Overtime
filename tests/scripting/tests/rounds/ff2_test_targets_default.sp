/*
	"targets" of the abilities in ff2r_default_abilities, and the same abilities without it
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_targets_default()
{
	AddStep(Step_ListedStun);
	AddStep(Step_EveryoneStun);
	AddStep(Step_StunOver);
	AddStep(Step_Overlays);
	AddStep(Step_Ubers);
	AddStep(Step_UbersOver);
	AddStep(Step_NewWeapons);
}

static void Use(int slot)
{
	Bosses_UseSlot(Boss, slot, slot);
}

static bool Step_ListedStun()
{
	FindListed();
	Use(30);
	Wait(0.2);
	return true;
}

static bool IsStunned(int client)
{
	return TF2_IsPlayerInCondition(client, TFCond_Dazed);
}

static bool Step_EveryoneStun()
{
	CheckWho("a stun with \"targets\"", IsStunned, true, Enemies_Listed);
	Use(31);
	Wait(0.2);
	return true;
}

static bool Step_StunOver()
{
	CheckWho("a stun without \"targets\"", IsStunned, true, Enemies_All);	// The boss still from the one before
	Wait(2.0);
	return true;
}

static bool HasListedOverlay(int client)
{
	char overlay[64];
	GetEntPropString(client, Prop_Send, "m_szScriptOverlayMaterial", overlay, sizeof(overlay));
	return StrEqual(overlay, "test/listed");
}

static bool HasAllOverlay(int client)
{
	char overlay[64];
	GetEntPropString(client, Prop_Send, "m_szScriptOverlayMaterial", overlay, sizeof(overlay));
	return StrEqual(overlay, "test/all");
}

static bool Step_Overlays()
{
	FindListed();
	Use(32);
	CheckWho("an overlay with \"targets\"", HasListedOverlay, true, Enemies_Listed);
	Use(33);
	CheckWho("an overlay without \"targets\"", HasAllOverlay, false, Enemies_All);
	return true;
}

static bool IsInvulnerable(int client)
{
	return TF2_IsPlayerInCondition(client, TFCond_UberchargedOnTakeDamage) && !GetEntProp(client, Prop_Data, "m_takedamage");
}

static bool CanBeHurt(int client)
{
	return !TF2_IsPlayerInCondition(client, TFCond_UberchargedOnTakeDamage) && GetEntProp(client, Prop_Data, "m_takedamage") == 2;
}

static bool Step_Ubers()
{
	Use(34);
	CheckWho("invulnerability with \"targets\"", IsInvulnerable, false, Enemies_Listed);
	Use(35);
	CheckWho("invulnerability without \"targets\"", IsInvulnerable, true, Enemies_Listed);	// The two still from the one before
	Wait(1.5);
	return true;
}

static bool Step_UbersOver()
{
	CheckWho("the end of the invulnerability", CanBeHurt, true, Enemies_All);
	return true;
}

static bool HasBat(int client)
{
	int weapon = GetPlayerWeaponSlot(client, TFWeaponSlot_Melee);
	return weapon != -1 && GetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex") == 44;
}

static bool Step_NewWeapons()
{
	CheckWho("the melee weapon before", HasBat, false, Enemies_None);
	Use(36);
	CheckWho("a new weapon with \"targets\"", HasBat, false, Enemies_Listed);
	Use(37);
	CheckWho("a new weapon without \"targets\"", HasBat, true, Enemies_Listed);
	return true;
}
