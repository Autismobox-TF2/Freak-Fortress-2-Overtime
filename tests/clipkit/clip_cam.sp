// clip_cam.sp : for test servers. Stages small scenes with bots for the card clips of the boss creator, and films them with the one real player, who is a spectator.
// Written by an agent
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>
#pragma semicolon 1
#pragma newdecls required

float Spot[3], Yaw;				// Where the boss stands, and where it looks
float Cam[3], CamAng[3]; int CamFov;
float Follow; float Aim[3];	// How much the camera turns along with the boss, 0 to 1
int Curtain;					// 1: a magenta screen, so that the film can be cut by itself
int Cast[MAXPLAYERS + 1];		// 0 nobody, 1 boss, 2 and up the enemies of the scene
int Buttons[MAXPLAYERS + 1]; float Until[MAXPLAYERS + 1], Move[MAXPLAYERS + 1][2], Face[MAXPLAYERS + 1][2];
int Me = -1;					// Who the real player is in this scene: -1 the camera, 0 the boss, 1 and up an enemy
bool Safe[MAXPLAYERS + 1], Mortal[MAXPLAYERS + 1];

public void OnPluginStart()
{
	RegServerCmd("clip_flood", C_Flood); RegServerCmd("clip_view", C_View);
	RegServerCmd("clip_find", C_Find, "clip_find AMOUNT : flat places under the sky with room for a scene");
	RegServerCmd("clip_spot", C_Spot, "clip_spot X Y Z YAW : where the boss stands");
	RegServerCmd("clip_cam", C_Cam, "clip_cam FWD SIDE UP TOFWD TOSIDE TOUP FOV : from where to where, seen from the boss");
	RegServerCmd("clip_follow", C_Follow, "clip_follow AMOUNT : the camera turns along with the boss, from 0 (not) to 1. clip_cam puts it back at 0");
	RegServerCmd("clip_curtain", C_Curtain, "clip_curtain 0|1");
	RegServerCmd("clip_boss", C_Boss, "clip_boss FWD SIDE TURN");
	RegServerCmd("clip_enemy", C_Enemy, "clip_enemy NUMBER CLASS FWD SIDE TURN : NUMBER from 1");
	RegServerCmd("clip_clear", C_Clear, "clip_clear : takes everybody but the boss out of the scene, and removes what was left");
	RegServerCmd("clip_go", C_Go, "clip_go SLOT : activates it");
	RegServerCmd("clip_act", C_Act, "clip_act WHO BUTTONS SECONDS FWDSPEED SIDESPEED [PITCH TURN] : WHO is 0 for the boss, or the number of an enemy");
	RegServerCmd("clip_kill", C_Kill, "clip_kill NUMBER [fall] : dies, killed by the boss");
	RegServerCmd("clip_up", C_Up, "clip_up WHO HEIGHT");
	RegServerCmd("clip_mortal", C_Mortal, "clip_mortal NUMBER : can die in this scene");
	RegServerCmd("clip_sentry", C_Sentry, "clip_sentry WHO FWD SIDE LEVEL TURN : their Sentry gun");
	RegServerCmd("clip_do", C_Do, "clip_do WHO COMMAND");
	RegServerCmd("clip_ally", C_Ally, "clip_ally NUMBER CLASS FWD SIDE TURN : like clip_enemy, on the boss's team");
	RegServerCmd("clip_build", C_Build, "clip_build WHO dispenser|teleporter FWD SIDE TURN");
	RegServerCmd("clip_prop", C_Prop, "clip_prop MODEL FWD SIDE UP TURN [SIZE] : something solid");
	RegServerCmd("clip_cond", C_Cond, "clip_cond WHO CONDITION SECONDS");
	RegServerCmd("clip_hurt", C_Hurt, "clip_hurt WHO BY DAMAGE : BY is -1 for the map");
	RegServerCmd("clip_weapon", C_Weapon, "clip_weapon WHO SLOT");
	RegServerCmd("clip_stun", C_Stun, "clip_stun WHO SECONDS");
	RegServerCmd("clip_push", C_Push, "clip_push WHO FWD SIDE UP : speed");
	RegServerCmd("clip_me", C_Me, "clip_me WHO [CLASS] : the film is made through the eyes of the boss (0) or an enemy (1 and up), -1 for the camera");
	RegServerCmd("clip_packs", C_Packs, "clip_packs 1 : dropped packs stay visible in this scene");
	RegServerCmd("clip_item", C_Item, "clip_item CLASS FWD SIDE : a pickup, such as item_healthkit_small");
	RegServerCmd("clip_hide", C_Hide, "clip_hide WHO : sentry guns leave them alone");
	RegServerCmd("clip_firm", C_Firm, "clip_firm WHO : damage doesn't push them");
	RegServerCmd("clip_die", C_Die, "clip_die WHO : falls down on the spot");
	RegServerCmd("clip_free", C_Free, "clip_free WHO : abilities can turn their view in this scene");
	RegServerCmd("clip_upgraded", C_Upgraded, "clip_upgraded WHO : says that their Sentry gun was upgraded");
	RegServerCmd("clip_walls", C_Walls, "clip_walls DISTANCE : walls of the map around clip_spot with room for the camera, for abilities that only see those");
	RegServerCmd("clip_parts", C_Parts, "What the boss has in its targets section");
	RegServerCmd("clip_rival", C_Rival, "clip_rival NUMBER CLASS : makes them a boss too, on the team they are on");
	RegServerCmd("clip_minion", C_Minion, "clip_minion NUMBER : makes them a minion");
	RegServerCmd("clip_health", C_Health, "clip_health NUMBER HEALTH");
	RegServerCmd("clip_target", C_Target, "clip_target NUMBER : makes them the target of the boss");
	RegServerCmd("clip_corner", C_Corner, "clip_corner DISTANCE : places around clip_spot where a wall of the map hides one of two enemies from the boss, and the camera sees everybody");
	RegServerCmd("clip_state", C_State);
	RegConsoleCmd("clip_start", C_Start, "clip_start [name...] : asks for a film");
	for(int i = 1; i <= MaxClients; i++) if(IsClientInGame(i)) OnClientPutInServer(i);
}
public void OnClientPutInServer(int client) { Cast[client] = 0; Safe[client] = false; Until[client] = 0.0; SDKHook(client, SDKHook_OnTakeDamage, OnDamage); SDKHook(client, SDKHook_OnTakeDamageAlive, OnAlive); SDKHook(client, SDKHook_OnTakeDamageAlivePost, OnHurt); }
bool Packs;	// clip_packs 1: ammo packs stay in this scene
int Left[256], LeftCount;	// Props that abilities made, clip_clear removes them
public void OnEntityCreated(int entity, const char[] name) { if(!strncmp(name, "prop_", 5) && LeftCount < sizeof(Left)) Left[LeftCount++] = EntIndexToEntRef(entity); if(Packs && StrEqual(name, "tf_ammo_pack")) return; if(StrEqual(name, "tf_spell_pickup") || StrEqual(name, "tf_ammo_pack") || StrEqual(name, "tf_dropped_weapon") || StrEqual(name, "halloween_souls_pack")) RequestFrame(Gone, EntIndexToEntRef(entity)); }
void Gone(int ref) { int e = EntRefToEntIndex(ref); if(e > MaxClients) RemoveEntity(e); }
bool Firm[MAXPLAYERS + 1];	// Damage doesn't push them
bool Free[MAXPLAYERS + 1];	// Abilities can turn their view
Action OnDamage(int victim, int &attacker, int &inflictor, float &damage, int &type) { if(Safe[victim]) { damage = 0.0; return Plugin_Handled; } if(Firm[victim]) { type |= DMG_PREVENT_PHYSICS_FORCE; return Plugin_Changed; } return Plugin_Continue; }

