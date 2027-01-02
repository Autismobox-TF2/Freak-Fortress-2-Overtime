/*
	Uses abilities in a round with bots and writes down what happened to whom, for tests/effects/run.py, which says whether that
	is right. See tests/README.md. Never put this on a server where people play.

	Each line of data/ff2_effects.txt is one case: number, boss, slot, scene, and what the players do afterwards
*/

#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>

#pragma semicolon 1
#pragma newdecls required

#define PEOPLE	12
#define LOOK	PEOPLE	// The spot where the boss looks, as if it is a person
#define FACTS	40
#define NEAR	85.0	// Something this close to a person is about them

// What the players do after the ability is used, in the same order as in cases.py
enum
{
	Do_Hit = (1 << 0),	// One after another they hit an enemy
	Do_Voice = (1 << 1),	// Calls for a Medic
	Do_Walk = (1 << 2),
	Do_Shoot = (1 << 3),	// A rocket of each player, high above them
	Do_Die = (1 << 4),	// One after another they die, and come back
	Do_Attack = (1 << 5),
	Do_Jump = (1 << 6),
	Do_Hurt = (1 << 7),	// One after another they are hit
	Do_Switch = (1 << 8),	// To their melee weapon
	Do_Arrow = (1 << 9),	// An arrow of each player at the ground next to them
	Do_Give = (1 << 10),	// Everyone gets condition 16
	Do_Blast = (1 << 11),	// One after another they push the boss away with air
	Do_Uber = (1 << 12),	// One after another they get an Übercharge
	Do_Jar = (1 << 13)	// A jar of the boss breaks high above everyone
}

#define TURNS	(Do_Hit|Do_Die|Do_Hurt|Do_Blast|Do_Uber)

enum
{
	Phase_Bots,
	Phase_Round,
	Phase_Prepare,
	Phase_Again,
	Phase_Place,
	Phase_Use,
	Phase_Watch,
	Phase_Done
}

// The boss, three allies (the second is a minion) and enemies. The last one is another boss
static const char Names[PEOPLE + 1][] = { "B", "A1", "A2", "A3", "E1", "E2", "E3", "E4", "E5", "E6", "E7", "E8", "L" };
static const TFClassType Classes[PEOPLE] = { TFClass_Heavy, TFClass_Scout, TFClass_Soldier, TFClass_Engineer, TFClass_Soldier, TFClass_Medic, TFClass_Sniper, TFClass_DemoMan, TFClass_Heavy, TFClass_Pyro, TFClass_Spy, TFClass_Soldier };
// To the right of the boss and in front of it. E6 is behind a wall
static const float Places[PEOPLE + 1][2] = { {0.0, 0.0}, {-310.0, -330.0}, {190.0, -310.0}, {500.0, -330.0}, {0.0, 150.0}, {190.0, 440.0}, {-240.0, 500.0}, {-230.0, -150.0}, {420.0, -60.0}, {0.0, 700.0}, {-430.0, 60.0}, {320.0, -560.0}, {0.0, 450.0} };
static const float Healths[PEOPLE] = { 0.9, 0.45, 0.75, 0.55, 0.9, 0.3, 0.7, 0.4, 0.8, 0.2, 0.6, 0.55 };
static const int Slots[PEOPLE] = { 2, 0, 0, 3, 0, 0, 0, 1, 2, 0, 2, 2 };	// Weapon in hand
static const float Middle[3] = { 88.0, 900.0, 0.0 };

int Who[PEOPLE];
int Phase, Frames, Case = -1, Used;
float Until, UsedAt;
ArrayList Cases;
int Number, Slot, Done;
int Turn, TurnPart;	// Whose turn it is to hit, die or be hit
int Waiting;	// Who got an Übercharge that plugins don't know about yet
int Spare[PEOPLE];	// Dead players of the boss's team, who can come back
bool SpareSeen[PEOPLE];
int LastHealth[PEOPLE];
float NextAttack;
int Attacked;
float LastPos[PEOPLE][3];
char BossName[64], Scene[64];
StringMap Seen[PEOPLE + 1];
char Before[PEOPLE][FACTS][48];
int Shots[PEOPLE];
float ShotSpeed[PEOPLE][3];
bool Record, Given;
float Start[PEOPLE][3], StartAng[PEOPLE][3];
int Jar;
int Things[PEOPLE];	// A sentry gun, Dispenser or ammo pack of each person

void Say(const char[] format, any ...)
{
	static char path[PLATFORM_MAX_PATH];
	if(!path[0])
		BuildPath(Path_SM, path, sizeof(path), "logs/ff2_effects.log");
	
	char buffer[2000];
	VFormat(buffer, sizeof(buffer), format, 2);
	File file = OpenFile(path, "a");
	file.WriteLine("%s", buffer);
	delete file;
}

public void OnPluginStart()
{
	char path[PLATFORM_MAX_PATH], line[256];
	BuildPath(Path_SM, path, sizeof(path), "data/ff2_effects.txt");
	Cases = new ArrayList(ByteCountToCells(sizeof(line)));
	File file = OpenFile(path, "r");
	while(file.ReadLine(line, sizeof(line)))
	{
		TrimString(line);
		if(line[0])
			Cases.PushString(line);
	}
	delete file;
	
	for(int i; i <= PEOPLE; i++)
	{
		Seen[i] = new StringMap();
	}
	
	AddNormalSoundHook(OnSound);
	static const char Messages[][] = { "Fade", "Shake", "HudMsg", "HudText", "KeyHintText", "HintText", "TextMsg", "HudNotifyCustom", "TutorialText", "SayText2", "SayText", "ShowMenu", "VGUIMenu", "PlayerTauntSoundLoopStart", "VoiceSubtitle" };
	for(int i; i < sizeof(Messages); i++)
	{
		UserMsg id = GetUserMessageId(Messages[i]);
		if(id != INVALID_MESSAGE_ID)
			HookUserMessage(id, OnMessage);
	}
	static const char Effects[][] = { "TFParticleEffect", "TFExplosion", "BeamPoints", "BeamRingPoint", "GlowSprite", "BeamEnts", "BeamFollow", "BeamLaser" };
	for(int i; i < sizeof(Effects); i++)
	{
		AddTempEntHook(Effects[i], OnEffect);
	}
	RegServerCmd("ff2_effect", OnCommand);
}

public void OnClientPutInServer(int client)
{
	SDKHook(client, SDKHook_OnTakeDamageAlivePost, OnHurt);
	SDKHook(client, SDKHook_PreThink, OnThink);
	SDKHook(client, SDKHook_PreThinkPost, OnThinkPost);
	SDKHook(client, SDKHook_PostThinkPost, OnThink);
}

int Find(int client)
{
	for(int i; i < PEOPLE; i++)
	{
		if(Who[i] == client)
			return i;
	}
	return -1;
}

