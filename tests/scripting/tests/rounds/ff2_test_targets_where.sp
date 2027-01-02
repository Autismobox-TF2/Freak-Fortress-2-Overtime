/*
	"targets" of abilities that happen at a place, and the same abilities without it, which happen at the boss
*/

#pragma semicolon 1
#pragma newdecls required

#define FSOLID_NOT_SOLID	0x0004

static int Beams, BeamsAt[3];	// At the boss and the two of Listed
static bool Exploded[MAXPLAYERS + 1];
static int Dead[2];
static ArrayList Seen;
static int Close;
static float ClosePos[3];
static int BossHurt[MAXPLAYERS + 1];	// By the boss

public void Steps_ff2_test_targets_where()
{
	AddStep(Step_Instant);
	AddStep(Step_RingsLater);
	AddStep(Step_RingHits);
	AddStep(Step_MaxFirst);
	AddStep(Step_MaxAgain);
	AddStep(Step_MaxLeft);
	AddStep(Step_BombsListed);
	AddStep(Step_BombsExplode);
	AddStep(Step_BombsBoss);
	AddStep(Step_DebrisListed);
	AddStep(Step_DebrisBoss);
	AddStep(Step_DanceListed);
	AddStep(Step_DanceBoss);
	AddStep(Step_DanceEnd);
	AddStep(Step_ClonesListed);
	AddStep(Step_ClonesBoss);
	AddStep(Step_MinionsListed);
	AddStep(Step_MinionsBoss);
	AddStep(Step_Busters);
	AddStep(Step_BustersSpin);
	AddStep(Step_BustersGone);
}

static void Use(int slot)
{
	Bosses_UseSlot(Boss, slot, slot);
}

static bool IsNear(const float pos[3], int client)
{
	float feet[3];
	GetClientAbsOrigin(client, feet);
	return GetVectorDistance(pos, feet) < 200.0;
}

static void RemoveAll(const char[] classname)
{
	int entity = -1;
	while((entity = FindEntityByClassname(entity, classname)) != -1)
	{
		RemoveEntity(entity);
	}
}

// Whether the entities of a class are at the two of Listed or at the boss, and removes them
static void CheckPlaces(const char[] text, const char[] classname, bool listed, bool keep = false, int least = 0)
{
	int atBoss, atFirst, atSecond, count;
	int entity = -1;
	while((entity = FindEntityByClassname(entity, classname)) != -1)
	{
		// The ones of the check before are only gone at the end of the frame
		if(Seen.FindValue(EntIndexToEntRef(entity)) != -1)
			continue;
		
		Seen.Push(EntIndexToEntRef(entity));
		
		float pos[3];
		GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", pos);
		count++;
		if(IsNear(pos, Boss))
			atBoss++;
		if(IsNear(pos, Listed[0]))
			atFirst++;
		if(IsNear(pos, Listed[1]))
			atSecond++;
	}
	
	if(listed)
		Check(!atBoss && atFirst && atSecond, "%s with \"targets\": %d, of which %d at the boss and %d and %d at the two players", text, count, atBoss, atFirst, atSecond);
	else
		Check(count && atBoss == count, "%s without \"targets\": %d, of which %d at the boss", text, count, atBoss);
	
	if(least)
		Check(count >= least, "%s: %d, expected at least %d", text, count, least);
	
	if(!keep)
		RemoveAll(classname);
}

static Action OnBeam(const char[] name, const int[] clients, int count, float delay)
{
	float pos[3];
	TE_ReadVector("m_vecStartPoint", pos);
	Beams++;
	if(IsNear(pos, Boss))
		BeamsAt[0]++;
	if(IsNear(pos, Listed[0]))
		BeamsAt[1]++;
	if(IsNear(pos, Listed[1]))
		BeamsAt[2]++;
	return Plugin_Continue;
}

static bool Step_Instant()
{
	delete Seen;
	Seen = new ArrayList();
	FindListed();
	
	Use(30);
	CheckPlaces("Dispensers", "obj_dispenser", true);
	Use(31);
	CheckPlaces("Dispensers", "obj_dispenser", false);
	
	Use(32);
	CheckPlaces("rings of rockets", "tf_projectile_rocket", true);
	Use(33);
	CheckPlaces("rings of rockets", "tf_projectile_rocket", false);
	
	AddTempEntHook("BeamPoints", OnBeam);
	Use(34);
	Check(Beams == 12 && !BeamsAt[0] && BeamsAt[1] >= 6 && BeamsAt[2] >= 6, "beams of light with \"targets\": %d, of which %d at the boss and %d and %d at the two players", Beams, BeamsAt[0], BeamsAt[1], BeamsAt[2]);
	Beams = 0;
	BeamsAt[0] = 0;
	Use(35);
	Check(Beams == 6 && BeamsAt[0] == 6, "beams of light without \"targets\": %d, of which %d at the boss", Beams, BeamsAt[0]);
	RemoveTempEntHook("BeamPoints", OnBeam);
	
	OthersSolid(false);
	Use(32);
	Wait(0.3);
	return true;
}