// Enemies of a scene get hurt, but only die when the scene wants it
Action OnAlive(int victim, int &attacker, int &inflictor, float &damage, int &type) { if(Cast[victim] > 1 && !Mortal[victim] && damage >= GetClientHealth(victim)) { damage = GetClientHealth(victim) - 1.0; return Plugin_Changed; } return Plugin_Continue; }
void OnHurt(int victim, int attacker, int inflictor, float damage, int type) { if(Cast[victim] > 1 && !Mortal[victim] && IsPlayerAlive(victim)) SetEntityHealth(victim, GetEntProp(victim, Prop_Data, "m_iMaxHealth")); }

int Human() { for(int i = 1; i <= MaxClients; i++) if(IsClientInGame(i) && !IsFakeClient(i) && !IsClientSourceTV(i)) return i; return 0; }
bool Rival[MAXPLAYERS + 1];	// A second boss in this scene
int Boss() { if(!Me) { int me = Human(); if(me && IsPlayerAlive(me) && FF2R_GetBossData(me)) return me; } for(int i = 1; i <= MaxClients; i++) if(IsClientInGame(i) && !Rival[i] && IsPlayerAlive(i) && FF2R_GetBossData(i)) return i; return 0; }
int Who(int number) { if(!number) return Boss(); for(int i = 1; i <= MaxClients; i++) if(Cast[i] == number + 1 && IsClientInGame(i)) return i; return 0; }

void Place(float fwd, float side, float up, float out[3])
{
	float a[3], f[3], r[3]; a[1] = Yaw; GetAngleVectors(a, f, r, NULL_VECTOR);
	for(int i; i < 3; i++) out[i] = Spot[i] + f[i] * fwd + r[i] * side;
	out[2] += up;
}
bool World(int e, int m) { return !e; }
void Ground(float p[3])
{
	float a[3], b[3]; a = p; b = p; a[2] += 50.0; b[2] -= 200.0;
	TR_TraceHullFilter(a, b, {-24.0, -24.0, 0.0}, {24.0, 24.0, 82.0}, MASK_PLAYERSOLID, World);
	if(!TR_StartSolid()) TR_GetEndPosition(p);
	p[2] += 1.0;
}
void Put(int client, float fwd, float side, float turn)
{
	float p[3], a[3]; Place(fwd, side, 0.0, p); Ground(p); a[1] = Yaw + turn;
	Face[client][0] = 0.0; Face[client][1] = a[1]; Until[client] = 0.0;
	TeleportEntity(client, p, a, {0.0, 0.0, 0.0});
	SetEntityMoveType(client, MOVETYPE_WALK); SetEntProp(client, Prop_Send, "m_CollisionGroup", 5);
}