void See(int i, const char[] format, any ...)
{
	if(!Record || i < 0)
		return;
	
	char key[96];
	VFormat(key, sizeof(key), format, 3);
	Seen[i].SetValue(key, GetGameTime() - UsedAt, false);
}

// Everyone where they were when the ability was used, as that is where places are
void SeeAt(const float pos[3], const char[] key)
{
	if(!Record)
		return;
	
	int best = -1;
	float least = NEAR;
	for(int i = StrEqual(key, "boss comes") ? 1 : 0; i <= PEOPLE; i++)
	{
		float at[3], now[3];
		GetPlace(i, at);
		at[2] = pos[2];
		float distance = GetVectorDistance(at, pos);
		if(i < PEOPLE && Who[i] && IsClientInGame(Who[i]))
		{
			GetClientAbsOrigin(Who[i], now);
			now[2] = pos[2];
			float other = GetVectorDistance(now, pos);
			if(other < distance)
				distance = other;
		}
		if(distance < least)
		{
			least = distance;
			best = i;
		}
	}
	See(best, key);
}

// Something that goes from the boss in this direction
void SeeDirection(const float dir[3], const char[] key, bool flat = false)
{
	float eyes[3], unit[3];
	eyes = Start[0];
	eyes[2] += 75.0;
	unit = dir;
	if(flat)
		unit[2] = 0.0;
	
	NormalizeVector(unit, unit);
	int best = -1;
	float most = flat ? 0.9976 : 0.9994;	// 4 and 2 degrees
	for(int i = 1; i <= PEOPLE; i++)
	{
		float to[3];
		GetPlace(i, to);
		to[2] += i == LOOK ? 0.0 : Start[i][2] + 41.0;
		SubtractVectors(to, eyes, to);
		if(flat)
			to[2] = 0.0;
		
		NormalizeVector(to, to);
		float dot = GetVectorDotProduct(to, unit);
		if(dot > most)
		{
			most = dot;
			best = i;
		}
	}
	See(best, key);
}

void GetPlace(int i, float pos[3])
{
	pos = Middle;
	pos[0] += Places[i][0];
	pos[1] += Places[i][1];
}

Action OnCommand(int args)
{
	char buffer[32];
	GetCmdArg(1, buffer, sizeof(buffer));
	See(Find(GetClientOfUserId(StringToInt(buffer[buffer[0] == '#' ? 1 : 0]))), "command");
	return Plugin_Handled;
}

Action OnSound(int clients[MAXPLAYERS], int &count, char sample[PLATFORM_MAX_PATH], int &entity, int &channel, float &volume, int &level, int &pitch, int &flags, char entry[PLATFORM_MAX_PATH], int &seed)
{
	if(!Record)
		return Plugin_Continue;
	
	char key[96];
	FormatEx(key, sizeof(key), "sound:%s", sample);
	if(entity > 0 && entity <= MaxClients)
		See(Find(entity), key);
	
	FormatEx(key, sizeof(key), "heard:%s", sample);
	for(int i; i < count; i++)
	{
		See(Find(clients[i]), key);
	}
	return Plugin_Continue;
}

Action OnMessage(UserMsg id, BfRead msg, const int[] players, int count, bool reliable, bool init)
{
	if(!Record)
		return Plugin_Continue;
	
	char name[32], key[96];
	GetUserMessageName(id, name, sizeof(name));
	FormatEx(key, sizeof(key), "message:%s", name);
	if(StrEqual(name, "HudMsg"))
	{
		char text[64];
		msg.ReadByte();
		msg.ReadFloat();
		msg.ReadFloat();
		for(int i; i < 9; i++)
		{
			msg.ReadByte();
		}
		for(int i; i < 4; i++)
		{
			msg.ReadFloat();
		}
		msg.ReadString(text, sizeof(text));
		if(StrContains(text, "affected") != -1)
			strcopy(key, sizeof(key), "text");
	}
	for(int i; i < count; i++)
	{
		See(Find(players[i]), key);
	}
	return Plugin_Continue;
}

Action OnEffect(const char[] name, const int[] clients, int count, float delay)
{
	if(!Record)
		return Plugin_Continue;
	
	char key[64];
	FormatEx(key, sizeof(key), "effect:%s", name);
	float pos[3];
	if(StrEqual(name, "TFParticleEffect") || StrEqual(name, "TFExplosion"))
	{
		pos[0] = TE_ReadFloat("m_vecOrigin[0]");
		pos[1] = TE_ReadFloat("m_vecOrigin[1]");
		pos[2] = TE_ReadFloat("m_vecOrigin[2]");
		if(StrEqual(name, "TFParticleEffect"))
		{
			Format(key, sizeof(key), "%s:%d", key, TE_ReadNum("m_iParticleSystemIndex"));
			int entity = TE_ReadNum("entindex");
			if(entity > 0 && entity <= MaxClients)
			{
				See(Find(entity), key);
				return Plugin_Continue;
			}
		}
		SeeAt(pos, key);
	}
	else if(StrEqual(name, "BeamPoints"))
	{
		float to[3];
		TE_ReadVector("m_vecStartPoint", pos);
		TE_ReadVector("m_vecEndPoint", to);
		SeeAt(to, "effect:beam end");
		SeeAt(pos, "effect:beam start");
		SubtractVectors(to, Start[0], pos);
		pos[2] -= 75.0;
		SeeDirection(pos, "effect:beam direction");
	}
	else if(StrEqual(name, "BeamRingPoint"))
	{
		TE_ReadVector("m_vecCenter", pos);
		SeeAt(pos, key);
	}
	else if(StrEqual(name, "BeamEnts") || StrEqual(name, "BeamLaser") || StrEqual(name, "BeamFollow"))
	{
		SeeEntity(TE_ReadNum(StrEqual(name, "BeamFollow") ? "m_iEntIndex" : "m_nEndEntity") & 0x7FF, key);
	}
	else if(StrEqual(name, "GlowSprite"))
	{
		TE_ReadVector("m_vecOrigin", pos);
		SeeAt(pos, key);
	}
	return Plugin_Continue;
}

void SeeEntity(int entity, const char[] key)
{
	if(entity > 0 && entity <= MaxClients)
	{
		See(Find(entity), key);
	}
	else if(entity > MaxClients && IsValidEntity(entity))
	{
		float pos[3];
		GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", pos);
		SeeAt(pos, key);
	}
}

public void OnEntityCreated(int entity, const char[] classname)
{
	if(Record && entity > MaxClients && StrContains(classname, "instanced") == -1 && !StrEqual(classname, "tf_ragdoll") && !StrEqual(classname, "tf_ammo_pack") && !StrEqual(classname, "tf_dropped_weapon"))
	{
		RequestFrame(Frame_Entity, EntIndexToEntRef(entity));
		RequestFrame(Frame_Later, EntIndexToEntRef(entity));
	}
}

void Frame_Later(int ref)
{
	CreateTimer(0.1, Timer_Entity, ref, TIMER_FLAG_NO_MAPCHANGE);
}

