#include <sourcemod>
#include <sdktools>
#pragma semicolon 1
#pragma newdecls required
// fp_old USERID: how the weapon in hand looked before. fp_state USERID: what the player has in first person
public void OnPluginStart() { RegServerCmd("fp_old", Old); RegServerCmd("fp_state", State); RegServerCmd("fp_shoot", Shoot); }
int Who() { char b[16]; GetCmdArg(1, b, sizeof(b)); return GetClientOfUserId(StringToInt(b)); }
Action Old(int args)
{
	int c = Who(); if(!c) return Plugin_Handled;
	int w = GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon"); if(w == -1) return Plugin_Handled;
	int e = GetEntPropEnt(w, Prop_Send, "m_hExtraWearableViewModel");
	if(e != -1) { RemoveEntity(e); SetEntPropEnt(w, Prop_Send, "m_hExtraWearableViewModel", -1); }
	SetEntProp(w, Prop_Send, "m_bBeingRepurposedForTaunt", false);
	SetEntProp(w, Prop_Send, "m_nCustomViewmodelModelIndex", 0);
	static const char own[][] = {"", "scout", "sniper", "soldier", "demo", "medic", "heavy", "pyro", "spy", "engineer"};
	char m[128]; FormatEx(m, sizeof(m), "models/weapons/c_models/c_%s_arms.mdl", own[GetEntProp(c, Prop_Send, "m_iClass")]);
	SetEntityModel(w, m); SetEntProp(w, Prop_Send, "m_iViewModelIndex", PrecacheModel(m));
	return Plugin_Handled;
}
Action State(int args)
{
	int c = Who(); if(!c) { PrintToServer("FP nobody"); return Plugin_Handled; }
	char a[64], v[128], o[128]; int w = GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon");
	if(w != -1) { GetEntityClassname(w, a, sizeof(a)); GetEntPropString(w, Prop_Data, "m_ModelName", o, sizeof(o)); }
	GetEntPropString(GetEntPropEnt(c, Prop_Send, "m_hViewModel"), Prop_Data, "m_ModelName", v, sizeof(v));
	PrintToServer("FP weapon %s item %d hands %s hidden %d extra %d own %s seq %d", a, w == -1 ? -1 : GetEntProp(w, Prop_Send, "m_iItemDefinitionIndex"), v, w == -1 ? -1 : GetEntProp(w, Prop_Send, "m_bBeingRepurposedForTaunt"), w == -1 ? -1 : GetEntPropEnt(w, Prop_Send, "m_hExtraWearableViewModel"), o, GetEntProp(GetEntPropEnt(c, Prop_Send, "m_hViewModel"), Prop_Send, "m_nSequence"));
	return Plugin_Handled;
}
// fp_shoot USERID: hold the attack button for a second and print every new animation of the hands, and of the weapon in hand
int Shooter; float Until; int Last;
public void OnMapStart() { Shooter = 0; }
public Action OnPlayerRunCmd(int c, int &buttons)
{
	if(c != Shooter) return Plugin_Continue;
	int s = GetEntProp(GetEntPropEnt(c, Prop_Send, "m_hViewModel"), Prop_Send, "m_nSequence");
	if(s != Last) { Last = s; int w = GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon"); PrintToServer("FP plays %d activity %d weapon plays %d", s, w == -1 ? -1 : GetEntProp(w, Prop_Data, "m_IdealActivity"), w == -1 ? -1 : GetEntProp(w, Prop_Send, "m_nSequence")); }
	if(GetGameTime() > Until) { Shooter = 0; PrintToServer("FP shot"); return Plugin_Continue; }
	buttons |= IN_ATTACK; return Plugin_Changed;
}
Action Shoot(int args) { Shooter = Who(); Last = -1; Until = GetGameTime() + 1.6; return Plugin_Handled; }
