/*
	The "targets" section of abilities, which docs/targets.md explains, and "rage_target_each"

	It needs real players, so it uses the bots of a round. They go to fixed places in the air, and back within the same frame:

	- The boss looks at enemies 1, 2 and 3, which are 100, 210 and 330 units away. Enemy 2 is the target of the boss
	- Enemy 4 is 150 units to the left, 5 is 240 behind, 7 is 180 above, and 6 is 283 in front and to the left
	- Allies a and b are 120 and 260 to the right

	In the checks, the boss is "0", and the answer is everyone in order, such as "14".
*/

#pragma semicolon 1
#pragma newdecls required

#define PEOPLE	10

// What targets_random.sp uses too isn't static

stock const char Letters[] = "01234567ab";

static const float Places[PEOPLE][3] =
{
	{ 0.0, 0.0, 0.0 },
	{ 100.0, 0.0, 0.0 },
	{ 210.0, 0.0, 0.0 },
	{ 330.0, 0.0, 0.0 },
	{ 0.0, 150.0, 0.0 },
	{ -240.0, 0.0, 0.0 },
	{ 200.0, 200.0, 0.0 },
	{ 0.0, 0.0, 180.0 },
	{ 0.0, -120.0, 0.0 },
	{ 0.0, -260.0, 0.0 }
};

int Person[PEOPLE];
float Middle[3];

// What the conditions look at. The tests only change these numbers, so nothing else happens to the players
enum struct Looks
{
	int Class;
	int Water;
	int Flags;
	int Weapon;	// Reference
	int Cond;
	int CondEx;
	
	void Save(int client)
	{
		this.Class = GetEntProp(client, Prop_Send, "m_iClass");
		this.Water = GetEntProp(client, Prop_Send, "m_nWaterLevel");
		this.Flags = GetEntityFlags(client);
		int weapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
		this.Weapon = weapon == -1 ? INVALID_ENT_REFERENCE : EntIndexToEntRef(weapon);
		this.Cond = GetEntProp(client, Prop_Send, "m_nPlayerCond");
		this.CondEx = GetEntProp(client, Prop_Send, "m_nPlayerCondEx");
	}
	
	void Restore(int client)
	{
		SetEntProp(client, Prop_Send, "m_iClass", this.Class);
		SetEntProp(client, Prop_Send, "m_nWaterLevel", this.Water);
		SetEntityFlags(client, this.Flags);
		if(IsValidEntity(this.Weapon))	// Somebody who became a boss has other weapons
			SetEntPropEnt(client, Prop_Send, "m_hActiveWeapon", EntRefToEntIndex(this.Weapon));
		SetEntProp(client, Prop_Send, "m_nPlayerCond", this.Cond);
		SetEntProp(client, Prop_Send, "m_nPlayerCondEx", this.CondEx);
	}
}

// 0 on the ground, 1 in midair and 2 in water
void SetState(int client, int state)
{
	SetEntProp(client, Prop_Send, "m_nWaterLevel", state == 2 ? 2 : 0);
	int flags = GetEntityFlags(client);
	SetEntityFlags(client, state ? flags & ~FL_ONGROUND : flags|FL_ONGROUND);
}

// Without what the game does with a condition
void SetCondition(int client, int condition, bool on)
{
	char prop[24];
	strcopy(prop, sizeof(prop), condition < 32 ? "m_nPlayerCond" : "m_nPlayerCondEx");
	int bits = GetEntProp(client, Prop_Send, prop);
	int bit = 1 << (condition % 32);
	SetEntProp(client, Prop_Send, prop, on ? bits|bit : bits & ~bit);
}

int GetMostHealth(int client)
{
	BossData boss = FF2R_GetBossData(client);
	return boss ? boss.MaxHealth : GetEntProp(GetPlayerResourceEntity(), Prop_Send, "m_iMaxHealth", _, client);
}

static char EachFound[2][32];	// Targets during slots 41 and 42, "-" without one
static int EachMove;	// Person who goes away as soon as the first slot is used
static int EachKill;	// Person who dies then
static bool EachOther;	// The slots choose another target

int FindPeople(int client)
{
	Person[0] = client;
	int team = GetClientTeam(client);
	int count = 1;
	for(int target = 1; target <= MaxClients && count < PEOPLE; target++)
	{
		if(target != client && IsClientInGame(target) && IsPlayerAlive(target) && GetClientTeam(target) != team)
			Person[count++] = target;
	}
	return count;
}

