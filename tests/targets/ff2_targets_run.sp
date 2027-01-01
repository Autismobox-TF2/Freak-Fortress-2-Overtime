// Scratch: plays every ability of one boss with bots on arena_bosstest and writes down what changed for whom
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
#include "freak_fortress_2/parts.sp"

#if defined EQUIV
#include "old_parts.sp"
#endif

#define PEOPLE 11
// Boss, 2 allies, 8 enemies
char Names[][] = { "B", "A1", "A2", "E1", "E2", "E3", "E4", "E5", "E6", "E7", "E8" };
float Stage[][3] = { {0.0,-900.0,1.0}, {-100.0,-1000.0,1.0}, {200.0,-100.0,1.0}, {0.0,-700.0,1.0}, {300.0,-500.0,1.0}, {-300.0,-500.0,1.0}, {60.0,-150.0,1.0}, {-150.0,0.0,1.0}, {100.0,50.0,1.0}, {0.0,-1250.0,1.0}, {800.0,-900.0,1.0} };
float LookAt[3] = {0.0, -100.0, 0.0};
int Who[PEOPLE];
int Phase, Frames, Case = -1;
float Until;
ArrayList Cases;
bool Record;
char Before[PEOPLE][14][64];
char Changed[PEOPLE][256];
char KeyNames[][] = {"team","alive","class","health","cond","move","gravity","scale","color","look","pos","weapons","ammo","misc"};
char Ents[2048];

void Say(const char[] format, any ...)
{
	char buffer[4096];
	VFormat(buffer, sizeof(buffer), format, 2);
	char path[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, path, sizeof(path), "logs/targets.log");
	File file = OpenFile(path, "a"); file.WriteLine("%s", buffer); delete file;
	PrintToServer("[TEST] %s", buffer);
}

public void OnPluginStart() { Cases = new ArrayList(ByteCountToCells(64)); }

