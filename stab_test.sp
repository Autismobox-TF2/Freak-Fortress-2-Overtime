#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>
#pragma semicolon 1
#pragma newdecls required
int Who, At; float End; bool Garden;
// A real hit with the Market Gardener in the air
Action C_Garden(int a) { int c = GetCmdArgInt(1); TF2_RemoveWeaponSlot(c, 2); int w = CreateEntityByName("tf_weapon_shovel"); SetEntProp(w, Prop_Send, "m_iItemDefinitionIndex", 416); SetEntProp(w, Prop_Send, "m_bInitialized", 1); SetEntProp(w, Prop_Send, "m_iEntityQuality", 6); SetEntProp(w, Prop_Send, "m_iEntityLevel", 1); DispatchSpawn(w); EquipPlayerWeapon(c, w); Garden = true; return Plugin_Handled; }
Action C_Hit(int a) { int v = GetCmdArgInt(1); PrintToServer("[SB] hit on %d", v); SDKHooks_TakeDamage(v, GetCmdArgInt(2), GetCmdArgInt(2), 10.0, DMG_CLUB|DMG_PREVENT_PHYSICS_FORCE, _, _, _, false); return Plugin_Handled; }
int Hopper, Hops; float HopZ, HopMax, HopEnd; bool HopAir;
Action C_Hop(int a) { Hopper = GetCmdArgInt(1); float p[3]; GetClientAbsOrigin(Hopper, p); HopZ = p[2]; HopMax = 0.0; Hops = 0; HopEnd = GetGameTime() + 4.0; return Plugin_Handled; }
public void OnGameFrame() { if(!HopEnd) return; if(GetGameTime() > HopEnd) { HopEnd = 0.0; float q[3]; GetClientAbsOrigin(Hopper, q); PrintToServer("[SB] %d hops in 4 seconds, highest %.0f, now %.0f", Hops, HopMax, q[2] - HopZ); return; }
	float p[3], v[3]; GetClientAbsOrigin(Hopper, p); GetEntPropVector(Hopper, Prop_Data, "m_vecAbsVelocity", v); if(p[2] - HopZ > HopMax) HopMax = p[2] - HopZ; bool up = v[2] > 270.0; if(up && !HopAir) Hops++; HopAir = up; }