Action Timer_Entity(Handle timer, int ref)
{
	Frame_Entity(ref);
	
	// Not for one that exploded right away
	int entity = EntRefToEntIndex(ref);
	char key[96];
	if(entity != -1 && GetEntityClassname(entity, key, sizeof(key)) && !StrContains(key, "tf_projectile_"))
	{
		float pos[3];
		GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", pos);
		Format(key, sizeof(key), "stays:%s", key);
		SeeAt(pos, key);
	}
	return Plugin_Stop;
}

void Frame_Entity(int ref)
{
	int entity = EntRefToEntIndex(ref);
	if(entity == -1 || !Record)
		return;
	
	char key[96];
	GetEntityClassname(entity, key, sizeof(key));
	for(int i; i < PEOPLE; i++)
	{
		if(Shots[i] == ref)
			return;
	}
	
	// Of a person, or at the place of one
	Format(key, sizeof(key), "new:%s", key);
	int owner = -1;
	if(HasEntProp(entity, Prop_Send, "m_hBuilder"))
		owner = GetEntPropEnt(entity, Prop_Send, "m_hBuilder");
	else if(HasEntProp(entity, Prop_Send, "m_hThrower"))
		owner = GetEntPropEnt(entity, Prop_Send, "m_hThrower");
	if(owner == -1 && HasEntProp(entity, Prop_Data, "m_hOwnerEntity"))
		owner = GetEntPropEnt(entity, Prop_Data, "m_hOwnerEntity");
	
	if(owner > 0 && owner <= MaxClients)
	{
		char other[96];
		FormatEx(other, sizeof(other), "own%s", key);
		See(Find(owner), other);
	}
	
	int parent = HasEntProp(entity, Prop_Data, "m_pParent") ? GetEntPropEnt(entity, Prop_Data, "m_pParent") : -1;
	if(parent > 0 && parent <= MaxClients)
	{
		char other[96];
		FormatEx(other, sizeof(other), "on%s", key);
		See(Find(parent), other);
		return;
	}
	
	float pos[3], speed[3];
	GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", pos);
	SeeAt(pos, key);
	GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", speed);
	if(StrEqual(key, "new:prop_dynamic"))	// Moved without a speed
	{
		float from[3];
		from = Start[0];
		from[2] += 75.0;
		SubtractVectors(pos, from, speed);
		if(GetVectorLength(speed) > 200.0 || GetVectorLength(speed) < 20.0)
			return;
	}
	if(GetVectorLength(speed) > 1.0)
	{
		Format(key, sizeof(key), "%s direction", key);
		SeeDirection(speed, key);
	}
}

void OnHurt(int victim, int attacker, int inflictor, float damage, int type, int weapon, const float force[3], const float pos[3], int custom)
{
	int who = Find(victim), by = Find(attacker);
	if(TurnPart == 1 && who != by)	// What these tests do themselves
	{
		if(Done & Do_Hurt)
			See(who, "hit for %d", RoundToNearest(damage));
		
		return;
	}
	
	if(damage <= 0.0)
		return;
	
	See(who, "hurt");
	if(who == by)
		See(who, "hurt by self");
	else if(by > 0)
		See(by, "hurts");
	else if(!by)
		See(who, "hurt by boss");
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3], float angles[3])
{
	int i = Find(client);
	if(i == -1)
		return Plugin_Continue;
	
	if(i)
		GetClientEyeAngles(client, angles);
	else
		angles = StartAng[0];	// What a player does with the mouse, also while an ability aims
	
	if(Record && (Done & Do_Walk))
		vel[0] = 150.0;
	
	if(Record && (Done & Do_Attack) && GetGameTime() < UsedAt + 1.6)
		buttons |= IN_ATTACK;
	
	if(Record && (Done & Do_Jump) && GetGameTime() < UsedAt + 1.0)
		buttons |= IN_JUMP;
	
	return Plugin_Changed;
}

void OnThink(int client)
{
	if(HasScene("everyone wet") || (HasScene("water") && client == Who[8]))
	{
		SetEntProp(client, Prop_Send, "m_nWaterLevel", 3);
		SetEntPropFloat(client, Prop_Data, "m_AirFinished", GetGameTime() + 10.0);	// They don't drown by themselves
	}
}

// The speed they are about to move with. Hooked after the ability, so this comes after what it does. Later the game sets the usual one
// again, because the test changes how deep they are in the water
void OnMoved(int client)
{
	int i = Find(client);
	if(!Record || i < 0 || i >= PEOPLE)
		return;
	
	char now[48];
	FormatEx(now, sizeof(now), "speed %.0f", GetEntPropFloat(client, Prop_Send, "m_flMaxspeed"));
	for(int k; k < FACTS; k++)
	{
		if(!StrContains(Before[i][k], "speed ") && !StrEqual(Before[i][k], now))
			See(i, "speed");
	}
}

// The game sets this again in each think
void OnThinkPost(int client)
{
	if(!HasScene("everyone wet") && !HasScene("water") && GetEntProp(client, Prop_Send, "m_nWaterLevel") == 3)
		See(Find(client), "water");
}

public void FF2R_OnAbility(int client, const char[] ability, AbilityData cfg)
{
	if(!Record || client != Who[0] || StrContains(ability, "special_effect"))
		return;
	
	BossData boss = FF2R_GetBossData(client);
	char key[64];
	FormatEx(key, sizeof(key), "slot %d", cfg.GetInt("slot"));
	int target = boss ? GetClientOfUserId(boss.GetInt("target userid")) : 0;
	if((Done & Do_Hit) || (HasScene("trigger") && (Done & Do_Die)))	// It is about whose turn it is, and this doesn't set the target
		target = Turn >= 0 && Turn < PEOPLE ? Who[Turn] : 0;
	
	See(target ? Find(target) : LOOK, key);
}