// The tests of the section, or with "each" those of "rage_target_each"
void Targets_Run(int client, bool each = false)
{
	int count = FindPeople(client);
	int team = GetClientTeam(client);
	
	Test_Begin("targets: people and room for the tests");
	Check(count == PEOPLE, "expected %d players, found %d", PEOPLE, count);
	bool room = count == PEOPLE && FindRoom();
	Check(room, "no room");
	Test_End();
	if(!room)
		return;
	
	// Different amounts, so "most damage" has one answer
	for(int i = 1; i < PEOPLE; i++)
	{
		SDKHooks_TakeDamage(client, Person[i], Person[i], 7.0 * i);
	}
	
	float pos[PEOPLE][3], ang[PEOPLE][3];
	int health[PEOPLE];
	Looks looks[PEOPLE];
	for(int i; i < PEOPLE; i++)
	{
		GetClientAbsOrigin(Person[i], pos[i]);
		GetClientEyeAngles(Person[i], ang[i]);
		health[i] = GetClientHealth(Person[i]);
		looks[i].Save(Person[i]);
	}
	
	BossData boss = FF2R_GetBossData(client);
	int marked = boss.GetInt("target userid");
	int enemies = GetClientTeam(Person[1]);
	SetEntProp(Person[8], Prop_Send, "m_iTeamNum", team);
	SetEntProp(Person[9], Prop_Send, "m_iTeamNum", team);
	
	if(each)
	{
		Test_Run("targets: for each", Targets_Each);
	}
	else
	{
		Test_Run("targets: who", Targets_Who);
		Test_Run("targets: area", Targets_Area);
		Test_Run("targets: around", Targets_Around);
		Test_Run("targets: count and order", Targets_Order);
		Test_Run("targets: conditions", Targets_Conditions);
		Test_Run("targets: chance", Targets_Chance);
		Test_Run("targets: cooldown", Targets_Cooldown);
		Test_Run("targets: several parts", Targets_Parts);
		Test_Run("targets: keeping players", Targets_Keep);
		Test_Run("targets: amounts", Targets_Amounts);
		Test_Run("targets: places", Targets_Places);
		Test_Run("targets: another boss", Targets_Bosses);
		Test_Run("targets: random combinations", Targets_Random);
		Test_Run("targets: random places", Targets_RandomPlaces);
	}
	
	SetEntProp(Person[8], Prop_Send, "m_iTeamNum", enemies);
	SetEntProp(Person[9], Prop_Send, "m_iTeamNum", enemies);
	boss.SetInt("target userid", marked);
	
	// FF2 counts the living players again when somebody becomes a boss, and now everyone is on their own team
	MakeBoss(9);
	MakeBoss(9, false);
	
	for(int i; i < PEOPLE; i++)
	{
		SetEntityHealth(Person[i], health[i]);
		looks[i].Restore(Person[i]);
		TeleportEntity(Person[i], pos[i], ang[i]);
	}
}

// A place in the air with nothing around it, above one of the players
static bool FindRoom()
{
	for(int i; i < PEOPLE; i++)
	{
		float ground[3];
		GetClientAbsOrigin(Person[i], ground);
		for(float up = 450.0; up <= 900.0; up += 50.0)
		{
			Middle = ground;
			Middle[2] += up;
			
			bool free = !TR_PointOutsideWorld(Middle);
			for(float pitch = -90.0; pitch <= 90.0 && free; pitch += 30.0)
			{
				for(float yaw; yaw < 360.0 && free; yaw += 15.0)
				{
					float ang[3], end[3];
					ang[0] = pitch;
					ang[1] = yaw;
					GetAngleVectors(ang, end, NULL_VECTOR, NULL_VECTOR);
					ScaleVector(end, 400.0);
					AddVectors(Middle, end, end);
					Handle trace = TR_TraceRayFilterEx(Middle, end, MASK_SOLID, RayType_EndPoint, TraceRay_NoPlayers);
					free = !TR_DidHit(trace) && !TR_StartSolid(trace);
					delete trace;
				}
			}
			
			if(free)
				return true;
		}
	}
	return false;
}

static void Look(float yaw, float pitch = 0.0)
{
	float ang[3];
	ang[0] = pitch;
	ang[1] = yaw;
	TeleportEntity(Person[0], NULL_VECTOR, ang);
}

static void Move(int person, const float offset[3])
{
	float pos[3];
	AddVectors(Middle, offset, pos);
	TeleportEntity(Person[person], pos, view_as<float>({0.0, 0.0, 0.0}));
}

// Everyone back to their place
static void Reset()
{
	for(int i; i < PEOPLE; i++)
	{
		Move(i, Places[i]);
	}
	FF2R_GetBossData(Person[0]).SetInt("target userid", GetClientUserId(Person[2]));
}

// "who=boss|count=2;order=random" are two parts
ConfigData Section(const char[] text)
{
	ConfigData cfg = view_as<ConfigData>(new StringMap());
	FillSection(cfg, text);
	return cfg;
}

static void FillSection(ConfigData cfg, const char[] text)
{
	ConfigData targets = cfg.SetSection("targets");
	
	char parts[4][800], settings[32][96], words[2][96];
	int amount = ExplodeString(text, "|", parts, sizeof(parts), sizeof(parts[]));
	for(int i; i < amount; i++)
	{
		char key[4];
		IntToString(i + 1, key, sizeof(key));
		ConfigData part = targets.SetSection(key);
		
		int count = ExplodeString(parts[i], ";", settings, sizeof(settings), sizeof(settings[]));
		for(int a; a < count; a++)
		{
			if(ExplodeString(settings[a], "=", words, sizeof(words), sizeof(words[])) == 2)
				part.SetString(words[0], words[1]);
		}
	}
}

static void Find(ConfigData cfg, char answer[PEOPLE + 1])
{
	int players[MAXTF2PLAYERS];
	Targets found;
	int count = GetTargets(Person[0], cfg, players, found);
	int length;
	for(int i; i < count; i++)
	{
		for(int a; a < PEOPLE && length < PEOPLE; a++)
		{
			if(Person[a] == players[i])
				answer[length++] = Letters[a];
		}
	}
	answer[length] = '\0';
}

static void Expect(const char[] text, const char[] expected)
{
	ConfigData cfg = Section(text);
	char answer[PEOPLE + 1];
	Find(cfg, answer);
	CheckString(answer, expected, "%s", text[0] ? text : "nothing filled in");
	DeleteCfg(cfg);
}

// The answer for one enemy, as the others hold something else
static void ExpectOf(int person, const char[] text, const char[] expected)
{
	ConfigData cfg = Section(text);
	char answer[PEOPLE + 1], one[2];
	Find(cfg, answer);
	if(FindCharInString(answer, Letters[person]) != -1)
		one[0] = Letters[person];
	
	char wanted[2];
	wanted[0] = expected[0];
	CheckString(one, wanted, "person %d, %s", person, text);
	DeleteCfg(cfg);
}