int Shooter; float ShootEnd; int WatchB, Shots; Handle WatchT;
Action C_Watch(int a) { WatchB = GetCmdArgInt(1); delete WatchT; if(WatchB) WatchT = CreateTimer(0.5, T_Watch, _, TIMER_REPEAT); return Plugin_Handled; }
Action T_Watch(Handle t) { for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && IsPlayerAlive(c) && FF2R_GetBossData(c)) { int w = GetPlayerWeaponSlot(c, 0); if(w == -1) w = GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon"); if(w == -1) continue; char n[64]; GetEntityClassname(w, n, sizeof(n)); int k = GetEntProp(w, Prop_Send, "m_iPrimaryAmmoType"); PrintToServer("[SB] %.1f round %d boss %d class %d %s clip %d ammo %d shots %d", GetGameTime(), GameRules_GetRoundState(), c, TF2_GetPlayerClass(c), n, GetEntProp(w, Prop_Send, "m_iClip1"), k < 0 ? -1 : GetEntProp(c, Prop_Data, "m_iAmmo", _, k), Shots); } return Plugin_Continue; }
public Action TF2_CalcIsAttackCritical(int c, int w, char[] n, bool &r) { if(FF2R_GetBossData(c)) Shots++; return Plugin_Continue; }
Action C_Fire(int a) { Shooter = GetCmdArgInt(1); ShootEnd = GetGameTime() + GetCmdArgFloat(2); return Plugin_Handled; }
Action C_Ammo(int a) { int c = GetCmdArgInt(1); char l[256], n[64]; for(int i; i < 3; i++) { int w = GetPlayerWeaponSlot(c, i); if(w == -1) continue; GetEntityClassname(w, n, sizeof(n)); int t = GetEntProp(w, Prop_Send, "m_iPrimaryAmmoType"); Format(l, sizeof(l), "%s | %s clip %d ammo %d", l, n, GetEntProp(w, Prop_Send, "m_iClip1"), t < 0 ? -1 : GetEntProp(c, Prop_Data, "m_iAmmo", _, t)); } PrintToServer("[SB] ammo of %d%s", c, l); return Plugin_Handled; }
Action C_Props(int a) { int e = -1, n; char m[128]; while((e = FindEntityByClassname(e, "prop_dynamic*")) != -1) { GetEntPropString(e, Prop_Data, "m_ModelName", m, sizeof(m)); if(StrContains(m, "resupply_locker") != -1) n++; } PrintToServer("[SB] %d lockers", n); return Plugin_Handled; }
Action C_Kill(int a) { int v = GetCmdArgInt(1), b = GetCmdArgInt(2); TF2_RemoveCondition(v, TFCond_Ubercharged); SDKHooks_TakeDamage(v, b, b, 5000.0, DMG_CLUB, _, _, _, false); PrintToServer("[SB] %d alive %d", v, IsPlayerAlive(v)); return Plugin_Handled; }
public void FF2R_OnAbilityPost(int client, const char[] ability, AbilityData cfg) { BossData b = FF2R_GetBossData(client); PrintToServer("[SB] %.2f %d uses %s, target %d", GetGameTime(), client, ability, b ? GetClientOfUserId(b.GetInt("target userid")) : 0); }
Action C_Slot(int a) { FF2R_DoBossSlot(GetCmdArgInt(1), GetCmdArgInt(2)); return Plugin_Handled; }
public void OnPluginStart() { RegServerCmd("sb_stab", C_Stab); for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c)) OnClientPutInServer(c); RegServerCmd("sb_boss", C_Boss); RegServerCmd("sb_garden", C_Garden); RegServerCmd("sb_hit", C_Hit); RegServerCmd("sb_hop", C_Hop); RegServerCmd("sb_fire", C_Fire); RegServerCmd("sb_ammo", C_Ammo); RegServerCmd("sb_watch", C_Watch); RegServerCmd("sb_props", C_Props); RegServerCmd("sb_kill", C_Kill); RegServerCmd("sb_slot", C_Slot); RegServerCmd("sb_who", C_Who); HookEvent("player_hurt", OnHurt); HookEvent("player_death", OnDeath); }
void OnHurt(Event e, const char[] n, bool d) { PrintToServer("[SB] hurt %d by %d for %d custom %d", GetClientOfUserId(e.GetInt("userid")), GetClientOfUserId(e.GetInt("attacker")), e.GetInt("damageamount"), e.GetInt("custom")); }
void OnDeath(Event e, const char[] n, bool d) { PrintToServer("[SB] death of %d by %d custom %d", GetClientOfUserId(e.GetInt("userid")), GetClientOfUserId(e.GetInt("attacker")), e.GetInt("customkill")); }
Action C_Who(int a) { for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c)) { char w[64]; int i = GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon"); if(i != -1) GetEntityClassname(i, w, sizeof(w)); PrintToServer("[SB] %d class %d team %d alive %d hp %d boss %d %s", c, TF2_GetPlayerClass(c), GetClientTeam(c), IsPlayerAlive(c), GetClientHealth(c), FF2R_GetBossData(c) != null, w); } PrintToServer("[SB] round %d", GameRules_GetRoundState()); return Plugin_Handled; }
Action C_Boss(int a) { char n[64], f[64]; GetCmdArg(2, n, sizeof(n)); for(int i; i < FF2R_GetSpecialCount(); i++) { ConfigData d = FF2R_GetSpecialData(i); if(d) { d.GetString("filename", f, sizeof(f)); if(StrEqual(f, n)) { FF2R_CreateBoss(GetCmdArgInt(1), view_as<BossData>(d), GetClientTeam(GetCmdArgInt(1))); PrintToServer("[SB] %d is %s", GetCmdArgInt(1), n); } } } return Plugin_Handled; }
Action C_Stab(int a) { Who = GetCmdArgInt(1); At = GetCmdArgInt(2); int w = GetPlayerWeaponSlot(Who, 2); if(w != -1) SetEntPropEnt(Who, Prop_Send, "m_hActiveWeapon", w); End = GetGameTime() + 0.8; if(a > 2) SetEntityHealth(Who, GetCmdArgInt(3)); return Plugin_Handled; }
public Action OnPlayerRunCmd(int c, int &b, int &imp, float v[3], float a[3])
{
	if(WatchB && IsPlayerAlive(c) && FF2R_GetBossData(c)) { b |= WatchB; return Plugin_Changed; }
	if(c == Shooter && GetGameTime() < ShootEnd) { b |= IN_ATTACK; return Plugin_Changed; }
	if(GetGameTime() >= End || !IsPlayerAlive(c)) return Plugin_Continue;
	if(c == At) { a = view_as<float>({0.0, 180.0, 0.0}); TeleportEntity(c, _, a); return Plugin_Changed; }
	if(c != Who) return Plugin_Continue;
	if(Garden) TF2_AddCondition(c, TFCond_BlastJumping, 1.0);
	float p[3]; GetClientAbsOrigin(At, p); p[0] += 50.0; a = view_as<float>({0.0, 180.0, 0.0}); TeleportEntity(c, p, a, {0.0, 0.0, 0.0}); if(End - GetGameTime() < 0.5) b |= IN_ATTACK; return Plugin_Changed;
}
forward Action TF2_OnTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[3], float damagePosition[3], int damagecustom, int &critType);
public Action TF2_OnTakeDamage(int v, int &a, int &i, float &d, int &t, int &w, float f[3], float p[3], int c, int &cr) { PrintToServer("[SB]  library before %d for %.0f custom %d", v, d, c); return Plugin_Continue; }
public void OnClientPutInServer(int c) { SDKHook(c, SDKHook_OnTakeDamage, H1); SDKHook(c, SDKHook_OnTakeDamagePost, H2); SDKHook(c, SDKHook_OnTakeDamageAlive, H3); }
Action H1(int v, int &a, int &i, float &d, int &t, int &w, float f[3], float p[3], int c) { PrintToServer("[SB]  hook before %d for %.0f custom %d", v, d, c); return Plugin_Continue; }
Action H3(int v, int &a, int &i, float &d, int &t, int &w, float f[3], float p[3], int c) { PrintToServer("[SB]  alive before %d for %.0f custom %d", v, d, c); return Plugin_Continue; }
void H2(int v, int a, int i, float d, int t) { PrintToServer("[SB]  hook after %d for %.0f", v, d); }
public void FF2R_OnAbility(int client, const char[] ability, AbilityData cfg)
{
	PrintToServer("[SB] ability %s", ability); if(StrEqual(ability, "rage_test_count")) return;
	for(int t = 1; t <= MaxClients; t++) if(IsClientInGame(t) && IsPlayerAlive(t) && GetClientTeam(t) != GetClientTeam(client))
	{
		if(StrEqual(ability, "rage_test_spy") && t == Who || StrEqual(ability, "rage_test_other") && t != Who || StrEqual(ability, "rage_test_hooks") && t != Who || StrEqual(ability, "rage_test_kill") && t == Who)
			SDKHooks_TakeDamage(t, client, client, StrEqual(ability, "rage_test_kill") ? 500.0 : 12.0, 1024, _, _, _, !StrEqual(ability, "rage_test_hooks"));
	}
	PrintToServer("[SB] ability is done");
}