public void OnGameFrame()
{
	if(++Frames < 200)
		return;
	
	if(Record)
		Watch();
	
	if(GetGameTime() < Until)
		return;
	
	switch(Phase)
	{
		case Phase_Bots:
		{
			ServerCommand("mp_waitingforplayers_cancel 1");
			FindConVar("tf_sentrygun_notarget").SetBool(true);	// A cheat, which is only for bots here
			// These change the keys of players, so they have to come after the keys of these tests
			static const char Later[][] = { "control", "attack", "movement", "power" };
			for(int i; i < sizeof(Later); i++)
			{
				ServerCommand("sm plugins reload ff2r_%s_abilities", Later[i]);
			}
			for(int i; i < PEOPLE * 2; i++)
			{
				ServerCommand("bot -team %s -class soldier", i % 2 ? "red" : "blue");
			}
			Until = GetGameTime() + 4.0;
			Phase = Phase_Round;
		}
		case Phase_Round:
		{
			if(GameRules_GetRoundState() != RoundState_Stalemate)
				return;
			
			int boss, count;
			for(int client = 1; client <= MaxClients; client++)
			{
				if(!IsClientInGame(client) || IsClientSourceTV(client))
					continue;
				
				count++;
				if(FF2R_GetBossData(client) && !boss)
					boss = client;
			}
			if(count < PEOPLE * 2 - 1 || !boss)
				return;
			
			Who[0] = boss;
			int at = 1;
			for(int client = 1; client <= MaxClients; client++)
			{
				if(client == boss || !IsClientInGame(client) || IsClientSourceTV(client))
					continue;
				
				if(at < PEOPLE)
					Who[at] = client;
				else if(at < PEOPLE * 2)
					Spare[at - PEOPLE] = client;
				
				at++;
			}
			
			// The round has to go on, and nobody captures anything
			int entity = -1;
			while((entity = FindEntityByClassname(entity, "trigger_capture_area")) != -1)
			{
				RemoveEntity(entity);
			}
			Until = GetGameTime() + 0.5;
			Phase = Phase_Prepare;
		}
		case Phase_Prepare:
		{
			if(GameRules_GetRoundState() != RoundState_Stalemate)
			{
				Phase = Phase_Round;
				return;
			}
			if(++Case >= Cases.Length)
			{
				Say("DONE effects");
				Phase = Phase_Done;
				ServerCommand("quit");
				return;
			}
			Prepare();
			Used = 0;
			Until = GetGameTime() + (HasScene("slow") ? 8.0 : 0.4);
			Phase = Phase_Place;
		}
		case Phase_Again:
		{
			for(int i = 1; i < PEOPLE - 1; i++)
			{
				if(i != PEOPLE - 1 && FF2R_GetBossData(Who[i]))
					FF2R_CreateBoss(Who[i], null);
				
				SetTeam(Who[i], i < 4 ? GetClientTeam(Who[0]) : 5 - GetClientTeam(Who[0]));
				TF2_RespawnPlayer(Who[i]);
			}
			KillSpares(GetClientTeam(Who[0]));
			Until = GetGameTime() + 0.3;
			Phase = Phase_Place;
		}
		case Phase_Place:
		{
			Place();
			if(HasScene("build") && (!Used || HasScene("swap")))
				Build();
			
			Until = GetGameTime() + 0.25;
			Phase = Phase_Use;
		}
		case Phase_Use:
		{
			Use();
		}
		case Phase_Watch:
		{
			Record = false;
			for(int i; i <= PEOPLE; i++)
			{
				char text[1900];
				StringMapSnapshot snap = Seen[i].Snapshot();
				for(int k; k < snap.Length; k++)
				{
					char key[96];
					float at;
					snap.GetKey(k, key, sizeof(key));
					Seen[i].GetValue(key, at);
					if(strlen(text) > 1700)	// Go on in another line, or the last ones are lost
					{
						Say("SEEN %d %s %s", Number, Names[i], text[1]);
						text[0] = 0;
					}
					Format(text, sizeof(text), "%s|%s@%.2f", text, key, at);
				}
				delete snap;
				if(text[0])
					Say("SEEN %d %s %s", Number, Names[i], text[1]);
			}
			Say("END %d", Number);
			Phase = Phase_Prepare;
		}
	}
}

bool HasScene(const char[] name)
{
	return StrContains(Scene, name) != -1;
}

int FindBoss(const char[] name)
{
	int amount = FF2R_GetSpecialCount();
	for(int i; i < amount; i++)
	{
		char buffer[64];
		BossData cfg = FF2R_GetSpecialData(i);
		if(cfg && cfg.GetString("name", buffer, sizeof(buffer)) && StrEqual(buffer, name))
			return i;
	}
	return -1;
}

void Prepare()
{
	char line[256], parts[5][64];
	Cases.GetString(Case, line, sizeof(line));
	ExplodeString(line, "\t", parts, sizeof(parts), sizeof(parts[]));
	Number = StringToInt(parts[0]);
	strcopy(BossName, sizeof(BossName), parts[1]);
	Slot = StringToInt(parts[2]);
	strcopy(Scene, sizeof(Scene), parts[3]);
	Done = StringToInt(parts[4]);
	
	ClearUp();
	if(HasScene("packs"))	// Those of the map
	{
		int entity = -1;
		while((entity = FindEntityByClassname(entity, "item_*")) != -1)
		{
			RemoveEntity(entity);
		}
	}
	int team = GetClientTeam(Who[0]) == 2 ? 2 : 3;
	int special = FindBoss(BossName);
	if(special == -1)
		Say("FAIL %d no boss %s", Number, BossName);
	
	FF2R_CreateBoss(Who[0], null);
	for(int i = 1; i < PEOPLE; i++)
	{
		if(FF2R_GetBossData(Who[i]))
			FF2R_CreateBoss(Who[i], null);
		
		FF2R_SetClientMinion(Who[i], i == 2);
		SetTeam(Who[i], i < 4 ? team : 5 - team);
		TF2_SetPlayerClass(Who[i], Classes[i], _, true);
		TF2_RespawnPlayer(Who[i]);
		FF2R_SetClientMinion(Who[i], i == 2);
	}
	KillSpares(team);
	
	SetTeam(Who[0], team);
	FF2R_CreateBoss(Who[0], FF2R_GetSpecialData(special), team);
	TF2_RespawnPlayer(Who[0]);	// Ends what was still going on, such as a taunt
	
	FF2R_CreateBoss(Who[11], FF2R_GetSpecialData(FindBoss("Other")), 5 - team);
	if(!IsPlayerAlive(Who[11]))
		TF2_RespawnPlayer(Who[11]);
	
	if(HasScene("bosses"))
	{
		static const int More[] = { 3, 5, 8 };
		for(int i; i < sizeof(More); i++)
		{
			FF2R_CreateBoss(Who[More[i]], FF2R_GetSpecialData(FindBoss("Other")), More[i] == 3 ? team : 5 - team);
		}
	}
}

// The dead players who can come back are dead again
void KillSpares(int team)
{
	for(int i; i < PEOPLE; i++)
	{
		SpareSeen[i] = false;
		if(!Spare[i])
			continue;
		
		if(FF2R_GetBossData(Spare[i]))
			FF2R_CreateBoss(Spare[i], null);
		
		FF2R_SetClientMinion(Spare[i], false);
		if(IsPlayerAlive(Spare[i]))
			ForcePlayerSuicide(Spare[i]);
		
		ChangeClientTeam(Spare[i], team);
	}
}

void SetTeam(int client, int team)
{
	if(GetClientTeam(client) == team)
		return;
	
	SetEntProp(client, Prop_Send, "m_lifeState", 2);
	ChangeClientTeam(client, team);
	SetEntProp(client, Prop_Send, "m_lifeState", 0);
}

