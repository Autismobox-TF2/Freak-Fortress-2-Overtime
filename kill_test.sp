#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>
#pragma semicolon 1
#pragma newdecls required
int Deaths[MAXPLAYERS+1], Feigns, Uses, Nested, Most; bool Count_; int Last, Saw[MAXPLAYERS+1];
public void OnPluginStart() { RegServerCmd("kt_go", C_Go); RegServerCmd("kt_who", C_Who); RegServerCmd("kt_after", C_After); HookEvent("player_death", OnDeath, EventHookMode_Pre); }
Action OnDeath(Event e, const char[] n, bool d) { int v = GetClientOfUserId(e.GetInt("userid")); if(e.GetInt("death_flags") & TF_DEATHFLAG_DEADRINGER) Feigns++; else Deaths[v]++; Last = v; return Plugin_Continue; }
public Action FF2R_OnAbilityPre(int client, const char[] ability, AbilityData cfg, bool &result) { if(Count_) { Uses++; Saw[Last]++; if(++Nested > Most) Most = Nested; } return Plugin_Continue; }
public void FF2R_OnAbilityPost(int client, const char[] ability, AbilityData cfg) { if(Count_) Nested--; }
public void FF2R_OnAbility(int client, const char[] ability, AbilityData cfg)
{
	for(int t = 1; t <= MaxClients; t++) if(IsClientInGame(t) && IsPlayerAlive(t) && GetClientTeam(t) != GetClientTeam(client))
	{
		if(StrEqual(ability, "rage_test_hurt")) SDKHooks_TakeDamage(t, client, client, 60.0, DMG_GENERIC, _, _, _, false);
		else if(StrEqual(ability, "rage_test_suicide") && GetClientHealth(t) < 100) ForcePlayerSuicide(t);
	}
}
// kt_go <boss> <victim> <weak others> <feign>: everybody else has 5000 health, the weak ones have 30
Action C_Go(int args)
{
	int b = GetCmdArgInt(1), v = GetCmdArgInt(2), weak = GetCmdArgInt(3), feign = GetCmdArgInt(4), w;
	for(int t = 1; t <= MaxClients; t++) { Deaths[t] = Saw[t] = 0; if(IsClientInGame(t) && IsPlayerAlive(t) && GetClientTeam(t) != GetClientTeam(b)) { TF2_RemoveCondition(t, TFCond_Ubercharged); SetEntityHealth(t, t == v ? (feign ? 125 : 30) : w++ < weak ? 30 : 5000); } }
	Uses = Nested = Most = Feigns = 0; Count_ = true;
	if(feign) SetEntProp(v, Prop_Send, "m_bFeignDeathReady", 1);
	SDKHooks_TakeDamage(v, b, b, feign ? 40.0 : 500.0, DMG_CLUB, _, _, _, false);
	Count_ = false; int dead, twice, sum, hurt, saw; for(int t = 1; t <= MaxClients; t++) if(Saw[t]) saw++;
	for(int t = 1; t <= MaxClients; t++) if(IsClientInGame(t) && GetClientTeam(t) != GetClientTeam(b)) { if(Deaths[t]) dead++; if(Deaths[t] > 1) twice++; sum += Deaths[t]; if(t != v && IsPlayerAlive(t) && !hurt) hurt = 5000 - GetClientHealth(t); }
	PrintToServer("[TEST] killed %d (%d more than once, %d deaths, %d faked), abilities %d, for %d different victims, most inside each other %d, a survivor lost %d, victim alive %d hp %d", dead, twice, sum, Feigns, Uses, saw, Most, hurt, IsPlayerAlive(v), GetClientHealth(v));
	RequestFrame(F_After, v); return Plugin_Handled;
}
void F_After(int v) { RequestFrame(F_After2, v); }
void F_After2(int v) { PrintToServer("[TEST] two frames later: alive %d, god mode %d", IsPlayerAlive(v), (GetEntityFlags(v) & FL_GODMODE) != 0); }
// kt_after <boss> <victim>: respawn, can they be hurt again
Action C_After(int args) { int b = GetCmdArgInt(1), v = GetCmdArgInt(2); TF2_RespawnPlayer(v); TF2_RemoveCondition(v, TFCond_Ubercharged); int h = GetClientHealth(v); SDKHooks_TakeDamage(v, b, b, 20.0, DMG_CLUB); PrintToServer("[TEST] respawned with %d, then hurt: %d, god mode %d", h, GetClientHealth(v), (GetEntityFlags(v) & FL_GODMODE) != 0); return Plugin_Handled; }
Action C_Who(int args) { return Plugin_Handled; }