Action C_Spot(int args) { for(int i; i < 3; i++) Spot[i] = GetCmdArgFloat(i + 1); Yaw = GetCmdArgFloat(4); return Plugin_Handled; }
Action C_Cam(int args)
{
	float to[3], d[3]; Place(GetCmdArgFloat(1), GetCmdArgFloat(2), GetCmdArgFloat(3), Cam); Place(GetCmdArgFloat(4), GetCmdArgFloat(5), GetCmdArgFloat(6), to);
	SubtractVectors(to, Cam, d); GetVectorAngles(d, CamAng); if(CamAng[0] > 180.0) CamAng[0] -= 360.0; CamAng[2] = 0.0; CamFov = GetCmdArgInt(7); Follow = 0.0; Aim = to;
	TR_TraceRayFilter(to, Cam, MASK_SOLID, RayType_EndPoint, World); PrintToServer("CLIP cam %s", TR_DidHit() ? "BLOCKED" : "ok");
	return Plugin_Handled;
}
Action C_Follow(int args) { Follow = GetCmdArgFloat(1); return Plugin_Handled; }
Action C_Curtain(int args)
{
	Curtain = GetCmdArgInt(1); int me = Human(); if(!me) return Plugin_Handled;
	Handle m = StartMessageOne("Fade", me, USERMSG_RELIABLE);
	BfWriteShort(m, 1); BfWriteShort(m, Curtain ? 1 : 0); BfWriteShort(m, Curtain ? 0x0002 | 0x0008 | 0x0010 : 0x0001 | 0x0010);
	BfWriteByte(m, 255); BfWriteByte(m, 0); BfWriteByte(m, 255); BfWriteByte(m, 255); EndMessage();
	return Plugin_Handled;
}
Action C_Boss(int args) { int b = Boss(); if(b) { Cast[b] = 1; Safe[b] = false; Put(b, GetCmdArgFloat(1), GetCmdArgFloat(2), GetCmdArgFloat(3)); } PrintToServer("CLIP boss %d", b); return Plugin_Handled; }
Action C_Enemy(int args)
{
	int number = GetCmdArgInt(1), b = Boss(); char c[24]; GetCmdArg(2, c, sizeof(c));
	int who = Who(number);
	for(int i = 1; i <= MaxClients && !who; i++) if(IsClientInGame(i) && IsFakeClient(i) && !IsClientSourceTV(i) && !Cast[i] && i != b && GetClientTeam(i) == (b && GetClientTeam(b) == 2 ? 3 : 2)) who = i;
	if(!who) { PrintToServer("CLIP enemy %d FAILED", number); return Plugin_Handled; }
	Cast[who] = number + 1; Safe[who] = Mortal[who] = false;
	TF2_SetPlayerClass(who, TF2_GetClass(c), false, true); TF2_RespawnPlayer(who); TF2_RegeneratePlayer(who);
	for(int cond; cond < 131; cond++) if(TF2_IsPlayerInCondition(who, view_as<TFCond>(cond))) TF2_RemoveCondition(who, view_as<TFCond>(cond));
	Put(who, GetCmdArgFloat(3), GetCmdArgFloat(4), GetCmdArgFloat(5));
	return Plugin_Handled;
}
Action C_Me(int args)
{
	Me = GetCmdArgInt(1); int me = Human(); if(!me || Me < 0) return Plugin_Handled;
	int b = Boss(), team = Me ? (b && GetClientTeam(b) == 2 ? 3 : 2) : 3; if(GetClientTeam(me) != team) { if(IsPlayerAlive(me)) Side(me, team); else ChangeClientTeam(me, team); }
	SetEntProp(me, Prop_Send, "m_iFOV", 0); SetEntProp(me, Prop_Send, "m_iDefaultFOV", 90); SetEntProp(me, Prop_Send, "m_iObserverMode", 0);
	char c[24]; GetCmdArg(2, c, sizeof(c)); TF2_SetPlayerClass(me, TF2_GetClass(args > 1 ? c : "soldier"), false, true); if(!IsPlayerAlive(me)) TF2_RespawnPlayer(me);
	if(Me) Cast[me] = Me + 1; return Plugin_Handled;
}
int Things[64], ThingCount;	// What clip_clear removes again
bool NoTarget[MAXPLAYERS + 1];	// Sentry guns leave them alone
Action C_Packs(int args) { Packs = GetCmdArgInt(1) != 0; return Plugin_Handled; }
Action C_Item(int args)
{
	char k[48]; GetCmdArg(1, k, sizeof(k)); float p[3]; Place(GetCmdArgFloat(2), GetCmdArgFloat(3), 0.0, p); Ground(p); int e = CreateEntityByName(k); if(e == -1) return Plugin_Handled;
	DispatchKeyValueVector(e, "origin", p); DispatchSpawn(e); TeleportEntity(e, p, NULL_VECTOR, NULL_VECTOR); Thing(e); return Plugin_Handled;
}
Action C_Hide(int args) { int w = Who(GetCmdArgInt(1)); if(w) { NoTarget[w] = true; SetEntityFlags(w, GetEntityFlags(w) | FL_NOTARGET); } return Plugin_Handled; }
Action C_Firm(int args) { int w = Who(GetCmdArgInt(1)); if(w) Firm[w] = true; return Plugin_Handled; }
Action C_Die(int args) { int w = Who(GetCmdArgInt(1)); if(w) { Mortal[w] = true; ForcePlayerSuicide(w); } return Plugin_Handled; }
Action C_Free(int args) { int w = Who(GetCmdArgInt(1)); if(w) Free[w] = true; return Plugin_Handled; }
Action C_Upgraded(int args)
{
	int w = Who(GetCmdArgInt(1)), e = -1; if(!w) return Plugin_Handled;
	while((e = FindEntityByClassname(e, "obj_sentrygun")) != -1) if(GetEntPropEnt(e, Prop_Send, "m_hBuilder") == w)
	{
		Event made = CreateEvent("player_upgradedobject"); if(made) { made.SetInt("userid", GetClientUserId(w)); made.SetInt("object", 2); made.SetInt("index", e); made.SetBool("isbuilder", true); made.Fire(); }
		PrintToServer("CLIP upgraded %d", e); break;
	}
	return Plugin_Handled;
}
// Prints places for clip_spot where the boss stands 200 in front of a high, straight wall of the map, which the usual camera can see
Action C_Walls(int args)
{
	float far = GetCmdArgFloat(1), p[3], a[3], f[3], r[3], to[3], n[3], cam[3]; int found;
	for(float x = -far; x <= far && found < 40; x += 100.0) for(float y = -far; y <= far && found < 40; y += 100.0)
	{
		p = Spot; p[0] += x; p[1] += y; if(TR_PointOutsideWorld(p)) continue;
		Ground(p); if(FloatAbs(p[2] - Spot[2]) > 120.0) continue;
		for(float turn; turn < 360.0; turn += 90.0)
		{
			a[1] = turn; GetAngleVectors(a, f, r, NULL_VECTOR); bool ok = true;
			for(float up = 40.0; up <= 340.0 && ok; up += 100.0)
			{
				cam = p; cam[2] += up; to = cam; for(int i; i < 2; i++) to[i] += f[i] * 260.0;
				TR_TraceRayFilter(cam, to, MASK_SOLID, RayType_EndPoint, World); if(!TR_DidHit()) { ok = false; break; }
				TR_GetPlaneNormal(null, n); TR_GetEndPosition(to); float away = GetVectorDistance(cam, to);
				ok = FloatAbs(n[2]) < 0.1 && FloatAbs(n[0] * f[0] + n[1] * f[1]) > 0.98 && away > 140.0;
			}
			if(!ok) continue;
			for(int i; i < 3; i++) { cam[i] = p[i] + f[i] * 250.0 + r[i] * 820.0; to[i] = p[i] + f[i] * 100.0; } cam[2] += 200.0; to[2] += 190.0;
			TR_TraceRayFilter(to, cam, MASK_SOLID, RayType_EndPoint, World); if(TR_DidHit()) continue;
			PrintToServer("CLIP wall %.0f %.0f %.0f %.0f", p[0], p[1], p[2], turn); found++;
		}
	}
	PrintToServer("CLIP walls %d", found); return Plugin_Handled;
}
void Thing(int e) { if(ThingCount < sizeof(Things)) Things[ThingCount++] = EntIndexToEntRef(e); }
void Side(int who, int team) { SetEntProp(who, Prop_Send, "m_lifeState", 2); ChangeClientTeam(who, team); SetEntProp(who, Prop_Send, "m_lifeState", 0); }
Action C_Ally(int args)
{
	int number = GetCmdArgInt(1), b = Boss(); char c[24]; GetCmdArg(2, c, sizeof(c)); int who;
	for(int i = 1; i <= MaxClients && !who && b; i++) if(IsClientInGame(i) && IsFakeClient(i) && !IsClientSourceTV(i) && !Cast[i] && i != b && GetClientTeam(i) > 1) who = i;
	if(!who) { PrintToServer("CLIP ally %d FAILED", number); return Plugin_Handled; }
	Cast[who] = number + 1; Safe[who] = Mortal[who] = false; Side(who, GetClientTeam(b));
	TF2_SetPlayerClass(who, TF2_GetClass(c), false, true); TF2_RespawnPlayer(who); TF2_RegeneratePlayer(who);
	Put(who, GetCmdArgFloat(3), GetCmdArgFloat(4), GetCmdArgFloat(5)); return Plugin_Handled;
}
Action C_Build(int args)
{
	int w = Who(GetCmdArgInt(1)); char k[24], n[32]; GetCmdArg(2, k, sizeof(k)); if(!w) return Plugin_Handled;
	float p[3], a[3]; Place(GetCmdArgFloat(3), GetCmdArgFloat(4), 0.0, p); Ground(p); a[1] = Yaw + GetCmdArgFloat(5); FormatEx(n, sizeof(n), "obj_%s", k);
	int team = GetClientTeam(w), e = CreateEntityByName(n); if(e == -1) return Plugin_Handled;
	DispatchKeyValueVector(e, "origin", p); DispatchKeyValueVector(e, "angles", a); SetEntProp(e, Prop_Data, "m_spawnflags", 4); SetEntProp(e, Prop_Send, "m_iTeamNum", team); SetEntProp(e, Prop_Send, "m_nSkin", team - 2);
	SetEntProp(e, Prop_Send, "m_iHighestUpgradeLevel", 3); DispatchSpawn(e); ActivateEntity(e); SetVariantInt(team); AcceptEntityInput(e, "SetTeam"); SetEntPropEnt(e, Prop_Send, "m_hBuilder", w); Thing(e); return Plugin_Handled;
}
Action C_Prop(int args)
{
	char m[128]; GetCmdArg(1, m, sizeof(m)); PrecacheModel(m); float p[3], a[3]; Place(GetCmdArgFloat(2), GetCmdArgFloat(3), GetCmdArgFloat(4), p); a[1] = Yaw + GetCmdArgFloat(5);
	int e = CreateEntityByName("prop_dynamic_override"); if(e == -1) return Plugin_Handled;
	DispatchKeyValue(e, "model", m); DispatchKeyValue(e, "solid", "6"); DispatchKeyValueVector(e, "origin", p); DispatchKeyValueVector(e, "angles", a); if(args > 5) SetEntPropFloat(e, Prop_Send, "m_flModelScale", GetCmdArgFloat(6));
	DispatchSpawn(e); Thing(e); float l[3], h[3]; GetEntPropVector(e, Prop_Send, "m_vecMins", l); GetEntPropVector(e, Prop_Send, "m_vecMaxs", h); PrintToServer("CLIP prop %.0f %.0f %.0f to %.0f %.0f %.0f", l[0], l[1], l[2], h[0], h[1], h[2]); return Plugin_Handled;
}
Action C_Cond(int args) { int w = Who(GetCmdArgInt(1)); if(w && GetCmdArgInt(2) == 22 && Boss()) TF2_IgnitePlayer(w, Boss(), GetCmdArgFloat(3)); else if(w) TF2_AddCondition(w, view_as<TFCond>(GetCmdArgInt(2)), GetCmdArgFloat(3)); return Plugin_Handled; }
Action C_Hurt(int args) { int w = Who(GetCmdArgInt(1)), by = GetCmdArgInt(2) < 0 ? 0 : Who(GetCmdArgInt(2)); if(w) SDKHooks_TakeDamage(w, by, by, GetCmdArgFloat(3), by ? DMG_CLUB : DMG_GENERIC, _, _, _, false); return Plugin_Handled; }
Action C_Weapon(int args) { int w = Who(GetCmdArgInt(1)); if(!w) return Plugin_Handled; int e = GetPlayerWeaponSlot(w, GetCmdArgInt(2)); if(e != -1) { char n[64]; GetEntityClassname(e, n, sizeof(n)); FakeClientCommand(w, "use %s", n); SetEntPropEnt(w, Prop_Send, "m_hActiveWeapon", e); } return Plugin_Handled; }
Action C_Stun(int args) { int w = Who(GetCmdArgInt(1)); if(w) TF2_StunPlayer(w, GetCmdArgFloat(2), 0.0, TF_STUNFLAGS_NORMALBONK, 0); return Plugin_Handled; }
Action C_Push(int args) { int w = Who(GetCmdArgInt(1)); if(!w) return Plugin_Handled; float a[3], f[3], r[3], v[3]; a[1] = Yaw; GetAngleVectors(a, f, r, NULL_VECTOR); for(int i; i < 3; i++) v[i] = f[i] * GetCmdArgFloat(2) + r[i] * GetCmdArgFloat(3); v[2] += GetCmdArgFloat(4); TeleportEntity(w, NULL_VECTOR, NULL_VECTOR, v); return Plugin_Handled; }
bool Little[MAXPLAYERS + 1];	// Minions of this scene
Action C_Rival(int args)
{
	int w = Who(GetCmdArgInt(1)), cast = Cast[w]; if(!w) { PrintToServer("CLIP rival FAILED"); return Plugin_Handled; }
	char c[24]; GetCmdArg(2, c, sizeof(c)); float p[3], a[3]; GetClientAbsOrigin(w, p); a[1] = Face[w][1];
	ConfigMap cfg = view_as<ConfigMap>(new StringMap()); cfg.Set("name", "Rival"); cfg.Set("class", c); cfg.Set("fversion", "2"); cfg.Set("health_formula", "5000");
	Rival[w] = true; FF2R_CreateBoss(w, cfg, GetClientTeam(w)); DeleteCfg(cfg); Cast[w] = cast; TeleportEntity(w, p, a, {0.0, 0.0, 0.0}); return Plugin_Handled;
}
Action C_Parts(int args)
{
	int b = Boss(); if(!b) return Plugin_Handled;
	ConfigData c = FF2R_GetBossData(b).GetSection("rage_condition"); if(!c) { PrintToServer("CLIP parts none"); return Plugin_Handled; }
	char name[128], text[256], key[64]; FF2R_GetBossData(b).GetString("name", name, sizeof(name));
	static const char keys[][] = { "who", "count", "order", "amount", "kept" };
	for(int i; i < sizeof(keys); i++) { Format(key, sizeof(key), "targets.1.%s", keys[i]); c.GetString(key, text, sizeof(text), "-"); PrintToServer("CLIP parts %s %s='%s'", name, keys[i], text); }
	return Plugin_Handled;
}
Action C_Minion(int args) { int w = Who(GetCmdArgInt(1)); if(w) { Little[w] = true; FF2R_SetClientMinion(w, true); } return Plugin_Handled; }
Action C_Health(int args) { int w = Who(GetCmdArgInt(1)); if(w) { Mortal[w] = true; SetEntityHealth(w, GetCmdArgInt(2)); } return Plugin_Handled; }
Action C_Target(int args) { int w = Who(GetCmdArgInt(1)), b = Boss(); if(w && b) FF2R_GetBossData(b).SetInt("target userid", GetClientUserId(w)); return Plugin_Handled; }
bool Clear(const float a[3], const float b[3]) { TR_TraceRayFilter(a, b, MASK_SOLID, RayType_EndPoint, World); return !TR_DidHit() && !TR_StartSolid(); }
Action C_Corner(int args)
{
	float far = GetCmdArgFloat(1), home[3], yaw = Yaw, q[6][3]; home = Spot; int found;
	static const float who[][] = { {0.0, 0.0}, {300.0, -150.0}, {300.0, 150.0}, {300.0, -230.0}, {300.0, 230.0} };
	for(float x = -far; x <= far && found < 60; x += 50.0) for(float y = -far; y <= far && found < 60; y += 50.0)
	{
		float p[3]; p = home; p[0] += x; p[1] += y; p[2] += 30.0; if(TR_PointOutsideWorld(p)) continue;
		Ground(p); if(FloatAbs(p[2] - home[2]) > 150.0 || TR_StartSolid()) continue;
		for(float turn; turn < 360.0 && found < 60; turn += 30.0)
		{
			Spot = p; Yaw = turn; bool ok = true;
			for(int i; i < 5 && ok; i++)
			{
				Place(who[i][0], who[i][1], 0.0, q[i]); float was = q[i][2];
				if(TR_PointOutsideWorld(q[i])) { ok = false; break; }
				Ground(q[i]); ok = !TR_StartSolid() && TR_DidHit() && FloatAbs(q[i][2] - was) < 25.0; q[i][2] += 65.0;
			}
			if(!ok) continue;
			bool left = Clear(q[0], q[1]) && Clear(q[0], q[3]), right = Clear(q[0], q[2]) && Clear(q[0], q[4]);
			if(left == right || (!left && (Clear(q[0], q[1]) || Clear(q[0], q[3]))) || (!right && (Clear(q[0], q[2]) || Clear(q[0], q[4])))) continue;
			static const float cams[][] = { {165.0, 560.0, 200.0}, {165.0, -560.0, 200.0}, {150.0, 500.0, 420.0}, {150.0, -500.0, 420.0}, {-350.0, 0.0, 420.0}, {-300.0, 250.0, 380.0}, {-300.0, -250.0, 380.0}, {650.0, 0.0, 420.0}, {600.0, 350.0, 350.0}, {600.0, -350.0, 350.0} };
			for(int c; c < sizeof(cams) && ok; c++)
			{
				float cam[3]; Place(cams[c][0], cams[c][1], cams[c][2], cam); if(TR_PointOutsideWorld(cam)) continue;
				bool all = true; for(int i; i < 5 && all; i++) { float feet[3]; feet = q[i]; feet[2] -= 50.0; all = Clear(cam, q[i]) && Clear(cam, feet); }
				if(!all) continue;
				PrintToServer("CLIP corner %.0f %.0f %.0f %.0f hidden %s cam %.0f %.0f %.0f", p[0], p[1], p[2], turn, left ? "right" : "left", cams[c][0], cams[c][1], cams[c][2]); found++; break;
			}
		}
	}
	Spot = home; Yaw = yaw; PrintToServer("CLIP corners %d", found); return Plugin_Handled;
}
Action C_Clear(int args)
{
	for(int i; i < ThingCount; i++) { int t = EntRefToEntIndex(Things[i]); if(t > MaxClients) RemoveEntity(t); } ThingCount = 0;
	for(int i; i < LeftCount; i++) { int t = EntRefToEntIndex(Left[i]); if(t > MaxClients) RemoveEntity(t); } LeftCount = 0; Packs = false;
	for(int i = 1; i <= MaxClients; i++) Firm[i] = Free[i] = false;
	for(int i = 1; i <= MaxClients; i++) if(NoTarget[i]) { NoTarget[i] = false; if(IsClientInGame(i)) SetEntityFlags(i, GetEntityFlags(i) & ~FL_NOTARGET); }
	{ int boss = Boss(); if(boss) for(int i = 1; i <= MaxClients; i++) if(i != boss && IsClientInGame(i) && FF2R_GetBossData(i)) ServerCommand("ff2_makeboss \"#%d\"", GetClientUserId(i)); if(boss) for(int i = 1; i <= MaxClients; i++) if(i != boss && IsClientInGame(i) && IsFakeClient(i) && !IsClientSourceTV(i) && GetClientTeam(i) == GetClientTeam(boss)) { if(IsPlayerAlive(i)) Side(i, GetClientTeam(boss) == 2 ? 3 : 2); else ChangeClientTeam(i, GetClientTeam(boss) == 2 ? 3 : 2); } }
	for(int i = 1; i <= MaxClients; i++) { Rival[i] = false; if(IsClientInGame(i) && Little[i]) FF2R_SetClientMinion(i, false); Little[i] = false; }
	int b = Boss(), e = -1; float p[3];
	for(int i = 1; i <= MaxClients; i++) { Cast[i] = 0; Until[i] = 0.0; Buttons[i] = 0; if(!IsClientInGame(i) || !IsFakeClient(i) || i == b || IsClientSourceTV(i) || GetClientTeam(i) < 2) continue;
		if(!IsPlayerAlive(i)) TF2_RespawnPlayer(i);
		// Out of sight, and the round goes on
		Safe[i] = true; p = Spot; p[2] -= 3000.0; p[0] += i * 60.0; SetEntityMoveType(i, MOVETYPE_NONE); TeleportEntity(i, p, NULL_VECTOR, {0.0, 0.0, 0.0}); }
	static const char gone[][] = { "tf_ragdoll", "tf_ammo_pack", "obj_sentrygun", "obj_dispenser", "obj_teleporter", "tf_dropped_weapon", "item_currencypack_custom", "tf_projectile_rocket", "tf_projectile_pipe", "halloween_souls_pack", "tf_spell_pickup" };
	for(int k; k < sizeof(gone); k++) { e = -1; while((e = FindEntityByClassname(e, gone[k])) != -1) RemoveEntity(e); }
	int me = Human(); if(me) ClientCommand(me, "r_cleardecals");
	return Plugin_Handled;
}
Action C_Go(int args) { int b = Boss(), s = GetCmdArgInt(1); if(b) FF2R_DoBossSlot(b, s, s); PrintToServer("CLIP go %d %d", b, s); return Plugin_Handled; }
Action C_Act(int args)
{
	int w = Who(GetCmdArgInt(1)); if(!w) { PrintToServer("CLIP act FAILED"); return Plugin_Handled; }
	Buttons[w] = GetCmdArgInt(2); Until[w] = GetGameTime() + GetCmdArgFloat(3); Move[w][0] = GetCmdArgFloat(4); Move[w][1] = GetCmdArgFloat(5);
	if(args > 5) Face[w][0] = GetCmdArgFloat(6); if(args > 6) Face[w][1] = Yaw + GetCmdArgFloat(7);
	return Plugin_Handled;
}
Action C_Kill(int args) { int w = Who(GetCmdArgInt(1)), b = Boss(); if(w) Mortal[w] = true; if(w && b) SDKHooks_TakeDamage(w, b, b, 5000.0, DMG_CLUB); return Plugin_Handled; }
Action C_Up(int args) { int w = Who(GetCmdArgInt(1)); if(w) { float p[3]; GetClientAbsOrigin(w, p); p[2] += GetCmdArgFloat(2); TeleportEntity(w, p, NULL_VECTOR, {0.0, 0.0, 0.0}); } return Plugin_Handled; }
Action C_Mortal(int args) { int w = Who(GetCmdArgInt(1)); if(w) Mortal[w] = true; return Plugin_Handled; }
Action C_Do(int args) { int w = Who(GetCmdArgInt(1)); char s[128]; GetCmdArg(2, s, sizeof(s)); if(w) FakeClientCommand(w, "%s", s); return Plugin_Handled; }
Action C_Sentry(int args)
{
	int w = Who(GetCmdArgInt(1)), level = GetCmdArgInt(4); if(!w) return Plugin_Handled;
	float p[3], a[3]; Place(GetCmdArgFloat(2), GetCmdArgFloat(3), 0.0, p); Ground(p); a[1] = Yaw + GetCmdArgFloat(5);
	int team = GetClientTeam(w), e = CreateEntityByName("obj_sentrygun"); if(e == -1) return Plugin_Handled;
	DispatchKeyValueVector(e, "origin", p); DispatchKeyValueVector(e, "angles", a);
	SetEntProp(e, Prop_Send, "m_iUpgradeLevel", level); SetEntProp(e, Prop_Send, "m_iHighestUpgradeLevel", level); SetEntProp(e, Prop_Data, "m_spawnflags", 4); SetEntProp(e, Prop_Send, "m_nSkin", team - 2); SetEntProp(e, Prop_Send, "m_iTeamNum", team);
	DispatchSpawn(e); SetEntProp(e, Prop_Send, "m_iState", 1); SetEntProp(e, Prop_Send, "m_iAmmoShells", 150); SetEntPropFloat(e, Prop_Send, "m_flPercentageConstructed", 1.0); SetVariantInt(team); AcceptEntityInput(e, "SetTeam"); SetEntPropEnt(e, Prop_Send, "m_hBuilder", w);
	if(level == 1) SetEntityModel(e, "models/buildables/sentry1.mdl");	// It would stay a blueprint
	Event made = CreateEvent("player_builtobject"); if(made) { made.SetInt("userid", GetClientUserId(w)); made.SetInt("object", 2); made.SetInt("index", e); made.Fire(); }
	return Plugin_Handled;
}
Action C_State(int args)
{
	int me = Human(), b = Boss(), blue; char name[64]; for(int i = 1; i <= MaxClients && !blue; i++) if(IsClientInGame(i) && IsFakeClient(i) && !IsClientSourceTV(i) && GetClientTeam(i) == 3 && IsPlayerAlive(i)) blue = i;
	if(!Me && me && IsPlayerAlive(me)) { blue = me; if(b != me) b = 0; }
	// A new round can make the player the boss, while no bot is left on that team
	if(Me && me && b == me) { b = 0; blue = 0; for(int i = 1; i <= MaxClients && !blue; i++) if(IsClientInGame(i) && IsFakeClient(i) && !IsClientSourceTV(i) && IsPlayerAlive(i)) blue = i; }
	if(b) { ConfigMap cfg = FF2R_GetBossData(b); cfg.Get("name", name, sizeof(name)); }
	PrintToServer("CLIP state round=%d human=%d team=%d boss=%d blue=%d name=%s;", GameRules_GetProp("m_iRoundState"), me, me ? GetClientTeam(me) : -1, b, blue ? GetClientUserId(b ? b : blue) : 0, name);
	for(int i = 1; i <= MaxClients; i++) if(IsClientInGame(i) && Cast[i]) { float p[3]; GetClientAbsOrigin(i, p); SubtractVectors(p, Spot, p); PrintToServer("CLIP who %d cast %d alive %d class %d health %d at %.0f %.0f %.0f conds %x", i, Cast[i], IsPlayerAlive(i), TF2_GetPlayerClass(i), GetClientHealth(i), p[0], p[1], p[2], GetEntProp(i, Prop_Send, "m_nPlayerCond")); }
	return Plugin_Handled;
}
Action C_Start(int client, int args)
{
	if(!client) return Plugin_Handled;
	char s[200]; GetCmdArgString(s, sizeof(s)); ReplaceString(s, sizeof(s), "\"", ""); ReplaceString(s, sizeof(s), ";", "");
	File f = OpenFile("addons/sourcemod/data/clip_request.txt", "w"); f.WriteLine("start %s", s); delete f;
	ReplyToCommand(client, "[CLIP] asked"); return Plugin_Handled;
}

