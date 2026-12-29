#include <sourcemod>
#include <sdktools>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>
#pragma semicolon 1
#pragma newdecls required
float At; float Rocket;
public void OnPluginStart() { HookEvent("arena_round_start", OnStart, EventHookMode_Pre); RegServerCmd("st_again", C_Again); RegServerCmd("st_mark", C_Mark); RegServerCmd("st_weapon", C_Weapon); }
Action OnStart(Event e, const char[] n, bool d) { At = GetGameTime(); PrintToServer("[TEST] the round starts, waiting %d", GameRules_GetProp("m_bInWaitingForPlayers")); return Plugin_Continue; }
Action C_Again(int a) { Event e = CreateEvent("arena_round_start", true); e.Fire(); return Plugin_Handled; }
Action C_Mark(int a) { At = GetGameTime(); PrintToServer("[TEST] now"); return Plugin_Handled; }
public void FF2R_OnAbility(int client, const char[] ability, AbilityData cfg) { PrintToServer("[TEST] %.2f %s of %d", GetGameTime() - At, ability, client); }
public void OnEntityCreated(int e, const char[] c) { if(StrEqual(c, "tf_projectile_rocket") && GetGameTime() - At < 9.0) { if(GetGameTime() != Rocket) PrintToServer("[TEST] %.2f rocket", GetGameTime() - At); Rocket = GetGameTime(); } }
Action C_Weapon(int a) { for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && FF2R_GetBossData(c)) { char l[200]; for(int s; s < 48; s++) { int w = GetEntPropEnt(c, Prop_Send, "m_hMyWeapons", s); if(w != -1) Format(l, sizeof(l), "%s %d", l, GetEntProp(w, Prop_Send, "m_iItemDefinitionIndex")); } PrintToServer("[TEST] boss %d has weapons%s", c, l); } return Plugin_Handled; }