// What the case before this left
void ClearUp()
{
	static const char Left[][] = { "obj_*", "tf_projectile_*", "tf_ragdoll", "tf_pumpkin_bomb", "prop_physics*", "tf_dropped_weapon", "tf_ammo_pack", "eyeball_boss", "item_healthkit_*", "tf_zombie", "entity_revive_marker", "halloween_souls_pack" };
	for(int i; i < sizeof(Left); i++)
	{
		int entity = -1;
		while((entity = FindEntityByClassname(entity, Left[i])) != -1)
		{
			if(entity > MaxClients && (!HasEntProp(entity, Prop_Data, "m_iHammerID") || !GetEntProp(entity, Prop_Data, "m_iHammerID")))
				RemoveEntity(entity);
		}
	}
}

void Place()
{
	for(int i; i < PEOPLE; i++)
	{
		PlaceOne(i);
	}
}

void PlaceOne(int i)
{
	int client = Who[i];
	float pos[3], ang[3];
	int place = i;
	if(HasScene("swap") && !Used && !Record && Phase != Phase_Watch)	// Others are close the first time
		place = i == 4 ? 10 : i == 10 ? 4 : i == 7 ? 9 : i == 9 ? 7 : i;
	
	GetPlace(place, pos);
	pos[2] = 0.5;
	if((i == 10 || i == 1) && HasScene("air"))
		pos[2] = 130.0;
	
	if(HasScene("fall"))
		pos[2] += 60.0;
	
	if(!i)
	{
		float look[3], eyes[3];
		GetPlace(LOOK, look);
		eyes = pos;
		eyes[2] += GetEntPropFloat(client, Prop_Send, "m_vecViewOffset[2]");
		SubtractVectors(look, eyes, look);
		GetVectorAngles(look, ang);
		if(ang[0] > 180.0)
			ang[0] -= 360.0;
	}
	else if(i == 4 || i == 7 || i == 3)	// These look at the boss
	{
		float to[3];
		SubtractVectors(Middle, pos, to);
		GetVectorAngles(to, ang);
		ang[0] = 0.0;
	}
	else
	{
		float to[3];
		SubtractVectors(pos, Middle, to);
		GetVectorAngles(to, ang);
		ang[0] = 0.0;
	}
	
	// Somebody who stands there already stays on the ground
	float now[3];
	GetClientAbsOrigin(client, now);
	if(pos[2] > 50.0 || GetVectorDistance(now, pos) > 1.5)
		TeleportEntity(client, pos, ang, {0.0, 0.0, 0.0});
	else
		TeleportEntity(client, NULL_VECTOR, ang, {0.0, 0.0, 0.0});
	
	Start[i] = pos;
	StartAng[i] = ang;
	if(pos[2] > 50.0)
	{
		SetEntityFlags(client, GetEntityFlags(client) & ~FL_ONGROUND);
		SetEntityGravity(client, HasScene("hover") ? 0.01 : 1.0);
		SetEntPropEnt(client, Prop_Send, "m_hGroundEntity", -1);
	}
	else	// Also in the first frame
	{
		SetEntityFlags(client, GetEntityFlags(client)|FL_ONGROUND);
		SetEntPropEnt(client, Prop_Send, "m_hGroundEntity", 0);
	}
	
	int weapon = GetPlayerWeaponSlot(client, Slots[i]);
	if(weapon != -1)
		SetEntPropEnt(client, Prop_Send, "m_hActiveWeapon", weapon);
	
	if((Done & Do_Walk) || HasScene("through"))
		SetEntProp(client, Prop_Send, "m_CollisionGroup", 2);
	
	if(HasScene("empty"))
	{
		for(int slot; slot < 2; slot++)
		{
			weapon = GetPlayerWeaponSlot(client, slot);
			if(weapon == -1)
				continue;
			
			if(GetEntProp(weapon, Prop_Send, "m_iClip1") > 0)
				SetEntProp(weapon, Prop_Send, "m_iClip1", 1);
			
			if(HasEntProp(weapon, Prop_Send, "m_flChargeLevel"))
				SetEntPropFloat(weapon, Prop_Send, "m_flChargeLevel", 0.1);
		}
		for(int type = 1; type < 3; type++)
		{
			SetEntProp(client, Prop_Data, "m_iAmmo", 5, _, type);
		}
		SetEntPropFloat(client, Prop_Send, "m_flCloakMeter", 10.0);
		SetEntPropFloat(client, Prop_Send, "m_flChargeMeter", 10.0);
	}
	
	SetEntityHealth(client, RoundToNearest(float(GetMost(client)) * Healths[i]));
}

int GetMost(int client)
{
	return GetEntProp(GetPlayerResourceEntity(), Prop_Send, "m_iMaxHealth", _, client);
}

void Use()
{
	// Used once before, for "cooldown" and for what an ability remembers
	if((HasScene("twice") || HasScene("swap")) && !Used)
	{
		Place();
		NoSolids();
		Used++;
		
		BossData boss = FF2R_GetBossData(Who[0]);
		boss.SetInt("target userid", GetClientUserId(Who[6]));
		FF2R_DoBossSlot(Who[0], Slot, Slot);
		Until = GetGameTime() + 3.0;
		Phase = Phase_Again;
		return;
	}
	
	Place();
	NoSolids();
	if(HasScene("damage"))
	{
		for(int i = 4; i < PEOPLE; i++)
		{
			SDKHooks_TakeDamage(Who[0], Who[i], Who[i], float(100 + ((i * 5) % 8) * 100), DMG_GENERIC|DMG_PREVENT_PHYSICS_FORCE);
		}
		Place();
	}
	if(HasScene("marked") || HasScene("steal"))
	{
		for(int i; i < PEOPLE; i++)
		{
			if(HasScene("steal"))
				TF2_AddCondition(Who[i], TFCond_Buffed, 20.0);
			
			if(HasScene("marked") && (i == 1 || i == 5 || i == 8))
				TF2_AddCondition(Who[i], TFCond_MarkedForDeath, 20.0);
		}
	}
	if(HasScene("before"))
	{
		FF2R_DoBossSlot(Who[0], 950, 950);
		Place();	// With the same weapon in their hands
	}
	
	BossData boss = FF2R_GetBossData(Who[0]);
	boss.SetInt("target userid", GetClientUserId(Who[6]));
	
	for(int i; i < PEOPLE; i++)
	{
		int client = Who[i];
		float eyes[3];
		GetClientEyePosition(client, eyes);
		int damage, things, thing = Things[i] ? EntRefToEntIndex(Things[i]) : -1;
		float tall;
		if(thing != -1)
		{
			things = GetEntProp(thing, Prop_Data, "m_iHealth");
			GetEntPropVector(thing, Prop_Send, "m_vecMaxs", eyes);
			tall = eyes[2];
			GetClientEyePosition(client, eyes);
		}
		FF2R_GetClientScore(client, damage);
		Say("FACT %d %s %.1f %.1f %.1f %.1f %d %d %d %d %d %d %d %d %d %.1f", Number, Names[i], Start[i][0], Start[i][1], Start[i][2], eyes[2], GetClientHealth(client), GetMost(client), damage, TF2_GetPlayerClass(client), IsPlayerAlive(client), GetClientTeam(client) == GetClientTeam(Who[0]), FF2R_GetBossData(client) != null, FF2R_GetClientMinion(client), things, tall);
		Shots[i] = 0;
		LastHealth[i] = GetClientHealth(client);
		GetClientAbsOrigin(client, LastPos[i]);
		Take(i, Before[i]);
	}
	for(int i; i <= PEOPLE; i++)
	{
		Seen[i].Clear();
	}
	
	UsedAt = GetGameTime();
	Record = true;
	Used = 0;
	Given = false;
	Attacked = 0;
	Turn = -1;
	TurnPart = 0;
	Waiting = 0;
	NextAttack = GetNextAttack();
	if(Slot)
		FF2R_DoBossSlot(Who[0], Slot, Slot);
	
	for(int i; i < PEOPLE; i++)
	{
		SDKUnhook(Who[i], SDKHook_PreThinkPost, OnMoved);
		SDKHook(Who[i], SDKHook_PreThinkPost, OnMoved);
	}
	
	Until = UsedAt + (HasScene("longer") ? 15.5 : HasScene("long") ? 9.0 : (Done & Do_Uber) ? 4.5 : 2.5);
	Phase = Phase_Watch;
}