static void Targets_Who()
{
	Reset();
	Expect("", "1472563");
	Expect("who=enemies", "1472563");
	Expect("who=allies", "ab");
	Expect("who=boss", "0");
	Expect("who=target", "2");
	Expect("who=Boss , allies", "0ab");
	Expect("who=enemies,allies", "1a4725b63");
	Expect("who=target,boss", "02");
	Expect("who=other bosses", "");
	Expect("who=minions", "");
	Expect("who=spot", "");
	
	FF2R_SetClientMinion(Person[4], true);
	FF2R_SetClientMinion(Person[9], true);
	Expect("who=minions", "4b");
	FF2R_SetClientMinion(Person[4], false);
	FF2R_SetClientMinion(Person[9], false);
	
	FF2R_GetBossData(Person[0]).SetInt("target userid", 0);
	Expect("who=target", "");
	Expect("who=enemies;around=target", "");
}

static void Targets_Area()
{
	Reset();
	Expect("distance=200", "147");
	Expect("min distance=200", "2563");
	Expect("min distance=200;distance=250", "25");
	Expect("distance=", "1472563");
	Expect("height=50", "142563");
	Expect("angle=30", "123");
	Expect("width=60", "123");
	Expect("angle=30;distance=250", "12");
	Expect("who=boss;angle=10;width=10;visible=true", "0");
	
	// Under the ground, straight below the boss
	float ground[3];
	GetGround(ground);
	SubtractVectors(ground, Middle, ground);
	ground[2] -= 150.0;
	Move(1, ground);
	Expect("count=7", "4725631");
	Expect("visible=true", "472563");
	Look(0.0, 89.0);
	Expect("angle=10", "1");
	Expect("angle=10;visible=true", "");
}

// Solid for everything, as the air of a map can have walls for players
void GetGround(float pos[3])
{
	Handle trace = TR_TraceRayFilterEx(Middle, view_as<float>({90.0, 0.0, 0.0}), MASK_SOLID_BRUSHONLY, RayType_Infinite, TraceRay_NoPlayers);
	TR_GetEndPosition(pos, trace);
	delete trace;
}

static void Targets_Around()
{
	Reset();
	Expect("around=boss;distance=120", "1");
	Expect("around=target;distance=130", "213");
	Expect("around=allies;distance=170", "1");
	Expect("who=boss;around=enemies;distance=110", "0");
	Expect("who=boss;around=enemies;distance=90", "");
	Expect("around=nearest enemy;distance=10", "1");
	Expect("around=enemies;around distance=120;distance=115", "12");
	Expect("around=target;around distance=200", "");
	Expect("around=look;around distance=100;distance=150", "127");
	
	int found[PEOPLE];
	ConfigData cfg = Section("around=random enemy;distance=10");
	for(int i; i < 60; i++)
	{
		char answer[PEOPLE + 1];
		Find(cfg, answer);
		Check(strlen(answer) == 1, "around a random enemy: found '%s'", answer);
		found[StringToInt(answer)]++;
	}
	DeleteCfg(cfg);
	
	int different;
	for(int i = 1; i <= 7; i++)
	{
		if(found[i])
			different++;
	}
	Check(different >= 3, "around a random enemy: only %d different ones", different);
	
	Expect("forward=200;distance=60", "2");
	Expect("forward=-200;distance=60", "5");
	Expect("right=-150;distance=10", "4");
	Expect("who=allies;right=120;distance=10", "a");
	Expect("up=180;distance=10", "7");
	
	// The target looks the other way than the boss
	TeleportEntity(Person[2], NULL_VECTOR, view_as<float>({0.0, 180.0, 0.0}));
	Expect("around=target;forward=110;distance=10", "1");
	Expect("who=enemies,boss;around=target;forward=210;distance=10", "0");
}

static void Targets_Order()
{
	Reset();
	Expect("count=2", "14");
	Expect("count=0", "1472563");
	Expect("count=50%", "1472");
	Expect("count=20%", "14");
	Expect("count=100%", "1472563");
	Expect("count=2;skip=1", "47");
	Expect("skip=5", "63");
	Expect("skip=10", "");
	Expect("order=farthest;count=2", "36");
	Expect("order=farthest;distance=200", "741");
	
	Look(90.0);
	Expect("order=crosshair;count=2", "46");
	Look(0.0);
	
	for(int i = 1; i <= 7; i++)
	{
		SetEntityHealth(Person[i], 100 + i * 5);
	}
	SetEntityHealth(Person[6], 20);
	SetEntityHealth(Person[3], 180);
	Expect("order=lowest health;count=3", "612");
	Expect("order=highest health;count=3", "375");
	
	// Somebody hurt the boss earlier in the round
	int best, most;
	for(int i = 1; i <= 7; i++)
	{
		int damage;
		FF2R_GetClientScore(Person[i], damage);
		if(damage > most)
		{
			most = damage;
			best = i;
		}
	}
	Check(most > 0, "nobody did damage in this round");
	char expected[2];
	expected[0] = Letters[best];
	Expect("order=most damage;count=1", expected);
	
	ConfigData cfg = Section("order=random");
	char answer[PEOPLE + 1], first[PEOPLE + 1];
	Find(cfg, first);
	CheckInt(strlen(first), 7, "players in a random order");
	bool different;
	for(int i; i < 40; i++)
	{
		Find(cfg, answer);
		different = different || !StrEqual(answer, first);
	}
	Check(different, "a random order is always the same");
	DeleteCfg(cfg);
}