public void OnGameFrame()
{
	if(++Frames < 300 || GetGameTime() < Until)
		return;
	
	switch(Phase)
	{
		case 0:
		{
			ServerCommand("mp_waitingforplayers_cancel 1");
			for(int i; i < PEOPLE + 1; i++) ServerCommand("bot -team %s -class %s", i % 2 ? "red" : "blue", i % 2 ? "soldier" : "demoman");
			Until = GetGameTime() + 5.0; Phase = 1;
		}
		case 1:
		{
			if(GameRules_GetRoundState() != RoundState_Stalemate) return;
			int count;
			for(int i; i < PEOPLE; i++) Who[i] = 0;
			for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && !IsClientSourceTV(c))
			{
				count++;
				if(!Who[0] && FF2R_GetBossData(c)) Who[0] = c;
			}
			if(!Who[0] || count < PEOPLE) return;
			int at = 1;
			for(int c = 1; c <= MaxClients && at < PEOPLE; c++) if(IsClientInGame(c) && !IsClientSourceTV(c) && c != Who[0]) Who[at++] = c;
			if(!Cases.Length)
			{
				StringMapSnapshot snap = FF2R_GetSpecialData(0).Snapshot();
				for(int i; i < snap.Length; i++)
				{
					char key[64]; snap.GetKey(i, key, sizeof(key));
					if(StrContains(key, "_case") != -1) Cases.PushString(key);
				}
				delete snap;
				SortADTArray(Cases, Sort_Ascending, Sort_String);
				Say("CASES %d", Cases.Length);
			#if defined SHORT
				Case = Cases.Length - 3;
			#endif
			}
			Until = GetGameTime() + 1.0; Phase = 2;
		#if defined EQUIV
			if(Case == -1) Equal();
		#endif
		}
		case 2:	// New lives for everyone
		{
			if(GameRules_GetRoundState() != RoundState_Stalemate) { Phase = 1; return; }
			if(++Case >= Cases.Length)
			{
				Phase = 9; Say("DONE core"); Say("DONE abilities"); ServerCommand("quit"); return;
			}
			if(Case < 0)
			{
				Phase = 9; Say("DONE core"); Say("DONE abilities"); ServerCommand("quit"); return;
			}
			ClearUp();
			for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && !IsClientSourceTV(c) && GetClientTeam(c) > 1)
			{
				bool known;
				for(int i; i < PEOPLE; i++) if(Who[i] == c) known = true;
				if(!known) ChangeClientTeam(c, 1);
			}
			int team = GetClientTeam(Who[0]) == 2 ? 2 : 3;
			for(int i = 1; i < PEOPLE; i++) Join(Who[i], i < 3 ? team : 5 - team, i < 3);
			FF2R_CreateBoss(Who[0], FF2R_GetSpecialData(0), team);
			if(!IsPlayerAlive(Who[0])) TF2_RespawnPlayer(Who[0]);
			char next[64]; Cases.GetString(Case, next, sizeof(next));
			if(!StrContains(next, "rage_target_player")) { FF2R_CreateBoss(Who[8], FF2R_GetSpecialData(0), 5 - team); FF2R_CreateBoss(Who[10], FF2R_GetSpecialData(0), 5 - team); }
			Until = GetGameTime() + 0.6; Phase = 3;
		}
		case 3:
		{
			for(int i; i < PEOPLE; i++) Place(i);
			Until = GetGameTime() + 0.3; Phase = 4;
		}
		case 4:
		{
			for(int i; i < PEOPLE; i++) { Place(i); Changed[i][0] = 0; Take(i, Before[i]); }
			Ents[0] = 0;
			char ability[64]; Cases.GetString(Case, ability, sizeof(ability));
			BossData boss = FF2R_GetBossData(Who[0]);
			boss.SetInt("target userid", GetClientUserId(Who[5]));	// E3
			if(!StrContains(ability, "rage_steal")) for(int i = 1; i < PEOPLE; i++) TF2_AddCondition(Who[i], view_as<TFCond>(30), 20.0);
			if(!StrContains(ability, "rage_drop")) { for(int i; i < PEOPLE; i++) { float pos[3]; pos = Stage[i]; pos[2] = 400.0; TeleportEntity(Who[i], pos); SetEntityFlags(Who[i], GetEntityFlags(Who[i]) & ~FL_ONGROUND); SetEntPropEnt(Who[i], Prop_Send, "m_hGroundEntity", -1);} }
			for(int i; i < PEOPLE; i++) Take(i, Before[i]);
			PrintToServer("[CASE] %s", ability);
			char ids[128]; for(int i; i < PEOPLE; i++) Format(ids, sizeof(ids), "%s %s=%d", ids, Names[i], Who[i]);
			PrintToServer("[WHO]%s", ids);
			Record = true;
			int slot = boss.GetAbility(ability).GetInt("slot");
			FF2R_DoBossSlot(Who[0], slot, slot);
			for(int i; i < PEOPLE; i++) Compare(i, 0);
			Until = GetGameTime() + 0.05; Phase = 5;
		}
		case 8:
		{
			char text[256];
			for(int i; i < PEOPLE; i++) Format(text, sizeof(text), "%s %s=%d", text, Names[i], GetClientHealth(Who[i]));
			Say("SPECIALS health, all had 3000:%s", text);
			Phase = 9; Say("DONE core"); Say("DONE abilities"); ServerCommand("quit");
		}
		case 5, 6, 7:
		{
			for(int i; i < PEOPLE; i++) Compare(i, Phase - 4);
			if(Phase == 5)
			{
				char now[64]; Cases.GetString(Case, now, sizeof(now));
				if(!StrContains(now, "rage_immune")) for(int i; i < PEOPLE; i++) TF2_AddCondition(Who[i], view_as<TFCond>(27), 20.0);
			}
			Until = GetGameTime() + (Phase == 5 ? 0.4 : 1.2);
			if(++Phase == 8)
			{
				Record = false;
				char ability[64]; Cases.GetString(Case, ability, sizeof(ability));
				char text[3000];
				for(int i; i < PEOPLE; i++) if(Changed[i][0]) Format(text, sizeof(text), "%s | %s:%s", text, Names[i], Changed[i]);
				Say("CASE %s%s # %s", ability, text, Ents);
				Phase = 2;
			}
		}
	}
}

void ClearUp()
{
	static const char Classes[][] = { "obj_sentrygun", "obj_dispenser", "prop_dynamic", "tf_projectile_rocket", "tf_ragdoll", "info_target", "tf_pumpkin_bomb", "prop_physics_multiplayer", "tf_dropped_weapon", "tf_ammo_pack", "eyeball_boss" };
	for(int i; i < sizeof(Classes); i++)
	{
		int e = -1;
		while((e = FindEntityByClassname(e, Classes[i])) != -1) if(!GetEntProp(e, Prop_Data, "m_iHammerID")) RemoveEntity(e);
	}
}