public void OnGameFrame()
{
	int me = Human(); if(!me || !CamFov || Me >= 0) return;
	if(GetClientTeam(me) != 1) { ChangeClientTeam(me, 1); static const char panel[][] = { "info", "team", "class_red", "class_blue", "arena_team" }; for(int i; i < sizeof(panel); i++) ShowVGUIPanel(me, panel[i], _, false); return; }
	SetEntProp(me, Prop_Send, "m_iObserverMode", 7); SetEntPropEnt(me, Prop_Send, "m_hObserverTarget", -1);
	SetEntProp(me, Prop_Send, "m_iFOV", CamFov); SetEntProp(me, Prop_Send, "m_iDefaultFOV", CamFov);
	int b = Follow > 0.0 ? Boss() : 0;
	if(b)
	{
		float p[3], d[3], a[3]; GetClientAbsOrigin(b, p); p[2] += 50.0;
		for(int i; i < 3; i++) { p[i] = Aim[i] + (p[i] - Aim[i]) * Follow; d[i] = p[i] - Cam[i]; }
		GetVectorAngles(d, a); if(a[0] > 180.0) a[0] -= 360.0;
		for(int i; i < 2; i++) { float turn = a[i] - CamAng[i]; while(turn > 180.0) turn -= 360.0; while(turn < -180.0) turn += 360.0; CamAng[i] += turn * 0.08; }
	}
	float eye[3]; eye = Cam; eye[2] -= GetEntPropFloat(me, Prop_Send, "m_vecViewOffset[2]");
	TeleportEntity(me, eye, CamAng, {0.0, 0.0, 0.0});
}
public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3], float angles[3])
{
	if(!Cast[client] || (!IsFakeClient(client) && Me != Cast[client] - 1)) return Plugin_Continue;
	bool on = Until[client] > GetGameTime();
	buttons = on ? Buttons[client] : 0; vel[0] = on ? Move[client][0] : 0.0; vel[1] = on ? Move[client][1] : 0.0; vel[2] = 0.0;
	if(Free[client]) return Plugin_Changed;
	if(!on) Face[client][0] = 0.0;
	angles[0] = Face[client][0]; angles[1] = Face[client][1]; angles[2] = 0.0; TeleportEntity(client, NULL_VECTOR, angles, NULL_VECTOR);
	return Plugin_Changed;
}