// Everybody else can stand so close that the rockets hit them right away
static void OthersSolid(bool solid)
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(client == Listed[0] || client == Listed[1] || !IsClientInGame(client))
			continue;
		
		int flags = GetEntProp(client, Prop_Send, "m_usSolidFlags");
		SetEntProp(client, Prop_Send, "m_usSolidFlags", solid ? flags & ~FSOLID_NOT_SOLID : flags | FSOLID_NOT_SOLID);
	}
}

// The rockets go around the players, instead of exploding in them
static bool Step_RingsLater()
{
	CheckPlaces("rings of rockets after a moment", "tf_projectile_rocket", true, _, 4);	// The two can still be in each other's way
	OthersSolid(true);
	HookEvent("player_hurt", OnHurtByBoss);
	
	// Somebody close to the chosen player, in front of a wall at most
	Close = 0;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(client != Listed[0] && client != Listed[1] && IsLivingEnemy(client))
			Close = client;
	}
	Check(Close != 0, "an enemy to stand close to the chosen one");
	GetClientAbsOrigin(Close, ClosePos);
	
	float pos[3], to[3], mins[3], maxs[3];
	GetClientAbsOrigin(Listed[0], pos);
	GetClientMins(Close, mins);
	GetClientMaxs(Close, maxs);
	pos[2] += 2.0;
	bool free;
	for(int i; i < 8 && !free; i++)
	{
		to = pos;
		to[0] += 130.0 * Cosine(DegToRad(45.0 * i));
		to[1] += 130.0 * Sine(DegToRad(45.0 * i));
		TR_TraceHullFilter(pos, to, mins, maxs, MASK_PLAYERSOLID, IsWall);
		free = !TR_DidHit();
	}
	Check(free, "room for an enemy close to the chosen one");
	TeleportEntity(Close, to, NULL_VECTOR, {0.0, 0.0, 0.0});
	BossHurt[Close] = 0;
	Use(48);
	Wait(0.6);
	return true;
}

static bool IsWall(int entity, int mask)
{
	return !entity;
}

static bool Step_RingHits()
{
	Check(BossHurt[Close] != 0, "a ring of rockets doesn't hurt an enemy who stands close to the chosen one");
	TeleportEntity(Close, ClosePos, NULL_VECTOR, {0.0, 0.0, 0.0});
	RemoveAll("tf_projectile_rocket");
	for(int i; i < sizeof(BossHurt); i++)
	{
		BossHurt[i] = 0;
	}
	return true;
}

static void OnHurtByBoss(Event event, const char[] name, bool dontBroadcast)
{
	if(GetClientOfUserId(event.GetInt("attacker")) == Boss)
		BossHurt[GetClientOfUserId(event.GetInt("userid"))] += event.GetInt("damageamount");
}

// Health alone doesn't show it, because TF2 takes away what somebody has too much
static void CheckHurt(const char[] text)
{
	Check(BossHurt[Listed[0]] && BossHurt[Listed[1]], "%s with \"targets\": the players got %d and %d damage", text, BossHurt[Listed[0]], BossHurt[Listed[1]]);
	for(int i; i < sizeof(BossHurt); i++)
	{
		BossHurt[i] = 0;
	}
}

static int CountDispensers()
{
	int count;
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "obj_dispenser")) != -1)
	{
		count++;
	}
	return count;
}

// Three places each time, with "max" "2"
static bool Step_MaxFirst()
{
	CheckInt(CountDispensers(), 0, "Dispensers before");
	Use(47);
	Wait(0.2);
	return true;
}

static bool Step_MaxAgain()
{
	CheckInt(CountDispensers(), 2, "Dispensers with \"max\" \"2\" and three places");
	Use(47);
	Wait(0.2);
	return true;
}

static bool Step_MaxLeft()
{
	CheckInt(CountDispensers(), 2, "Dispensers with \"max\" \"2\" and three places, when there were two");
	RemoveAll("obj_dispenser");
	return true;
}

static bool Step_BombsListed()
{
	FindListed();
	Use(36);
	Wait(0.6);
	return true;
}

static bool Step_BombsExplode()
{
	CheckPlaces("bombs", "tf_projectile_pipe", true, true, 2);
	Check(!BossHurt[Listed[0]] && !BossHurt[Listed[1]], "bombs before they explode: the players got %d and %d damage", BossHurt[Listed[0]], BossHurt[Listed[1]]);
	Wait(1.5);
	return true;
}

static bool Step_BombsBoss()
{
	CheckHurt("bombs");
	Use(37);
	Wait(0.5);
	return true;
}