void Join(int client, int team, bool minion)
{
	if(FF2R_GetBossData(client)) FF2R_CreateBoss(client, null);
	if(GetClientTeam(client) != team || FF2R_GetBossData(client))
	{
		SetEntProp(client, Prop_Send, "m_lifeState", 2);
		ChangeClientTeam(client, team);
		SetEntProp(client, Prop_Send, "m_lifeState", 0);
	}
	if(minion) FF2R_SetClientMinion(client, 1);
	TF2_RespawnPlayer(client);
	if(minion) FF2R_SetClientMinion(client, 1);
}

void Place(int i)
{
	int client = Who[i];
	float ang[3];
	ang[1] = 90.0;
	if(!i)
	{
		float eye[3], vec[3];
		eye = Stage[0]; eye[2] += GetEntPropFloat(client, Prop_Send, "m_vecViewOffset[2]");
		SubtractVectors(LookAt, eye, vec); GetVectorAngles(vec, ang); if(ang[0] > 180.0) ang[0] -= 360.0;
	}
	TeleportEntity(client, Stage[i], ang, {0.0,0.0,0.0});
	SetEntityHealth(client, i == 7 ? 1000 : 3000);
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3], float angles[3])
{
	if(Phase == 8) for(int i; i < PEOPLE; i++) if(IsClientInGame(Who[i])) SetEntProp(Who[i], Prop_Send, "m_nWaterLevel", 3);
	for(int i; i < PEOPLE; i++) if(Who[i] == client) { GetClientEyeAngles(client, angles); return Plugin_Changed; }
	return Plugin_Continue;
}

void Take(int i, char out[14][64])
{
	int c = Who[i];
	FormatEx(out[0], 64, "%d", GetClientTeam(c));
	FormatEx(out[1], 64, "%d", IsPlayerAlive(c));
	FormatEx(out[2], 64, "%d%s", TF2_GetPlayerClass(c), FF2R_GetBossData(c) ? " boss" : "");
	int health = GetClientHealth(c);
	FormatEx(out[3], 64, "%d", health);
	FormatEx(out[4], 64, "%x.%x.%x.%x", GetEntProp(c, Prop_Send, "m_nPlayerCond"), GetEntProp(c, Prop_Send, "m_nPlayerCondEx"), GetEntProp(c, Prop_Send, "m_nPlayerCondEx2"), GetEntProp(c, Prop_Send, "m_nPlayerCondEx3"));
	FormatEx(out[5], 64, "%d.%d.%.0f", GetEntityMoveType(c), (GetEntityFlags(c) & FL_FROZEN) != 0, GetEntPropFloat(c, Prop_Send, "m_flMaxspeed"));
	FormatEx(out[6], 64, "%.2f", GetEntityGravity(c));
	FormatEx(out[7], 64, "%.2f", GetEntPropFloat(c, Prop_Send, "m_flModelScale"));
	FormatEx(out[8], 64, "%x.%d", GetEntProp(c, Prop_Send, "m_clrRender"), GetEntProp(c, Prop_Send, "m_nRenderMode"));
	char model[64], overlay[40]; GetEntPropString(c, Prop_Send, "m_iszCustomModel", model, sizeof(model)); GetEntPropString(c, Prop_Send, "m_szScriptOverlayMaterial", overlay, sizeof(overlay));
	FormatEx(out[9], 64, "%d.%d.%s.%s", GetEntProp(c, Prop_Send, "m_bGlowEnabled"), GetEntProp(c, Prop_Send, "m_nForcedSkin"), overlay, model);
	float pos[3]; GetClientAbsOrigin(c, pos);
	FormatEx(out[10], 64, "%d %d %d", RoundToNearest(pos[0] / 20.0), RoundToNearest(pos[1] / 20.0), RoundToNearest(pos[2] / 20.0));
	int active = GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon");
	int w[3]; for(int s; s < 3; s++) { w[s] = GetPlayerWeaponSlot(c, s); w[s] = w[s] == -1 ? -1 : GetEntProp(w[s], Prop_Send, "m_iItemDefinitionIndex"); }
	FormatEx(out[11], 64, "%d %d %d %d", active == -1 ? -1 : GetEntProp(active, Prop_Send, "m_iItemDefinitionIndex"), w[0], w[1], w[2]);
	int weapon = GetPlayerWeaponSlot(c, 0);
	FormatEx(out[12], 64, "%d %d %d", GetEntProp(c, Prop_Data, "m_iAmmo", _, 1), GetEntProp(c, Prop_Data, "m_iAmmo", _, 2), weapon == -1 ? 0 : GetEntProp(weapon, Prop_Send, "m_iClip1"));
	float punch[3]; GetEntPropVector(c, Prop_Send, "m_vecPunchAngle", punch);
	float ang[3]; GetClientEyeAngles(c, ang);
	FormatEx(out[13], 64, "%d %d %d %d %d", GetEntProp(c, Prop_Send, "m_iFOV"), RoundToNearest(ang[1]), RoundToNearest(ang[2]), RoundToNearest(punch[0] + punch[1] + punch[2]), RoundToNearest(GetEntPropFloat(c, Prop_Send, "m_flChargeMeter")));
}