static void Targets_Conditions()
{
	Reset();
	for(int i = 1; i < PEOPLE; i++)
	{
		SetEntProp(Person[i], Prop_Send, "m_iClass", TFClass_Soldier);
	}
	SetEntProp(Person[2], Prop_Send, "m_iClass", TFClass_Medic);
	SetEntProp(Person[3], Prop_Send, "m_iClass", TFClass_Heavy);
	SetEntProp(Person[9], Prop_Send, "m_iClass", TFClass_Medic);
	Expect("class=medic", "2");
	Expect("class=Medic , heavy", "23");
	Expect("class=", "1472563");
	Expect("class=scout", "");
	Expect("who=enemies,allies;class=medic", "2b");
	Expect("class=soldier;count=2;skip=1", "47");
	
	for(int i = 1; i <= 7; i++)
	{
		int most = GetMostHealth(Person[i]);
		Check(most >= 100 && most <= 450, "max health of a player: %d", most);
		SetEntityHealth(Person[i], most);
	}
	SetEntityHealth(Person[4], 40);
	SetEntityHealth(Person[7], GetMostHealth(Person[7]) * 3 / 2);
	SetEntityHealth(Person[1], GetMostHealth(Person[1]) / 2 - 2);
	Expect("max health=40", "4");
	Expect("max health=39", "");
	Expect("min health=41", "172563");
	Expect("max health=50%", "14");
	Expect("min health=50%", "72563");
	Expect("min health=101%", "7");
	Expect("max health=100%;min health=50%", "2563");
	Expect("min health=;max health=", "1472563");
	
	int most = GetMostHealth(Person[0]);
	SetEntityHealth(Person[0], most / 4);
	Expect("who=boss;max health=30%", "0");
	Expect("who=boss;max health=20%", "");
	SetEntityHealth(Person[0], most);
	
	for(int i; i < PEOPLE; i++)
	{
		SetState(Person[i], 0);
	}
	SetState(Person[1], 1);
	SetState(Person[2], 2);
	Expect("state=air", "1");
	Expect("state=water", "2");
	Expect("state=ground", "47563");
	Expect("state=water, air", "12");
	Expect("who=boss;state=air", "");
	Expect("who=boss;state=ground", "0");
	
	// Standing on the bottom is in water, and only wet feet are not
	SetEntityFlags(Person[2], GetEntityFlags(Person[2])|FL_ONGROUND);
	SetEntProp(Person[4], Prop_Send, "m_nWaterLevel", 1);
	Expect("state=water", "2");
	Expect("state=ground", "47563");
	
	for(int i; i < PEOPLE; i++)
	{
		SetCondition(Person[i], 22, i == 1 || i == 3);
		SetCondition(Person[i], 24, i == 4);
		SetCondition(Person[i], 33, i == 3 || i == 0);
	}
	Expect("condition=22", "13");
	Expect("condition=22,24", "143");
	Expect("without=22", "47256");
	Expect("without=22, 24", "7256");
	Expect("condition=22;without=33", "1");
	Expect("who=boss;condition=33", "0");
	Expect("who=boss;without=33", "");
	
	// Everyone looks away from the boss at first, except 5 behind it
	Expect("looks at boss=true", "5");
	Expect("looks at boss=false", "147263");
	Expect("looks at boss=", "1472563");
	TeleportEntity(Person[3], NULL_VECTOR, view_as<float>({0.0, 150.0, 0.0}));
	Expect("looks at boss=true", "53");
	Expect("looks at boss=true;look angle=25", "5");
	Expect("looks at boss=false;look angle=25", "147263");
	Expect("who=boss;looks at boss=true", "0");
	Expect("who=boss;looks at boss=false", "0");
	
	// Whoever has one in both slots
	static const char Slots[][] = { "primary", "secondary", "melee" };
	int tested;
	for(int i = 1; i <= 7; i++)
	{
		for(int slot; slot < sizeof(Slots); slot++)
		{
			int weapon = GetPlayerWeaponSlot(Person[i], slot);
			if(weapon == -1)
				continue;
			
			SetEntPropEnt(Person[i], Prop_Send, "m_hActiveWeapon", weapon);
			tested++;
			char text[48];
			for(int a; a < sizeof(Slots); a++)
			{
				char expected[2];
				FormatEx(text, sizeof(text), "holding=%s", Slots[a]);
				if(a == slot)
					expected[0] = Letters[i];
				ExpectOf(i, text, expected);
			}
			FormatEx(text, sizeof(text), "holding=other, %s", Slots[slot]);
			ExpectOf(i, text, Letters[i]);
			ExpectOf(i, "holding=other", "");
		}
		SetEntPropEnt(Person[i], Prop_Send, "m_hActiveWeapon", -1);
		ExpectOf(i, "holding=primary,secondary,melee,other", "");
	}
	Check(tested > 7, "only %d weapons to hold", tested);
}

static void Targets_Chance()
{
	Reset();
	Expect("chance=100%", "1472563");
	Expect("chance=1.0", "1472563");
	Expect("chance=", "1472563");
	Expect("chance=0", "");
	
	static const char Chances[][] = { "chance=25%", "chance=0.25" };
	for(int i; i < sizeof(Chances); i++)
	{
		ConfigData cfg = Section(Chances[i]);
		char answer[PEOPLE + 1];
		int total;
		for(int turn; turn < 1000; turn++)
		{
			Find(cfg, answer);
			total += strlen(answer);
		}
		Check(total > 1500 && total < 2000, "%s: %d of 7000", Chances[i], total);
		
		// Once each time the ability starts
		for(int start; start < 20; start++)
		{
			char first[PEOPLE + 1];
			StartTargets(cfg);
			while(!first[0])
			{
				Find(cfg, first);
			}
			Find(cfg, answer);
			CheckString(answer, first, "%s: later", Chances[i]);
		}
		DeleteCfg(cfg);
	}
}

