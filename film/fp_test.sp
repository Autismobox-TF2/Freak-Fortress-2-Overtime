#include <sourcemod>
#include <sdktools>
#pragma semicolon 1
#pragma newdecls required
// fp_old USERID: how the weapon in hand looked before. fp_state USERID: what the player has in first person
public void OnPluginStart() { RegServerCmd("fp_old", Old); RegServerCmd("fp_state", State); }
int Who() { char b[16]; GetCmdArg(1, b, sizeof(b)); return GetClientOfUserId(StringToInt(b)); }
Action Old(int args)
{
	int c = Who(); if(!c) return Plugin_Handled;
	int w = GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon"); if(w == -1) return Plugin_Handled;
	int e = GetEntPropEnt(w, Prop_Send, "m_hExtraWearableViewModel");
	if(e != -1) { RemoveEntity(e); SetEntPropEnt(w, Prop_Send, "m_hExtraWearableViewModel", -1); }
	SetEntProp(w, Prop_Send, "m_bBeingRepurposedForTaunt", false);
	SetEntProp(w, Prop_Send, "m_nCustomViewmodelModelIndex", 0);
	return Plugin_Handled;
}
Action State(int args)
{
	int c = Who(); if(!c) { PrintToServer("FP nobody"); return Plugin_Handled; }
	char a[64], v[128]; int w = GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon");
	if(w != -1) GetEntityClassname(w, a, sizeof(a));
	GetEntPropString(GetEntPropEnt(c, Prop_Send, "m_hViewModel"), Prop_Data, "m_ModelName", v, sizeof(v));
	PrintToServer("FP weapon %s item %d hands %s hidden %d extra %d", a, w == -1 ? -1 : GetEntProp(w, Prop_Send, "m_iItemDefinitionIndex"), v, w == -1 ? -1 : GetEntProp(w, Prop_Send, "m_bBeingRepurposedForTaunt"), w == -1 ? -1 : GetEntPropEnt(w, Prop_Send, "m_hExtraWearableViewModel"));
	return Plugin_Handled;
}