void Compare(int i, int when)
{
	char now[14][64]; Take(i, now);
	for(int k; k < 14; k++)
	{
		if(StrEqual(now[k], Before[i][k])) continue;
		char add[150]; FormatEx(add, sizeof(add), " %s@%d(%s>%s)", KeyNames[k], when, Before[i][k], now[k]);
		char test[32]; FormatEx(test, sizeof(test), " %s@", KeyNames[k]);
		if(StrContains(Changed[i], test) == -1) StrCat(Changed[i], sizeof(Changed[]), add);
		strcopy(Before[i][k], 64, now[k]);
	}
}

public void OnEntityCreated(int entity, const char[] classname)
{
	if(Record && entity > MaxClients && StrContains(classname, "weapon") == -1 && StrContains(classname, "wearable") == -1 && StrContains(classname, "viewmodel") == -1)
		RequestFrame(Frame_Entity, EntIndexToEntRef(entity));
}

void Frame_Entity(int ref)
{
	int entity = EntRefToEntIndex(ref);
	if(entity == -1) return;
	char classname[48]; float pos[3];
	GetEntityClassname(entity, classname, sizeof(classname));
	GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", pos);
	if(strlen(Ents) < 1500) Format(Ents, sizeof(Ents), "%s %s(%d %d %d)", Ents, classname, RoundToNearest(pos[0]), RoundToNearest(pos[1]), RoundToNearest(pos[2]));
}