// As if everyone was chosen this much earlier
static void Earlier(ConfigData cfg, float seconds)
{
	ConfigData part = GetTargetsPart(cfg, 1);
	for(int i; i < PEOPLE; i++)
	{
		char key[24];
		FormatEx(key, sizeof(key), "chosen %d", GetClientUserId(Person[i]));
		int tick = part.GetInt(key, -1);
		if(tick != -1)
			part.SetInt(key, tick - RoundToNearest(seconds / GetTickInterval()));
	}
}

static void Targets_Cooldown()
{
	Reset();
	char answer[PEOPLE + 1];
	ConfigData cfg = Section("count=2;cooldown=5|who=allies");
	Find(cfg, answer);
	CheckString(answer, "14ab", "the first time");
	Find(cfg, answer);
	CheckString(answer, "14ab", "again within the same tick");
	Earlier(cfg, 2.0);
	Find(cfg, answer);
	CheckString(answer, "72ab", "after 2 seconds");
	Earlier(cfg, 2.0);
	Find(cfg, answer);
	CheckString(answer, "56ab", "after 4 seconds");
	Earlier(cfg, 2.0);
	Find(cfg, answer);
	CheckString(answer, "14ab", "after 6 seconds");
	DeleteCfg(cfg);
	
	// Abilities that always run keep their players
	cfg = Section("count=2;cooldown=5");
	for(int i; i < 4; i++)
	{
		ContinueTargets(cfg);
		Find(cfg, answer);
		CheckString(answer, "14", "an ability that always runs");
		Earlier(cfg, 1.0);
	}
	DeleteCfg(cfg);
}

static void Targets_Parts()
{
	Reset();
	Expect("who=target|who=enemies;count=3", "2147");
	Expect("count=3|who=enemies;distance=200", "147");
	Expect("who=boss|who=allies;count=1|angle=30;order=farthest", "0a321");
	
	ConfigData cfg = Section("who=target|distance=220");
	int players[MAXTF2PLAYERS];
	Targets found;
	CheckInt(GetTargets(Person[0], cfg, players, found), 4, "players of two parts");
	CheckInt(found.Part[Person[2]], 1, "part of somebody who is in both");
	CheckInt(found.Part[Person[1]], 2, "part of somebody who is in the second");
	CheckInt(found.Part[Person[3]], 0, "part of somebody who is in none");
	CheckFloat(found.Away[Person[2]], 210.0, "distance to the spot");
	
	// The older settings don't count, and abilities get everyone as one group
	cfg.SetString("allies", "true");
	cfg.SetString("distance", "1.0");
	cfg.SetString("where", "boss");
	int groups;
	for(int group; group < Group_MAX; group++)
	{
		if(IsChosen(cfg, group, Group_Boss))
			groups++;
	}
	CheckInt(groups, 1, "groups of an ability with \"targets\"");
	Check(IsChosen(cfg, Group_Listed, Group_Boss), "\"targets\" is not the group");
	CheckInt(GetGroup(Person[0], Group_Listed, cfg, players), 4, "players of the group");
	DeleteCfg(cfg);
	
	// Not without a part
	cfg = view_as<ConfigData>(new StringMap());
	Check(!IsChosen(cfg, Group_Listed, Group_Enemies), "the group without \"targets\"");
	cfg.SetSection("targets");
	Check(!IsChosen(cfg, Group_Listed, Group_Enemies), "the group with an empty section");
	Check(IsChosen(cfg, Group_Enemies, Group_Enemies), "the usual group with an empty section");
	DeleteCfg(cfg);
}

static void Targets_Keep()
{
	Reset();
	char answer[PEOPLE + 1], first[PEOPLE + 1];
	
	// Choices at random are made once each time the ability starts
	static const char Random[][] = { "order=random;count=2", "around=random enemy;distance=10" };
	for(int i; i < sizeof(Random); i++)
	{
		ConfigData cfg = Section(Random[i]);
		char before[PEOPLE + 1];
		bool different;
		for(int start; start < 20; start++)
		{
			StartTargets(cfg);
			Find(cfg, first);
			Check(first[0] != '\0', "%s: nobody at the start", Random[i]);
			for(int a; a < 5; a++)
			{
				Find(cfg, answer);
				CheckString(answer, first, "%s: later", Random[i]);
			}
			ContinueTargets(cfg);
			Find(cfg, answer);
			CheckString(answer, first, "%s: after going on", Random[i]);
			
			different = different || (start && !StrEqual(first, before));
			before = first;
		}
		Check(different, "%s: the same at every start", Random[i]);
		DeleteCfg(cfg);
	}
	
	ConfigData cfg = Section("count=1;keep=true|who=allies;count=1");
	StartTargets(cfg);
	Find(cfg, answer);
	CheckString(answer, "1a", "the first time");
	
	Move(1, view_as<float>({350.0, 0.0, 0.0}));
	Move(8, view_as<float>({0.0, -350.0, 0.0}));
	Find(cfg, answer);
	CheckString(answer, "1b", "only the first part keeps its player");
	ContinueTargets(cfg);
	Find(cfg, answer);
	CheckString(answer, "1b", "going on while somebody is left");
	
	// Nobody has this number
	GetTargetsPart(cfg, 1).SetString("kept", "999999");
	Find(cfg, answer);
	CheckString(answer, "b", "the kept player left");
	ContinueTargets(cfg);
	Find(cfg, answer);
	CheckString(answer, "4b", "going on when nobody is left");
	DeleteCfg(cfg);
}