// A sentry gun, Dispenser or ammo pack at everyone, with the health of who it belongs to
void Build()
{
	bool packs = HasScene("packs"), sentry = !packs && !HasScene("dispensers");
	for(int i; i < PEOPLE; i++)
	{
		int old = Things[i] ? EntRefToEntIndex(Things[i]) : -1;
		if(old != -1)
			RemoveEntity(old);
		
		int entity = CreateEntityByName(packs ? "item_ammopack_small" : sentry ? "obj_sentrygun" : "obj_dispenser");
		float pos[3];
		pos = Start[i];
		if(packs || sentry)
			pos[2] += 280.0;	// Nothing of the boss's view or of the area ends at a sentry gun there
		
		int team = GetClientTeam(Who[i]);
		if(!packs)
		{
			SetEntProp(entity, Prop_Data, "m_spawnflags", 4);
			SetEntProp(entity, Prop_Send, "m_bBuilding", 0);
			SetEntProp(entity, Prop_Send, "m_iTeamNum", team);
		}
		DispatchSpawn(entity);
		if(!packs)
		{
			SetVariantInt(team);
			AcceptEntityInput(entity, "SetTeam");
			ActivateEntity(entity);
			SetEntPropEnt(entity, Prop_Send, "m_hBuilder", Who[i]);
			int level = HasScene("low") ? 1 : 3;
			SetEntProp(entity, Prop_Send, "m_iUpgradeLevel", level);
			SetEntProp(entity, Prop_Send, "m_iHighestUpgradeLevel", level);
			SetEntProp(entity, Prop_Data, "m_iMaxHealth", 100);
			SetEntProp(entity, Prop_Data, "m_iHealth", RoundToNearest(Healths[i] * 100.0));
			if(sentry)
				SetEntProp(entity, Prop_Send, "m_iAmmoShells", 0);	// It doesn't shoot
		}
		TeleportEntity(entity, pos, NULL_VECTOR, NULL_VECTOR);
		Things[i] = EntIndexToEntRef(entity);
	}
	NoSolids();
}

// Not in the way of the boss's view. A sentry gun becomes solid again when it is ready
void NoSolids()
{
	for(int i; i < PEOPLE; i++)
	{
		int entity = Things[i] ? EntRefToEntIndex(Things[i]) : -1;
		if(entity != -1)
			SetEntProp(entity, Prop_Send, "m_usSolidFlags", GetEntProp(entity, Prop_Send, "m_usSolidFlags")|4);
	}
}

float GetNextAttack()
{
	int weapon = GetEntPropEnt(Who[0], Prop_Send, "m_hActiveWeapon");
	return weapon == -1 ? 0.0 : GetEntPropFloat(weapon, Prop_Send, "m_flNextPrimaryAttack");
}