#if defined EQUIV
// The same random configs, places and dice for the functions of main and the new ones
void Equal()
{
	int wrong, tests, somebody, listed;
	float back[PEOPLE][3];
	for(int i; i < PEOPLE; i++) GetClientAbsOrigin(Who[i], back[i]);
	static const char Keys[][] = { "boss", "target", "enemies", "allies", "aimed enemy", "nearest enemy", "random enemy" };
	static const char Wheres[][] = { "", "look", "boss", "target", "enemies", "allies", "aimed enemy", "nearest enemy", "random enemy", "nonsense" };
	for(int round; round < 400; round++)
	{
		for(int i; i < PEOPLE; i++)
		{
			float pos[3], ang[3];
			pos[0] = GetRandomFloat(-700.0, 700.0); pos[1] = GetRandomFloat(-1700.0, 1900.0); pos[2] = 1.0;
			ang[0] = GetRandomFloat(-10.0, 30.0); ang[1] = GetRandomFloat(-180.0, 180.0);
			TeleportEntity(Who[i], pos, ang);
		}
		int client = Who[0];
		BossData boss = FF2R_GetBossData(client);
		boss.SetInt("target userid", round % 5 ? GetClientUserId(Who[GetRandomInt(0, PEOPLE - 1)]) : 0);
		if(round % 2)	// Somebody under the crosshair
		{
			float p[3], q[3], a[3]; GetClientEyePosition(client, p); GetClientEyePosition(Who[GetRandomInt(1, PEOPLE - 1)], q); SubtractVectors(q, p, a); GetVectorAngles(a, a);
			if(a[0] > 180.0) a[0] -= 360.0;
			TeleportEntity(client, NULL_VECTOR, a);
		}
		for(int n; n < 50; n++)
		{
			ConfigData cfg = view_as<ConfigData>(new StringMap());
			for(int k; k < sizeof(Keys); k++)
			{
				int dice = GetURandomInt() % 5;
				if(dice) cfg.SetString(Keys[k], dice == 1 ? "true" : dice == 2 ? "" : dice == 3 ? "false" : "25.0");
			}
			char value[16];
			if(GetURandomInt() % 3) { FormatEx(value, sizeof(value), GetURandomInt() % 5 ? "%.1f" : "", GetRandomFloat(0.0, 2500.0)); cfg.SetString("distance", value); }
			if(!(GetURandomInt() % 3)) { FormatEx(value, sizeof(value), "%.1f", GetRandomFloat(0.0, 120.0)); cfg.SetString("angle", value); }
			if(GetURandomInt() % 3) cfg.SetString("where", Wheres[GetURandomInt() % (sizeof(Wheres) - 1)]);
			if(GetURandomInt() % 2) { FormatEx(value, sizeof(value), "%.1f", GetRandomFloat(0.0, 2500.0)); cfg.SetString("where distance", value); }
			if(!(GetURandomInt() % 4)) cfg.SetString("targets", GetURandomInt() % 2 ? "" : "true");	// Only a section counts
			if(!(GetURandomInt() % 8)) view_as<ConfigMap>(cfg).SetSection("targets");	// And only with a part
			int usual = GetURandomInt() % 7, seed = GetURandomInt();
			int one[MAXTF2PLAYERS], two[MAXTF2PLAYERS];
			for(int group; group < 7; group++)
			{
				bool a = IsChosen(cfg, group, usual), b = Old_IsChosen(cfg, group, usual);
				tests++; if(a != b) wrong++;
				SetURandomSeedSimple(seed); int c1 = GetGroup(client, group, cfg, one, n % 2 == 0);
				SetURandomSeedSimple(seed); int c2 = Old_GetGroup(client, group, cfg, two, n % 2 == 0);
				tests++; if(c1) somebody++;
				if(c1 != c2) wrong++; else for(int i; i < c1; i++) if(one[i] != two[i]) { wrong++; break; }
			}
			if(IsChosen(cfg, Group_Listed, usual)) listed++;
			SetURandomSeedSimple(seed); int o1 = GetOnePlayer(client, cfg);
			SetURandomSeedSimple(seed); int o2 = Old_GetOnePlayer(client, cfg);
			tests++; if(o1 != o2) wrong++;
			int w1 = GetWhere(cfg), w2 = Old_GetWhere(cfg);
			tests++; if((w1 == WHERE_LOOK ? 7 : w1) != w2) wrong++;
			SetURandomSeedSimple(seed); ArrayList p1 = GetPlaces(client, cfg);
			SetURandomSeedSimple(seed); ArrayList p2 = Old_GetPlaces(client, cfg);
			tests++;
			if((p1 == null) != (p2 == null) || (p1 && p1.Length != p2.Length)) wrong++;
			else if(p1) for(int i; i < p1.Length; i++) { Spot s1, s2; p1.GetArray(i, s1); p2.GetArray(i, s2); if(s1.User != s2.User || GetVectorDistance(s1.Pos, s2.Pos) > 0.0) { wrong++; break; } }
			delete p1; delete p2;
			DeleteCfg(cfg);
		}
	}
	Say("EQUAL %d comparisons, %d with somebody, %d different, %d wrongly listed", tests, somebody, wrong, listed);
	for(int i; i < PEOPLE; i++) TeleportEntity(Who[i], back[i]);
	SetURandomSeedSimple(GetSysTickCount());
}
#endif

stock void OtherBosses()
{
#if !defined OLD
	int other = Who[PEOPLE - 1];
	FF2R_CreateBoss(other, FF2R_GetSpecialData(0), GetClientTeam(other));
	static const char Choices[][] = { "other bosses", "minions", "other bosses, minions", "boss, other bosses" };
	for(int i; i < sizeof(Choices); i++)
	{
		ConfigData cfg = view_as<ConfigData>(new StringMap());
		cfg.SetSection("targets").SetSection("1").SetString("who", Choices[i]);
		int players[MAXTF2PLAYERS]; Targets found; char text[128];
		int count = GetTargets(Who[0], cfg, players, found);
		for(int a; a < count; a++) for(int b; b < PEOPLE; b++) if(Who[b] == players[a]) Format(text, sizeof(text), "%s %s", text, Names[b]);
		Say("WHO %s:%s", Choices[i], text);
		DeleteCfg(cfg);
	}
#endif
}

// special_hud_text and special_water always run. There is no water here, so the boss makes everyone wet before its plugins look
stock void Specials()
{
	for(int i; i < PEOPLE; i++) { Place(i); SetEntityHealth(Who[i], 3000); }
	PrintToServer("[CASE] specials");
	char ids[128]; for(int i; i < PEOPLE; i++) Format(ids, sizeof(ids), "%s %s=%d", ids, Names[i], Who[i]);
	PrintToServer("[WHO]%s", ids);
	FF2R_CreateBoss(Who[0], FF2R_GetSpecialData(1), GetClientTeam(Who[0]));
	Place(0);
}