static bool Step_DebrisListed()
{
	CheckPlaces("bombs", "tf_projectile_pipe", false);
	FindListed();
	Use(38);
	Wait(0.15);
	return true;
}

static bool Step_DebrisBoss()
{
	CheckHurt("debris");
	UnhookEvent("player_hurt", OnHurtByBoss);
	
	// What is left of it doesn't count for the next one
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "prop_physics")) != -1)
	{
		Seen.Push(EntIndexToEntRef(entity));
	}
	Use(39);
	Wait(0.15);
	return true;
}

static Action OnHurt(int victim, int &attacker, int &inflictor, float &damage, int &type)
{
	char classname[32];
	if(inflictor > MaxClients && GetEntityClassname(inflictor, classname, sizeof(classname)) && StrEqual(classname, "env_explosion"))
		Exploded[victim] = true;
	return Plugin_Continue;
}

static bool Step_DanceListed()
{
	CheckPlaces("debris", "prop_physics", false);
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			SDKHook(client, SDKHook_OnTakeDamage, OnHurt);
	}
	Use(40);
	Wait(0.5);
	return true;
}

static bool Step_DanceBoss()
{
	Check(Exploded[Listed[0]] && Exploded[Listed[1]], "explosions with \"targets\": player %d %d, player %d %d", Listed[0], Exploded[Listed[0]], Listed[1], Exploded[Listed[1]]);
	Check(!Exploded[Boss], "the explosions with \"targets\" are at the boss too");
	Exploded[Listed[0]] = false;
	Exploded[Listed[1]] = false;
	Use(41);
	Wait(0.5);
	return true;
}

static bool Step_DanceEnd()
{
	Check(Exploded[Boss], "the explosions without \"targets\" aren't at the boss");
	Check(!Exploded[Listed[0]] && !Exploded[Listed[1]], "the explosions without \"targets\" are at other players");
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			SDKUnhook(client, SDKHook_OnTakeDamage, OnHurt);
	}
	
	FindListed();
	int count;
	for(int client = 1; client <= MaxClients && count < 2; client++)
	{
		if(IsLivingEnemy(client) && client != Listed[0] && client != Listed[1])
			Dead[count++] = client;
	}
	CheckInt(count, 2, "enemies to kill");
	KillDead();
	return true;
}

static void KillDead()
{
	ForcePlayerSuicide(Dead[0]);
	ForcePlayerSuicide(Dead[1]);
	Wait(0.3);
}

static void CheckMinions(const char[] text, int slot, bool listed)
{
	Use(slot);
	
	float pos[2][3];
	for(int i; i < 2; i++)
	{
		Check(IsPlayerAlive(Dead[i]) && GetClientTeam(Dead[i]) == GetClientTeam(Boss), "%s: player %d didn't come back", text, Dead[i]);
		GetClientAbsOrigin(Dead[i], pos[i]);
	}
	
	if(listed)
	{
		bool spread = (IsNear(pos[0], Listed[0]) && IsNear(pos[1], Listed[1])) || (IsNear(pos[0], Listed[1]) && IsNear(pos[1], Listed[0]));
		Check(spread, "%s with \"targets\": not one at each player", text);
	}
	else
	{
		Check(IsNear(pos[0], Boss) && IsNear(pos[1], Boss), "%s without \"targets\": not at the boss", text);
	}
	KillDead();
}

static bool Step_ClonesListed()
{
	CheckMinions("clones", 42, true);
	return true;
}

static bool Step_ClonesBoss()
{
	CheckMinions("clones", 43, false);
	return true;
}

static bool Step_MinionsListed()
{
	CheckMinions("minions", 44, true);
	return true;
}

static bool Step_MinionsBoss()
{
	CheckMinions("minions", 45, false);
	return true;
}

static bool IsSpinning(int client)
{
	return GetEntityMoveType(client) == MOVETYPE_NONE;
}

static bool Step_Busters()
{
	FindListed();
	Use(46);
	Wait(1.0);
	return true;
}

static bool Step_BustersSpin()
{
	CheckWho("about to explode", IsSpinning, false, Enemies_Listed);
	
	// This one dies before the explosion and comes back, so it has to live afterwards
	ForcePlayerSuicide(Listed[1]);
	TF2_RespawnPlayer(Listed[1]);
	Check(IsPlayerAlive(Listed[1]), "the player who died didn't come back");
	Wait(2.0);
	return true;
}

static bool Step_BustersGone()
{
	Check(!IsPlayerAlive(Listed[0]), "a player with \"targets\" didn't explode");
	Check(IsPlayerAlive(Listed[1]), "a player who died before the explosion and came back exploded");
	Check(IsPlayerAlive(Boss), "the boss exploded too");
	return true;
}
