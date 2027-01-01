// Scratch: new "targets" and "only if" on both versions
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>
#pragma semicolon 1
#pragma newdecls required
#define MAXTF2PLAYERS MAXPLAYERS+1
#include "cases.inc"
int Phase, Frames, Case, Boss, Turn, Jar;
int Team[12], Guns[3], Disp[2], Pack[2];
float Until;
float Hurts[MAXTF2PLAYERS];
StringMap Made;
bool Counting;
void Say(const char[] format, any ...)
{
	char buffer[1024]; VFormat(buffer, sizeof(buffer), format, 2);
	PrintToServer("[TEST] %s", buffer);
}
public void OnPluginStart() { Made = new StringMap(); }
public void OnClientPutInServer(int client) { SDKHook(client, SDKHook_OnTakeDamageAlivePost, Damage); }
public void Damage(int victim, int attacker, int inflictor, float damage, int type, int weapon, const float force[3], const float pos[3], int custom) 
{
	Hurts[victim] += damage;
	char n[64]; if(inflictor > 0) GetEntityClassname(inflictor, n, sizeof(n));
	if(Case >= sizeof(Slots) || (Slots[Case] >= 300 && Slots[Case] < 400)) Say("  @%.2f hurt %d by %d with %s %.0f type %x custom %d", GetGameTime(), victim, attacker, n, damage, type, custom);
}
public void OnEntityCreated(int entity, const char[] name)
{
	if(!Counting) return;
	int n; Made.GetValue(name, n); Made.SetValue(name, n + 1);
}
int Create(const char[] name, int builder, float x)
{
	float pos[3]; pos[0] = x; pos[1] = -250.0; pos[2] = 1.0;
	int e = CreateEntityByName(name);
	if(builder)
	{
		int team = GetClientTeam(builder);
		SetEntProp(e, Prop_Data, "m_spawnflags", 4); SetEntProp(e, Prop_Send, "m_bBuilding", 0); SetEntProp(e, Prop_Send, "m_iTeamNum", team);
		DispatchSpawn(e); SetVariantInt(team); AcceptEntityInput(e, "SetTeam"); ActivateEntity(e);
		SetEntPropEnt(e, Prop_Send, "m_hBuilder", builder);
		SetEntProp(e, Prop_Send, "m_iUpgradeLevel", 3); SetEntProp(e, Prop_Send, "m_iHighestUpgradeLevel", 3);
	}
	else DispatchSpawn(e);
	TeleportEntity(e, pos, NULL_VECTOR, NULL_VECTOR);
	return EntIndexToEntRef(e);
}
void Look(char[] text, int length, const char[] what, int ref)
{
	if(!IsValidEntity(ref)) { Format(text, length, "%s | %s gone", text, what); return; }
	int r, g, b, a; GetEntityRenderColor(ref, r, g, b, a);
	if(StrEqual(what, "gun")) Format(text, length, "%s | gun off %d level %d team %d", text, GetEntProp(ref, Prop_Send, "m_bDisabled"), GetEntProp(ref, Prop_Send, "m_iUpgradeLevel"), GetEntProp(ref, Prop_Send, "m_iTeamNum"));
	else Format(text, length, "%s | %s color %d", text, what, r);
}
void Report(const char[] when)
{
	char text[900];
	for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && GetClientTeam(c) > 1 && (Hurts[c] > 0.0 || !IsPlayerAlive(c)))
		Format(text, sizeof(text), "%s | %d hurt %.0f%s", text, c, Hurts[c], IsPlayerAlive(c) ? "" : " dead");
	BossData boss = FF2R_GetBossData(Boss);
	Say("  %s: rage %.0f target %d%s", when, boss ? boss.GetCharge(0) : -1.0, boss ? GetClientOfUserId(boss.GetInt("target userid")) : -1, text);
	if(Case < sizeof(Slots) && Slots[Case] >= 400)
	{
		text[0] = 0;
		for(int i; i < 3; i++) Look(text, sizeof(text), "gun", Guns[i]);
		for(int i; i < 2; i++) { Look(text, sizeof(text), "dispenser", Disp[i]); Look(text, sizeof(text), "pack", Pack[i]); }
		Say("  %s:%s", when, text);
	}
}
void Place()
{
	int at;
	for(int c = 1; c <= MaxClients; c++)
	{
		Hurts[c] = 0.0;
		if(!IsClientInGame(c) || c == Boss || GetClientTeam(c) < 2 || GetClientTeam(c) == GetClientTeam(Boss)) continue;
		if(!IsPlayerAlive(c)) TF2_RespawnPlayer(c);
		float pos[3]; pos[0] = -300.0 + 150.0 * (at % 5); pos[1] = -500.0 - 200.0 * (at / 5); pos[2] = 1.0;
		TeleportEntity(c, pos, NULL_VECTOR, {0.0, 0.0, 0.0}); SetEntityHealth(c, 2000 - 100 * at); SetEntityMoveType(c, MOVETYPE_WALK);
		if(at < sizeof(Team)) Team[at] = c;
		at++;
	}
	TeleportEntity(Boss, {-300.0, -350.0, 1.0}, {0.0, -90.0, 0.0}, {0.0, 0.0, 0.0});
	SetEntityHealth(Boss, 20000); SetEntityMoveType(Boss, MOVETYPE_WALK);
	BossData boss = FF2R_GetBossData(Boss);
	boss.SetInt("target userid", GetClientUserId(Team[2])); boss.SetCharge(0, 10.0);
}
void Hit(int victim) { SDKHooks_TakeDamage(victim, Boss, Boss, 1.0, DMG_CLUB, -1, NULL_VECTOR, NULL_VECTOR, false); }
void Blast(int c)
{
	Event event = CreateEvent("object_deflected", true);
	event.SetInt("userid", GetClientUserId(Boss)); event.SetInt("ownerid", GetClientUserId(c)); event.SetInt("weaponid", 0); event.Fire();
}
void Trigger(int turn)
{
	int other = Team[0], fit = Team[1];
	switch(turn)
	{
		case 0: { Say("hit other"); Hit(other); }
		case 1: { Say("hit medic"); Hit(fit); }
		case 2: { Say("airblast other"); Blast(other); }
		case 3: { Say("airblast medic"); Blast(fit); }
		case 4: { Say("uber other"); TF2_AddCondition(other, TFCond_Ubercharged, 0.5); }
		case 5: { Say("uber medic"); TF2_AddCondition(fit, TFCond_Ubercharged, 0.5); }
		case 6: { Say("next hit other"); FF2R_DoBossSlot(Boss, 530); Hit(other); }
		case 7: { Say("next hit medic"); Hit(fit); }
		case 8:
		{
			Say("jar flies"); float pos[3]; GetClientAbsOrigin(Boss, pos); TeleportEntity(other, pos); TeleportEntity(fit, pos);
			Jar = CreateEntityByName("tf_projectile_jar"); SetEntPropEnt(Jar, Prop_Send, "m_hThrower", Boss); pos[2] += 40.0; TeleportEntity(Jar, pos); Jar = EntIndexToEntRef(Jar);
		}
		case 9: { Say("jar lands"); RemoveEntity(Jar); }
		case 10: { Say("kill other"); SetEntityHealth(other, 1); SDKHooks_TakeDamage(other, Boss, Boss, 5000.0, DMG_CLUB, -1, NULL_VECTOR, NULL_VECTOR, false); }
		case 11: { Say("kill medic"); SetEntityHealth(fit, 1); SDKHooks_TakeDamage(fit, Boss, Boss, 5000.0, DMG_CLUB, -1, NULL_VECTOR, NULL_VECTOR, false); }
	}
}
public void OnGameFrame()
{
	if(++Frames < 300 || GetGameTime() < Until) return;
	switch(Phase)
	{
		case 0:
		{
			ServerCommand("mp_waitingforplayers_cancel 1");
			for(int i; i < 10; i++) ServerCommand("bot -team %s -class soldier", i % 2 ? "red" : "blue");
			Until = GetGameTime() + 5.0; Phase = 1;
		}
		case 1:
		{
			if(GameRules_GetRoundState() != RoundState_Stalemate) return;
			Boss = 0;
			for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && IsPlayerAlive(c) && FF2R_GetBossData(c)) Boss = c;
			if(!Boss) return;
			Until = GetGameTime() + 1.0; Phase = 2;
		}
		case 2:
		{
			if(!IsClientInGame(Boss) || !IsPlayerAlive(Boss) || !FF2R_GetBossData(Boss)) { Say("the round is over, waits for the next one"); Phase = 1; return; }
			if(Case >= sizeof(Slots)) { Place(); SetEntProp(Team[0], Prop_Send, "m_iClass", 3); SetEntProp(Team[1], Prop_Send, "m_iClass", 5); Phase = 5; Until = GetGameTime() + 0.3; return; }
			Place();
			if(Slots[Case] >= 400)
			{
				Guns[0] = Create("obj_sentrygun", Boss, -300.0); Guns[1] = Create("obj_sentrygun", Team[0], -100.0); Guns[2] = Create("obj_sentrygun", Team[0], 200.0);
				Disp[0] = Create("obj_dispenser", Team[0], -200.0); Disp[1] = Create("obj_dispenser", Team[0], 300.0);
				Pack[0] = Create("item_healthkit_small", 0, -250.0); Pack[1] = Create("item_healthkit_small", 0, 350.0);
			}
			Say("SLOT %d %s, boss %d, players %d %d %d %d", Slots[Case], Names[Case], Boss, Team[0], Team[1], Team[2], Team[3]);
			Made.Clear(); Counting = true;
			FF2R_DoBossSlot(Boss, Slots[Case]);
			Report("at once");
			Until = GetGameTime() + 0.3; Phase = 3;
		}
		case 3: { Report("later"); Until = GetGameTime() + 1.7; Phase = 4; }
		case 4:
		{
			Counting = false; Report("end");
			StringMapSnapshot snap = Made.Snapshot(); char text[500];
			for(int i; i < snap.Length; i++) { char n[64]; snap.GetKey(i, n, sizeof(n)); int v; Made.GetValue(n, v); Format(text, sizeof(text), "%s %s=%d", text, n, v); }
			delete snap; Say("  made:%s", text);
			if(Slots[Case] >= 400) { for(int i; i < 3; i++) if(IsValidEntity(Guns[i])) RemoveEntity(Guns[i]); for(int i; i < 2; i++) { if(IsValidEntity(Disp[i])) RemoveEntity(Disp[i]); if(IsValidEntity(Pack[i])) RemoveEntity(Pack[i]); } }
			Case++; Until = GetGameTime() + 1.0; Phase = 2;
		}
		case 5:
		{
			if(Turn > 11) { Say("DONE core"); Say("DONE abilities"); Phase = 9; ServerCommand("quit"); return; }
			FF2R_GetBossData(Boss).SetCharge(0, 10.0); Trigger(Turn++); Until = GetGameTime() + 0.8; Phase = 6;
		}
		case 6: { Say("   rage %.0f, round %d, class %d %d, alive %d %d %d, uber %d %d, teams %d %d %d", FF2R_GetBossData(Boss) ? FF2R_GetBossData(Boss).GetCharge(0) : -1.0, GameRules_GetRoundState(), TF2_GetPlayerClass(Team[0]), TF2_GetPlayerClass(Team[1]), IsPlayerAlive(Team[0]), IsPlayerAlive(Team[1]), IsPlayerAlive(Boss), TF2_IsPlayerInCondition(Team[0], TFCond_Ubercharged), TF2_IsPlayerInCondition(Team[1], TFCond_Ubercharged), GetClientTeam(Team[0]), GetClientTeam(Team[1]), GetClientTeam(Boss)); Until = GetGameTime() + 0.3; Phase = 5; }
	}
}