static void Targets_Amounts()
{
	Reset();
	ConfigData cfg = Section("who=target;amount=5|count=1;amount=7.5");
	Check(HasAmount(cfg, Group_Listed), "an amount with \"targets\"");
	Check(!HasAmount(cfg, Group_Enemies), "an amount for another group with \"targets\"");
	
	int players[MAXTF2PLAYERS];
	Targets found;
	char buffer[16];
	CheckInt(GetAmountGroup(Person[0], Group_Listed, cfg, players, found), 2, "players");
	GetAmount(cfg, Group_Listed, Person[2], found, buffer, sizeof(buffer));
	CheckString(buffer, "5", "amount of the first part");
	GetAmount(cfg, Group_Listed, Person[1], found, buffer, sizeof(buffer));
	CheckString(buffer, "7.5", "amount of the second part");
	DeleteCfg(cfg);
	
	cfg = view_as<ConfigData>(new StringMap());
	cfg.SetString("allies", "3");
	Check(!HasAmount(cfg, Group_Listed), "an amount without \"targets\"");
	Check(HasAmount(cfg, Group_Allies), "an amount of a group");
	Check(!HasAmount(cfg, Group_Enemies), "an amount that was left out");
	CheckInt(GetAmountGroup(Person[0], Group_Allies, cfg, players, found), 2, "allies");
	GetAmount(cfg, Group_Allies, Person[8], found, buffer, sizeof(buffer));
	CheckString(buffer, "3", "amount of the allies");
	DeleteCfg(cfg);
}

static void CheckPlace(Spot place, const float offset[3], const char[] text)
{
	float pos[3];
	AddVectors(Middle, offset, pos);
	Check(GetVectorDistance(pos, place.Pos) < 1.0, "%s: %.0f units off", text, GetVectorDistance(pos, place.Pos));
}

// Makes somebody a second boss, or a normal player again
void MakeBoss(int person, bool create = true)
{
	if(!create)
	{
		FF2R_CreateBoss(Person[person], null);
		return;
	}
	
	ConfigMap cfg = view_as<ConfigMap>(new StringMap());
	cfg.Set("name", "Other Boss");
	cfg.Set("class", "heavy");
	cfg.Set("fversion", "2");
	FF2R_CreateBoss(Person[person], cfg, GetClientTeam(Person[person]));
	DeleteCfg(cfg);
}

static void Targets_Bosses()
{
	// On the other team
	MakeBoss(5);
	Reset();
	Check(IsPlayerAlive(Person[5]) && FF2R_GetBossData(Person[5]), "the other boss");
	Expect("who=other bosses", "5");
	Expect("who=boss,other bosses", "05");
	Expect("who=enemies", "1472563");
	Expect("who=other bosses;distance=200", "");
	Expect("who=target,other bosses", "25");
	
	// And one on the same team
	MakeBoss(9);
	Reset();
	Check(IsPlayerAlive(Person[9]) && FF2R_GetBossData(Person[9]), "the boss on the same team");
	Expect("who=other bosses", "5b");
	Expect("who=allies", "ab");
	Expect("who=other bosses;count=1;order=farthest", "b");
	
	MakeBoss(5, false);
	Reset();
	Expect("who=other bosses", "b");
	MakeBoss(9, false);
	Reset();
	Expect("who=other bosses", "");
}

static void Targets_Places()
{
	Reset();
	float eyes[3], offset[3];
	GetClientEyePosition(Person[0], eyes);
	SubtractVectors(eyes, Middle, offset);
	
	Spot place;
	ConfigData cfg = Section("who=spot;around=look;around distance=300");
	ArrayList places = GetPlaces(Person[0], cfg);
	CheckInt(places.Length, 1, "where the boss looks");
	places.GetArray(0, place);
	offset[0] = 300.0;
	CheckPlace(place, offset, "where the boss looks");
	Look(90.0);
	LookAgain(Person[0], cfg, place);
	offset[0] = 0.0;
	offset[1] = 300.0;
	CheckPlace(place, offset, "where the boss looks later");
	Look(0.0);
	delete places;
	DeleteCfg(cfg);
	
	cfg = Section("who=spot;around=allies|who=enemies;count=2|who=target,enemies;count=3");
	places = GetPlaces(Person[0], cfg);
	CheckInt(places.Length, 5, "allies, two enemies and one that isn't one of them");
	static const int Order[] = { 8, 9, 1, 4, 7 };
	for(int i; i < places.Length && i < sizeof(Order); i++)
	{
		places.GetArray(i, place);
		Check(GetClientOfUserId(place.User) == Person[Order[i]], "player of place %d", i + 1);
		CheckPlace(place, Places[Order[i]], "place of a player");
	}
	delete places;
	DeleteCfg(cfg);
	
	// Not through the ground
	cfg = Section("who=spot;up=-5000");
	places = GetPlaces(Person[0], cfg);
	places.GetArray(0, place);
	GetGround(offset);
	Check(FloatAbs(place.Pos[2] - offset[2]) < 5.0, "a spot that is moved into the ground: %.0f above it", place.Pos[2] - offset[2]);
	CheckInt(place.User, 0, "player of a moved spot");
	delete places;
	DeleteCfg(cfg);
	
	cfg = Section("who=random spot;count=30;min distance=150;distance=300");
	places = GetPlaces(Person[0], cfg);
	CheckInt(places.Length, 30, "random spots");
	for(int i; i < places.Length; i++)
	{
		places.GetArray(i, place);
		SubtractVectors(place.Pos, Middle, offset);
		offset[2] = 0.0;
		float away = GetVectorLength(offset);
		Check(away > 149.0 && away < 301.0, "a random spot is %.0f away", away);
		Check(place.Pos[2] < Middle[2] - 100.0, "a random spot is in the air");
	}
	delete places;
	DeleteCfg(cfg);
	
	cfg = Section("who=random spot;around=nearest enemy");
	places = GetPlaces(Person[0], cfg);
	CheckInt(places.Length, 1, "random spots without a count");
	places.GetArray(0, place);
	CheckPlace(place, Places[1], "a random spot without a distance");
	delete places;
	DeleteCfg(cfg);
	
	// For abilities with one player or place
	cfg = Section("who=boss|who=enemies;order=farthest");
	CheckInt(GetOnePlayer(Person[0], cfg), Person[3], "the one player");
	Check(GetOnePlace(Person[0], cfg, place), "no place");
	CheckPlace(place, Places[3], "the one place");
	DeleteCfg(cfg);
	
	cfg = Section("who=boss");
	CheckInt(GetOnePlayer(Person[0], cfg), 0, "the one player when it is only the boss");
	Check(!GetOnePlace(Person[0], cfg, place), "a place when it is only the boss");
	DeleteCfg(cfg);
}