void Take(int i, char now[FACTS][48])
{
	int client = Who[i], at;
	FormatEx(now[at++], 48, "team %d", GetClientTeam(client));
	FormatEx(now[at++], 48, "alive %d", IsPlayerAlive(client));
	FormatEx(now[at++], 48, "class %d", TF2_GetPlayerClass(client));
	FormatEx(now[at++], 48, "model %d", GetEntProp(client, Prop_Send, "m_nModelIndex"));
	GetEntPropString(client, Prop_Send, "m_iszCustomModel", now[at], 30);
	Format(now[at], 48, "custom %s", now[at]);
	at++;
	FormatEx(now[at++], 48, "movetype %d", GetEntityMoveType(client));
	FormatEx(now[at++], 48, "frozen %d", (GetEntityFlags(client) & (FL_FROZEN|FL_ATCONTROLS)) != 0);
	FormatEx(now[at++], 48, "speed %.0f", GetEntPropFloat(client, Prop_Send, "m_flMaxspeed"));
	FormatEx(now[at++], 48, "gravity %.2f", GetEntityGravity(client));
	FormatEx(now[at++], 48, "size %.2f", GetEntPropFloat(client, Prop_Send, "m_flModelScale"));
	FormatEx(now[at++], 48, "color %x %d", GetEntProp(client, Prop_Send, "m_clrRender"), GetEntProp(client, Prop_Send, "m_nRenderMode"));
	FormatEx(now[at++], 48, "glow %d", GetEntProp(client, Prop_Send, "m_bGlowEnabled"));
	FormatEx(now[at++], 48, "skin %d %d", GetEntProp(client, Prop_Send, "m_nForcedSkin"), GetEntProp(client, Prop_Send, "m_bForcedSkin"));
	GetEntPropString(client, Prop_Send, "m_szScriptOverlayMaterial", now[at], 34);
	Format(now[at], 48, "overlay %s", now[at]);
	at++;
	FormatEx(now[at++], 48, "fov %d", GetEntProp(client, Prop_Send, "m_iFOV"));
	FormatEx(now[at++], 48, "step %.0f", GetEntPropFloat(client, Prop_Data, "m_flStepSize"));
	FormatEx(now[at++], 48, "aiment %d", GetEntPropEnt(client, Prop_Data, "m_hMoveParent") > 0);
	
	float ang[3], punch[3];
	GetClientEyeAngles(client, ang);
	FormatEx(now[at++], 48, "view %d", FloatAbs(ang[0] - StartAng[i][0]) + FloatAbs(ang[2]) + (1.0 - Cosine(DegToRad(ang[1] - StartAng[i][1]))) * 300.0 > 4.0);
	GetEntPropVector(client, Prop_Send, "m_vecPunchAngle", punch);
	FormatEx(now[at++], 48, "punch %d", GetVectorLength(punch) > 5.0);
	
	float pos[3], speed[3];
	GetClientAbsOrigin(client, pos);
	FormatEx(now[at++], 48, "lifted %d", pos[2] > Start[i][2] + 12.0);
	pos[2] = Start[i][2];
	FormatEx(now[at++], 48, "moved %d", GetVectorDistance(pos, Start[i]) > 25.0);
	GetEntPropVector(client, Prop_Data, "m_vecAbsVelocity", speed);
	FormatEx(now[at++], 48, "fast %d", GetVectorLength(speed) > 260.0 && speed[2] > -260.0);
	FormatEx(now[at++], 48, "falling %d", speed[2] < -700.0);
	
	int active = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
	char weapons[48];
	int clip, color, attributes;
	for(int slot; slot < 6; slot++)
	{
		int weapon = GetPlayerWeaponSlot(client, slot);
		Format(weapons, sizeof(weapons), "%s %d", weapons, weapon == -1 ? -1 : GetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex"));
		if(weapon != -1)
		{
			clip = clip * 31 + GetEntProp(weapon, Prop_Send, "m_iClip1");
			color = color * 31 + GetEntProp(weapon, Prop_Send, "m_clrRender");
			attributes += GetEntProp(weapon, Prop_Send, "m_nRenderMode");
		}
	}
	FormatEx(now[at++], 48, "weapons%s", weapons);
	FormatEx(now[at++], 48, "active %d", active == -1 ? -1 : GetEntProp(active, Prop_Send, "m_iItemDefinitionIndex"));
	int ammo = clip;
	for(int type = 1; type < 32; type++)
	{
		ammo = ammo * 7 + GetEntProp(client, Prop_Data, "m_iAmmo", _, type);
	}
	FormatEx(now[at++], 48, "ammo %d", ammo);
	FormatEx(now[at++], 48, "boss %d", FF2R_GetBossData(client) != null);
	FormatEx(now[at++], 48, "most %d", GetMost(client));
	FormatEx(now[at++], 48, "arms %x %d", color, attributes);
	
	char meters[48];
	FormatEx(meters, sizeof(meters), "meters %d %d %d %d", GetEntPropFloat(client, Prop_Send, "m_flHypeMeter") > 30.0, GetEntPropFloat(client, Prop_Send, "m_flCloakMeter") > 30.0, GetEntPropFloat(client, Prop_Send, "m_flChargeMeter") > 30.0, GetEntPropFloat(client, Prop_Send, "m_flRageMeter") > 30.0);	// They also change by themselves
	int gun = GetPlayerWeaponSlot(client, 1);
	if(gun != -1 && HasEntProp(gun, Prop_Send, "m_flChargeLevel"))
		Format(meters, sizeof(meters), "%s %d", meters, GetEntPropFloat(gun, Prop_Send, "m_flChargeLevel") > 0.3);
	
	strcopy(now[at++], 48, meters);
	
	if(HasScene("build"))
	{
		char text[48] = "things gone";
		int entity = EntRefToEntIndex(Things[i]);
		if(entity != -1)
		{
			int red, green, blue, alpha;
			GetEntityRenderColor(entity, red, green, blue, alpha);
			if(HasScene("packs"))
				FormatEx(text, sizeof(text), "things %d", red + green + blue);
			else
				FormatEx(text, sizeof(text), "things %d %d %d %d", red + green + blue, GetEntProp(entity, Prop_Send, "m_bDisabled"), GetEntProp(entity, Prop_Send, "m_iUpgradeLevel"), GetEntProp(entity, Prop_Send, "m_iTeamNum"));
		}
		strcopy(now[at++], 48, text);
	}
	while(at < FACTS)
	{
		now[at++][0] = '\0';
	}
}

void Watch()
{
	float time = GetGameTime() - UsedAt;
	NoSolids();
	for(int i; i < PEOPLE; i++)
	{
		int client = Who[i];
		if(!IsClientInGame(client))
			continue;
		
		char now[FACTS][48];
		Take(i, now);
		for(int k; k < FACTS; k++)
		{
			if(!StrEqual(now[k], Before[i][k]))
			{
				char key[48];
				if(SplitString(now[k], " ", key, sizeof(key)) != -1)
					See(i, key);
			}
		}
		
		for(int cond; cond < 130; cond++)
		{
			if(TF2_IsPlayerInCondition(client, view_as<TFCond>(cond)))
			{
				if((cond != 30 || !HasScene("marked")) && (cond != 16 || !HasScene("steal")))
					See(i, "condition %d", cond);
			}
			else if(cond == 16 && i && HasScene("steal"))
				See(i, "lost condition");
		}
		
		float pos[3], speed[3];
		GetClientAbsOrigin(client, pos);
		if(time > 0.03 && GetVectorDistance(pos, LastPos[i]) > 18.0)
			See(i, "jumped");
		LastPos[i] = pos;
		float walks = Start[i][2] > 50.0 ? 1.1 : 0.4;	// First they fall
		if((Done & Do_Walk) && time > walks && time < walks + 0.2)
		{
			float dir[3];
			GetAngleVectors(StartAng[i], dir, NULL_VECTOR, NULL_VECTOR);
			GetEntPropVector(client, Prop_Data, "m_vecAbsVelocity", speed);
			if(speed[0] * dir[0] + speed[1] * dir[1] < 60.0)
				See(i, "walks wrong");
		}
		if(i && HasCopied(i))
			See(i, "copied");
		
		int health = GetClientHealth(client);
		if(health >= LastHealth[i] + 9)
			See(i, "healed");
		if(health <= LastHealth[i] - 1)
			See(i, "less health");
		LastHealth[i] = health;
		
		int shot = Shots[i] ? EntRefToEntIndex(Shots[i]) : -1;
		if(shot != -1)
		{
			GetEntPropVector(shot, Prop_Data, "m_vecAbsVelocity", speed);
			if(GetVectorDistance(speed, ShotSpeed[i]) > 20.0)
				See(i, "shot turned");
		}
		else if(Shots[i] && time < 2.2)
			See(i, "shot gone");
	}
	
	if(HasScene("spare"))
	{
		for(int i; i < PEOPLE; i++)
		{
			if(!Spare[i] || SpareSeen[i] || !IsPlayerAlive(Spare[i]))
				continue;
			
			float pos[3];
			GetClientAbsOrigin(Spare[i], pos);
			SeeAt(pos, "arrives");
			SpareSeen[i] = true;
		}
	}
	
	if(IsPlayerAlive(Who[0]))	// Who the boss goes to or looks at
	{
		float pos[3], speed[3], ang[3];
		GetClientAbsOrigin(Who[0], pos);
		if(GetVectorDistance(pos, Start[0]) > 60.0)
			SeeAt(pos, "boss comes");
		
		GetEntPropVector(Who[0], Prop_Data, "m_vecAbsVelocity", speed);
		if(SquareRoot(speed[0] * speed[0] + speed[1] * speed[1]) > 300.0)
			SeeDirection(speed, "boss goes", true);
		
		GetClientEyeAngles(Who[0], ang);
		float next = GetNextAttack();
		if(next > NextAttack)
		{
			NextAttack = next;
			Attacked = 3;
		}
		if(Attacked && !--Attacked)	// The view is only known a moment later
		{
			GetAngleVectors(ang, speed, NULL_VECTOR, NULL_VECTOR);
			SeeDirection(speed, "boss attacks");
		}
		if(FloatAbs(ang[0] - StartAng[0][0]) + FloatAbs(ang[1] - StartAng[0][1]) > 0.5)
		{
			GetAngleVectors(ang, speed, NULL_VECTOR, NULL_VECTOR);
			SeeDirection(speed, "boss looks");
		}
	}
	
	if((Done & Do_Jar) && time > 0.4)
	{
		float pos[3];
		pos = Start[0];
		pos[2] += 300.0;
		if(!Jar)
		{
			Jar = CreateEntityByName("tf_projectile_jar");
			SetEntPropEnt(Jar, Prop_Send, "m_hThrower", Who[0]);
			TeleportEntity(Jar, pos, NULL_VECTOR, NULL_VECTOR);
			Jar = EntIndexToEntRef(Jar);
		}
		else if(time > 0.5)
		{
			if(EntRefToEntIndex(Jar) != -1)
				RemoveEntity(Jar);
			
			Jar = 0;
			Done &= ~Do_Jar;
		}
	}
	
	if(time > 0.4 && (Done & TURNS) && Turn < PEOPLE)
		TakeTurn();
	
	if(time > 0.4 && (Done & Do_Give))
	{
		Done &= ~Do_Give;
		Given = true;
		for(int i; i < PEOPLE; i++)
		{
			TF2_AddCondition(Who[i], TFCond_Buffed, 3.0);
		}
	}
	if(time > 0.6 && Given)
	{
		Given = false;
		for(int i; i < PEOPLE; i++)
		{
			if(!TF2_IsPlayerInCondition(Who[i], TFCond_Buffed))
				See(i, "stays without");
		}
	}
	if(time > 0.5 && (Done & Do_Switch))
	{
		Done &= ~Do_Switch;
		for(int i; i < PEOPLE; i++)
		{
			int weapon = GetPlayerWeaponSlot(Who[i], 2);
			char classname[36];
			if(weapon != -1 && GetEntityClassname(weapon, classname, sizeof(classname)))
				FakeClientCommand(Who[i], "use %s", classname);
			
			if(GetEntPropEnt(Who[i], Prop_Send, "m_hActiveWeapon") != weapon)
				See(i, "can't switch");
		}
	}
	if(time > 0.4 && (Done & Do_Arrow))
	{
		Done &= ~Do_Arrow;
		for(int i; i < PEOPLE; i++)
		{
			int entity = CreateEntityByName("tf_projectile_arrow");
			SetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity", Who[i]);
			SetEntProp(entity, Prop_Send, "m_iTeamNum", GetClientTeam(Who[i]));
			Shots[i] = EntIndexToEntRef(entity);
			float pos[3];
			pos = Start[i];
			pos[0] += 45.0;
			pos[2] += 300.0;
			DispatchSpawn(entity);
			TeleportEntity(entity, pos, {90.0, 0.0, 0.0}, {0.0, 0.0, -900.0});
		}
	}
	if(time > 0.7 && (Done & Do_Voice))
	{
		Done &= ~Do_Voice;
		for(int i; i < PEOPLE; i++)
		{
			FakeClientCommand(Who[i], "voicemenu 0 0");
		}
	}
	if(time > 0.3 && (Done & Do_Shoot))
	{
		Done &= ~Do_Shoot;
		for(int i; i < PEOPLE; i++)
		{
			int entity = CreateEntityByName("tf_projectile_rocket");
			SetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity", Who[i]);
			SetEntProp(entity, Prop_Send, "m_iTeamNum", GetClientTeam(Who[i]));
			Shots[i] = EntIndexToEntRef(entity);
			float pos[3], ang[3];
			pos = Start[i];
			pos[2] += 300.0;
			ShotSpeed[i] = view_as<float>({0.0, 0.0, 100.0});
			ang[0] = -90.0;
			DispatchSpawn(entity);
			TeleportEntity(entity, pos, ang, ShotSpeed[i]);
		}
	}
}

// This can be some frames later. Without waiting for it, two enemies can come in the same frame, and the first is the target then
public void TF2_OnConditionAdded(int client, TFCond condition)
{
	if(condition == TFCond_Ubercharged && client == Waiting)
		Waiting = 0;
}

// One thing in each frame, so what it starts is about this person
void TakeTurn()
{
	if(TurnPart == 0)
	{
		if(++Turn >= PEOPLE)
			return;
		
		int client = Who[Turn], other = Who[Turn > 3 ? 0 : 4];
		TurnPart = 1;
		if(!IsPlayerAlive(client) || !IsPlayerAlive(other))
			return;
		
		if(HasScene("trigger"))	// What an earlier one sets off can change it
			FF2R_GetBossData(Who[0]).SetInt("target userid", GetClientUserId(Who[6]));
		
		if(Done & Do_Hit)
			SDKHooks_TakeDamage(other, client, client, 10.0, DMG_BULLET, _, NULL_VECTOR, NULL_VECTOR, false);
		else if(Done & Do_Hurt)
			SDKHooks_TakeDamage(client, other, other, HasScene("trigger") ? 1.0 : 10.0, DMG_BULLET, _, NULL_VECTOR, NULL_VECTOR, false);
		else if(Done & Do_Blast)
		{
			Event event = CreateEvent("object_deflected", true);
			event.SetInt("userid", GetClientUserId(Who[0]));
			event.SetInt("ownerid", GetClientUserId(client));
			event.SetInt("weaponid", 0);
			event.Fire();
		}
		else if(Done & Do_Uber)
		{
			Waiting = client;
			TF2_AddCondition(client, TFCond_Ubercharged, 0.5);
		}
		else if(Turn && Turn != 11)
			SDKHooks_TakeDamage(client, other, other, 9999.0, DMG_BULLET, _, NULL_VECTOR, NULL_VECTOR, false);
		return;
	}
	
	if(++TurnPart < 4 || (Waiting && TurnPart < 20))
		return;
	
	TurnPart = 0;
	Waiting = 0;
	if((Done & Do_Die) && Turn && Turn != 11)
	{
		if(IsPlayerAlive(Who[Turn]))
			See(Turn, "survived");
		else
		{
			TF2_RespawnPlayer(Who[Turn]);
			PlaceOne(Turn);
		}
	}
}

// If the boss has the weapons of this person
bool HasCopied(int i)
{
	for(int slot; slot < 2; slot++)
	{
		int own = GetPlayerWeaponSlot(Who[0], slot), other = GetPlayerWeaponSlot(Who[i], slot);
		if(own == -1 || other == -1 || GetEntProp(own, Prop_Send, "m_iItemDefinitionIndex") != GetEntProp(other, Prop_Send, "m_iItemDefinitionIndex"))
			return false;
	}
	return true;
}