bool Solid(int e, int m) { return !e || e > MaxClients; }
bool Sun(float to[3])	// The direction in which the sun is
{
	char key[32], value[64];
	for(int i; i < EntityLump.Length(); i++)
	{
		EntityLumpEntry e = EntityLump.Get(i); bool it; float pitch, yaw, a[3];
		for(int k; k < e.Length; k++)
		{
			e.Get(k, key, sizeof(key), value, sizeof(value));
			if(StrEqual(key, "classname")) it = StrEqual(value, "light_environment");
			else if(StrEqual(key, "pitch")) pitch = StringToFloat(value);
			else if(StrEqual(key, "angles")) { char part[3][16]; ExplodeString(value, " ", part, 3, 16); for(int n; n < 3; n++) a[n] = StringToFloat(part[n]); yaw = a[1]; }
		}
		delete e; if(!it) continue;
		if(!pitch) pitch = a[0];
		pitch = DegToRad(pitch); yaw = DegToRad(yaw); to[0] = -Cosine(yaw) * Cosine(pitch); to[1] = -Sine(yaw) * Cosine(pitch); to[2] = -Sine(pitch);
		return to[2] > 0.0;
	}
	return false;
}
// The ground below a point, which has to be real ground: seen from above, drawn, and not the back of a hill
bool Floor(const float from[3], float down, float out[3])
{
	float b[3]; b = from; b[2] -= down;
	TR_TraceRayFilter(from, b, MASK_SOLID, RayType_EndPoint, Solid); if(TR_StartSolid() || !TR_DidHit() || TR_GetSurfaceFlags() & 0x2C6) return false;
	TR_GetEndPosition(out); float n[3]; TR_GetPlaneNormal(null, n); return n[2] > 0.9;
}
bool Sky(const float from[3], const float dir[3])	// Nothing between here and the sky, in both directions
{
	float a[3], b[3]; a = from; a[2] += 8.0; b = a; for(int i; i < 3; i++) b[i] += dir[i] * 9000.0;
	TR_TraceRayFilter(a, b, MASK_SOLID, RayType_EndPoint, Solid); if(TR_DidHit() && !(TR_GetSurfaceFlags() & 0x6)) return false;
	TR_GetEndPosition(b); for(int i; i < 3; i++) b[i] -= dir[i] * 4.0;
	if(TR_PointOutsideWorld(b)) return false;
	TR_TraceRayFilter(b, a, MASK_SOLID, RayType_EndPoint, Solid); return !TR_DidHit() || TR_GetFraction() > 0.995;
}
// Where players can walk, from the spawns and the points on: a camera outside of it sees walls without a back, because mappers leave those out
StringMap Reach; ArrayList Walk;
char[] Cell(const float p[3], int up = 0) { char k[16]; IntToString((RoundToFloor(p[0] / 64.0) + 256) | (RoundToFloor(p[1] / 64.0) + 256) << 9 | (RoundToFloor(p[2] / 64.0) + 128 + up) << 18, k, sizeof(k)); return k; }
bool World0(int e, int m) { return !e; }
Action C_Flood(int args)
{
	delete Reach; delete Walk; Reach = new StringMap(); Walk = new ArrayList(3); float p[3], q[3], t[3];
	static const char from[][] = { "info_player_teamspawn", "team_control_point" };
	for(int k; k < 2; k++) { int e = -1; while((e = FindEntityByClassname(e, from[k])) != -1) { GetEntPropVector(e, Prop_Data, "m_vecAbsOrigin", p); p[2] += 20.0; p[0] = RoundToFloor(p[0] / 64.0) * 64.0 + 32.0; p[1] = RoundToFloor(p[1] / 64.0) * 64.0 + 32.0; Step(p); } }
	for(int i; i < Walk.Length && i < 40000; i++) for(int d; d < 4; d++)
	{
		Walk.GetArray(i, p); q = p; q[d / 2] += d % 2 ? 64.0 : -64.0;
		for(float up = 18.0; up < 60.0; up += 27.0)
		{
			float a[3], b[3]; a = p; b = q; a[2] += up; b[2] += up;
			TR_TraceHullFilter(a, b, {-20.0, -20.0, 0.0}, {20.0, 20.0, 70.0}, MASK_PLAYERSOLID, World0); if(TR_DidHit()) continue;
			t = b; Step(t); break;
		}
	}
	PrintToServer("CLIP flood %d", Walk.Length); return Plugin_Handled;
}
void Step(float p[3])
{
	float b[3]; b = p; b[2] -= 500.0; TR_TraceHullFilter(p, b, {-20.0, -20.0, 0.0}, {20.0, 20.0, 70.0}, MASK_PLAYERSOLID, World0);
	if(TR_StartSolid() || !TR_DidHit()) return; TR_GetEndPosition(p); float n[3]; TR_GetPlaneNormal(null, n); if(n[2] < 0.7) return;
	char c[16]; int was; c = Cell(p); if(Reach.GetValue(c, was)) return; Reach.SetValue(c, 1); Walk.PushArray(p);
}
bool Walkable(const float p[3]) { int v; for(int up = -1; up < 2; up++) if(Reach.GetValue(Cell(p, up), v)) return true; return false; }
bool Under(const float cam[3])	// The camera is above ground where players can be
{
	float b[3]; b = cam; b[2] -= 500.0; TR_TraceRayFilter(cam, b, MASK_PLAYERSOLID, RayType_EndPoint, World0); if(TR_StartSolid() || !TR_DidHit()) return false;
	TR_GetEndPosition(b); return Walkable(b);
}
// What the camera sees: walls that aren't drawn, and things right in front of it
void View(const float cam[3], const float to[3], int &holes, int &close, int &sky)
{
	float d[3], a[3], f[3], r[3], u[3], b[3]; SubtractVectors(to, cam, d); GetVectorAngles(d, a); GetAngleVectors(a, f, r, u); holes = close = sky = 0;
	for(int x; x < 36; x++) for(int y; y < 20; y++)
	{
		float h = (x - 17.5) / 17.5 * 0.459, v = (y - 9.5) / 9.5 * 0.258; for(int i; i < 3; i++) b[i] = cam[i] + (f[i] + r[i] * h + u[i] * v) * 9000.0;
		TR_TraceRayFilter(cam, b, CONTENTS_SOLID | CONTENTS_MOVEABLE | CONTENTS_OPAQUE | CONTENTS_WINDOW | CONTENTS_GRATE, RayType_EndPoint, Solid);
		int flags = TR_DidHit() ? TR_GetSurfaceFlags() : 0x80; if(TR_StartSolid()) holes += 100;
		if(flags & 0x6) sky++; else if(flags & 0x380) holes++; else if(TR_GetFraction() * 9000.0 < 330.0) close++;
	}
}
Action C_View(int args) { int h, c, s; View(Cam, Aim, h, c, s); PrintToServer("CLIP view holes %d close %d sky %d walk %d", h, c, s, Reach && Under(Cam)); return Plugin_Handled; }
bool Hidden(const float cam[3], float high)	// Something stands before the characters, or before the top of a jump
{
	float q[3];
	for(float f; f <= 400.0; f += 100.0) for(float z = 50.0; z <= high; z += 140.0) { Place(f, 0.0, z, q); TR_TraceHullFilter(q, cam, {-6.0, -6.0, -6.0}, {6.0, 6.0, 6.0}, MASK_SOLID, Solid); if(TR_DidHit()) return true; }
	return false;
}
Action C_Find(int args)	// clip_find AMOUNT [NEAR] [BUMPS] : NEAR is how far from the control point at most
{
	float sun[3], box[3], up[3] = {0.0, 0.0, 1.0}, mid[3]; bool lit = Sun(sun); int e = FindEntityByClassname(-1, "sky_camera"); if(e != -1) GetEntPropVector(e, Prop_Data, "m_vecOrigin", box);
	float near = GetCmdArgFloat(2), bumps = args > 2 ? GetCmdArgFloat(3) : 24.0; int point = FindEntityByClassname(-1, "team_control_point"); if(point != -1) GetEntPropVector(point, Prop_Data, "m_vecAbsOrigin", mid);
	PrintToServer("CLIP sun %d %.2f %.2f %.2f point %.0f %.0f %.0f", lit, sun[0], sun[1], sun[2], mid[0], mid[1], mid[2]);
	int want = GetCmdArgInt(1), seen, why[7]; float best[12], keep[12][3], turn[12], p[3], n[3]; float until = GetEngineTime() + 6.0;
	for(int k; k < Walk.Length && GetEngineTime() < until; k++)
	{
		int c = k * 7919 % Walk.Length; Walk.GetArray(c, p);
		if(near && GetVectorDistance(p, mid) > near) continue;
		if(!near && (RoundToFloor(p[0] / 64.0) + RoundToFloor(p[1] / 64.0)) % 2) continue;
		n = p; n[2] += 40.0; if(!Floor(n, 90.0, p) || !Sky(p, up) || (lit && !near && !Sky(p, sun))) { why[0]++; continue; }
		p[2] += 5.0;
		for(int yaw; yaw < 360; yaw += 15)
		{
			float s[3], q[3], t[3]; s = Spot; Spot = p; Yaw = float(yaw); bool ok = true; float score; int light;
			for(float f = -80.0; f <= 400.0 && ok; f += 80.0) for(float w = -80.0; w <= 80.0 && ok; w += 80.0)
			{
				Place(f, w, 60.0, q);
				if(!Floor(q, 90.0 + bumps, t) || FloatAbs(t[2] - p[2] + 5.0) > bumps || !Walkable(t)) ok = false; else if(!lit || Sky(t, sun)) light++;
			}
			if(!ok || (!near && light < 18)) { why[1]++; Spot = s; continue; }
			Place(165.0, 560.0, 125.0, t); if(!Under(t)) { why[2]++; Spot = s; continue; }
			for(float f = -80.0; f <= 400.0 && ok; f += 120.0) { Place(f, 0.0, 50.0, q); TR_TraceHullFilter(q, t, {-8.0, -8.0, -8.0}, {8.0, 8.0, 8.0}, MASK_SOLID, Solid); if(TR_DidHit()) ok = false; }
			if(!ok) { why[3]++; Spot = s; continue; }
			int holes, close, sky; Place(165.0, 0.0, 52.0, q); View(t, q, holes, close, sky);
			if(holes > 2) { why[4]++; Spot = s; continue; }
			if(close > 20) { why[5]++; Spot = s; continue; }
			float far[3]; bool all = true;
			Place(200.0, 700.0, 160.0, far); Place(200.0, 0.0, 85.0, q); View(far, q, holes, close, sky); if(!Under(far) || holes > 2 || close > 25 || Hidden(far, 90.0)) all = false; else score += 1.0;
			if(all || GetCmdArgInt(4) < 1) { Place(250.0, 820.0, 200.0, far); Place(250.0, 0.0, 190.0, q); View(far, q, holes, close, sky); if(!Under(far) || holes > 2 || close > 25 || Hidden(far, 330.0)) all = false; else score += 2.0; }
			if(!all && GetCmdArgInt(4)) { why[6]++; Spot = s; continue; }
			if(light < GetCmdArgInt(5)) { why[1]++; Spot = s; continue; }
			for(float w = -600.0; w <= 1000.0; w += 200.0) { Place(200.0 + (w - 200.0) * 0.4, -120.0, 90.0, q); Place(w, -2000.0, 200.0, far); TR_TraceRayFilter(q, far, MASK_SOLID, RayType_EndPoint, Solid); float d = TR_GetFraction() * 1900.0; score += TR_GetSurfaceFlags() & 0x6 || !TR_DidHit() ? 0.2 : d < 150.0 ? 0.0 : d < 900.0 ? 1.0 : 0.6; }
			float r[3], a[3]; a[1] = Yaw; GetAngleVectors(a, NULL_VECTOR, r, NULL_VECTOR); score += 3.0 * GetVectorDotProduct(r, sun) + light * 0.15 + 0.1; seen++;
			if(near) score += 3.0 * (1.0 - GetVectorDistance(p, mid) / near);
			int at = -1; for(int i; i < want && i < 12; i++) if(best[i] && GetVectorDistance(keep[i], p) < 500.0 && Cosine(DegToRad(turn[i] - Yaw)) > 0.4) { at = i; break; }
			if(at < 0) { at = 0; for(int i = 1; i < want && i < 12; i++) if(best[i] < best[at]) at = i; }
			if(score > best[at]) { best[at] = score; keep[at] = p; turn[at] = Yaw; }
			Spot = s;
		}
	}
	for(int i; i < want && i < 12; i++) if(best[i]) PrintToServer("CLIP spot %.1f %.0f %.0f %.0f %.0f", best[i], keep[i][0], keep[i][1], keep[i][2], turn[i]);
	PrintToServer("CLIP why floor %d ground %d walk %d front %d holes %d close %d wide %d late %d", why[0], why[1], why[2], why[3], why[4], why[5], why[6], GetEngineTime() > until);
	PrintToServer("CLIP found %d", seen); return Plugin_Handled;
}