// An ability in the slots of "rage_target_each"
void Targets_EachUsed(int client, int slot)
{
	int target = GetTarget(client);
	char name[2] = "-";
	for(int i; i < PEOPLE && target; i++)
	{
		if(Person[i] == target)
			name[0] = Letters[i];
	}
	StrCat(EachFound[slot], sizeof(EachFound[]), name);
	
	if(EachMove)
	{
		Move(EachMove, view_as<float>({350.0, 350.0, 0.0}));
		EachMove = 0;
	}
	
	if(EachKill)
	{
		SetEntProp(Person[EachKill], Prop_Send, "m_lifeState", 2);	// Only looks dead, as a real death counts as a kill of the boss
		EachKill = 0;
	}
	
	if(EachOther)
		SetTarget(client, Person[5]);
}

// Uses the ability with these settings, such as "low=41;high=42", and a section if there is one
static void UseEach(const char[] settings, const char[] section)
{
	static const char Keys[][] = { "low", "high", "miss_low", "miss_high", "boss", "target", "enemies", "allies", "aimed enemy", "nearest enemy", "random enemy", "distance", "targets" };
	
	ConfigData cfg = FF2R_GetBossData(Person[0]).GetAbility("rage_target_each");
	for(int i; i < sizeof(Keys); i++)
	{
		cfg.Remove(Keys[i]);
	}
	
	char list[8][48], words[2][32];
	int count = ExplodeString(settings, ";", list, sizeof(list), sizeof(list[]));
	for(int i; i < count; i++)
	{
		if(ExplodeString(list[i], "=", words, sizeof(words), sizeof(words[])) == 2)
			cfg.SetString(words[0], words[1]);
	}
	
	if(section[0])
		FillSection(cfg, section);
	
	EachFound[0][0] = '\0';
	EachFound[1][0] = '\0';
	FF2R_DoBossSlot(Person[0], 40);
}

static void ExpectEach(const char[] settings, const char[] section, const char[] first, const char[] second = "", int marked = 2)
{
	UseEach(settings, section);
	CheckString(EachFound[0], first, "%s %s: slot 41", settings, section);
	CheckString(EachFound[1], second, "%s %s: slot 42", settings, section);
	
	int now = GetTarget(Person[0]);
	Check(now == (marked ? Person[marked] : 0), "%s %s: the target afterwards is %d", settings, section, now);
}

static void Targets_Each()
{
	Reset();
	
	// Groups, without and with a section
	ExpectEach("low=41", "count=3", "147");
	ExpectEach("low=41;boss=true;distance=10", "count=3;order=farthest", "365");
	ExpectEach("low=41", "who=target|who=boss|count=2", "2014");
	ExpectEach("low=41;boss=true", "", "0");
	ExpectEach("low=41;target=true", "", "2");
	ExpectEach("low=41;nearest enemy=true;target=true", "", "21");
	ExpectEach("low=41;nearest enemy=true;target=true;boss=true;distance=50", "", "02");
	
	// These go by the number of the player
	static const char Settings[][] = { "low=41", "low=41;enemies=true;nearest enemy=true;random enemy=true", "low=41;allies=true", "low=41;distance=200", "low=41;random enemy=true" };
	static const int Counts[] = { 7, 7, 2, 3, 1 };
	static const char Allowed[][] = { "1234567", "1234567", "ab", "147", "1234567" };
	for(int i; i < sizeof(Settings); i++)
	{
		UseEach(Settings[i], "");
		CheckInt(strlen(EachFound[0]), Counts[i], "%s: players", Settings[i]);
		for(int a; a < strlen(EachFound[0]); a++)
		{
			Check(FindCharInString(Allowed[i], EachFound[0][a]) != -1, "%s: found '%s'", Settings[i], EachFound[0]);
			Check(FindCharInString(EachFound[0][a + 1], EachFound[0][a]) == -1, "%s: twice in '%s'", Settings[i], EachFound[0]);
		}
	}
	
	// Slots. Both get the same players, also at random
	ExpectEach("high=41", "count=2", "14");
	ExpectEach("low=41;high=", "count=2", "14");
	ExpectEach("low=;high=41", "count=2", "14");
	ExpectEach("low=42", "count=2", "", "14");
	ExpectEach("", "count=2", "");
	bool different;
	char before[32], all[32];
	for(int i; i < 20; i++)
	{
		UseEach("low=41;high=42", "count=1;order=random");
		CheckInt(strlen(EachFound[0]), 1, "a player at random");
		CheckString(EachFound[1], EachFound[0], "a player at random for the second slot");
		different = different || (i && !StrEqual(EachFound[0], before));
		strcopy(before, sizeof(before), EachFound[0]);
		StrCat(all, sizeof(all), before);
	}
	Check(different, "a player at random is always the same one: %s", all);
	
	// Nobody found. The target stays
	ExpectEach("low=41", "distance=10", "");
	ExpectEach("low=41;miss_low=;miss_high=", "distance=10", "");
	ExpectEach("low=41", "who=spot", "");
	ExpectEach("low=41;distance=10", "", "");
	UseEach("low=41;miss_low=42", "distance=10");
	CheckString(EachFound[0], "", "slot for players when nobody was found");
	CheckString(EachFound[1], "2", "slot for nobody, with the target from before");
	Reset();
	UseEach("low=42;miss_high=41", "distance=10");
	CheckString(EachFound[0], "2", "slot for nobody with only \"miss_high\"");
	CheckString(EachFound[1], "", "slot for players when nobody was found");
	Reset();
	ExpectEach("low=41;miss_low=42", "count=1", "1");
	
	// The slots of the first player move the second one out of range
	EachMove = 4;
	ExpectEach("low=41", "distance=200", "147");
	Reset();
	
	// They kill the second one
	EachKill = 4;
	ExpectEach("low=41", "count=3", "17");
	SetEntProp(Person[4], Prop_Send, "m_lifeState", 0);
	
	// The slots choose another target
	EachOther = true;
	ExpectEach("low=41", "count=3", "147");
	EachOther = false;
	
	// Without a target before
	SetTarget(Person[0], 0);
	ExpectEach("low=41", "count=2", "14", .marked = 0);
	UseEach("low=41;miss_low=42", "distance=10");
	CheckString(EachFound[1], "-", "slot for nobody, without a target");
	UseEach("", "");
}

// The checks with the enemy under the crosshair. Shots can still meet players in their old pose for a moment after a teleport,
// so everyone hangs still at their place first
static float AimedPos[PEOPLE][3];
static float AimedAng[PEOPLE][3];
static int AimedTarget;

void Targets_AimedStart(int client)
{
	FindPeople(client);
	AimedTarget = GetTarget(client);
	for(int i; i < PEOPLE; i++)
	{
		GetClientAbsOrigin(Person[i], AimedPos[i]);
		GetClientEyeAngles(Person[i], AimedAng[i]);
		SetEntityMoveType(Person[i], MOVETYPE_NONE);
	}
	Reset();
	CreateTimer(0.3, Timer_Aimed, _, TIMER_FLAG_NO_MAPCHANGE);
}

static Action Timer_Aimed(Handle timer)
{
	if(FF2R_GetBossData(Person[0]))
		Test_Run("targets: enemy under the crosshair", Targets_Aimed);
	
	for(int i; i < PEOPLE; i++)
	{
		if(!IsClientInGame(Person[i]))
			continue;
		
		SetEntityMoveType(Person[i], MOVETYPE_WALK);
		TeleportEntity(Person[i], AimedPos[i], AimedAng[i], view_as<float>({0.0, 0.0, 0.0}));
	}
	SetTarget(Person[0], AimedTarget);
	return Plugin_Stop;
}

// The classes of the bots differ, and a boss that looks straight ahead looks over the head of a small one. So it looks at the chest
static void LookAtChest(int person, float yaw)
{
	float eyes[3], chest[3];
	GetClientEyePosition(Person[0], eyes);
	GetClientAbsOrigin(Person[person], chest);
	chest[2] += 45.0;
	Look(yaw, RadToDeg(ArcTangent((eyes[2] - chest[2]) / GetVectorDistance(Places[0], Places[person]))));
}

static void Targets_Aimed()
{
	LookAtChest(1, 0.0);
	Expect("around=aimed enemy;distance=10", "1");
	ExpectEach("low=41;aimed enemy=true", "", "1");
	LookAtChest(4, 90.0);
	Expect("around=aimed enemy;distance=10", "4");
	ExpectEach("low=41;aimed enemy=true", "", "4");
	UseEach("", "");
}

// "rage_delay" in the slots of "rage_target_each", and by itself. This takes a few frames, so the checks come at the end
static char DelayFound[2][32];
static char DelayExpected[32];
static int DelayTarget;
static int DelayStep;

void Targets_DelayStart(int client)
{
	FindPeople(client);
	
	ConfigData cfg = Section("count=3");
	char answer[PEOPLE + 1];
	Find(cfg, answer);
	strcopy(DelayExpected, sizeof(DelayExpected), answer);
	DeleteCfg(cfg);
	
	DelayStep = 0;
	SetTarget(client, Person[9]);
	UseEach("low=43", "count=3");
	CreateTimer(0.2, Timer_Delays, _, TIMER_REPEAT|TIMER_FLAG_NO_MAPCHANGE);
}

static Action Timer_Delays(Handle timer)
{
	bool boss = FF2R_GetBossData(Person[0]) != null;
	if(boss)
	{
		strcopy(DelayFound[DelayStep], sizeof(DelayFound[]), EachFound[0]);
		if(!DelayStep)
		{
			DelayTarget = GetTarget(Person[0]);
			
			// By itself it has the target of when it ends, as before
			DelayStep++;
			EachFound[0][0] = '\0';
			SetTarget(Person[0], Person[8]);
			FF2R_DoBossSlot(Person[0], 43);
			SetTarget(Person[0], Person[9]);
			return Plugin_Continue;
		}
		
		UseEach("", "");
		SetTarget(Person[0], 0);
	}
	
	Test_Run("targets: waiting for each", Targets_Delays);
	Tests_Done();
	return Plugin_Stop;
}

static void Targets_Delays()
{
	CheckInt(strlen(DelayExpected), 3, "players to wait for");
	CheckInt(strlen(DelayFound[0]), 3, "delays for three players, and not '%s'", DelayFound[0]);
	for(int i; DelayExpected[i]; i++)	// Delays that end together have no fixed order
	{
		Check(FindCharInString(DelayFound[0], DelayExpected[i]) != -1, "delays for '%s' went to '%s'", DelayExpected, DelayFound[0]);
	}
	Check(DelayTarget == Person[9], "the target after those delays is %d", DelayTarget);
	CheckString(DelayFound[1], "b", "a delay by itself");
}

#include "targets_random.sp"
