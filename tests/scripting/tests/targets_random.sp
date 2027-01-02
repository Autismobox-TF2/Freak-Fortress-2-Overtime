/*
	Random combinations of every setting of "targets", compared with a second calculation of what docs/targets.md says

	That calculation is made from the docs and doesn't use anything of freak_fortress_2/targets.sp. Keep it that way:
	when they disagree, find out which one does what the docs say, and don't copy one to the other.
*/

#pragma semicolon 1
#pragma newdecls required

// #define RANDOM_SEED	1		// Starts with this scene, see MakeScene
#define RANDOM_SCENES	500		// Each with new places for everyone
#define RANDOM_TRIES	10		// Combinations in each scene
#define SETTLED_SCENES	2500		// Scenes in which everyone hangs still first, for what is about the crosshair
#define SETTLED_TRIES	40
#define LEAN	40.0	// How far out of their box a player can stick in some poses
#define RANDOM_SHOWN	20		// Most differences to write down
#define NOT_SET			-1.0
#define WHOS			6
#define CONDITIONS		4

static const int Conditions[CONDITIONS] = { 1, 22, 27, 33 };
static const char WhoNames[WHOS][] = { "enemies", "allies", "boss", "target", "other bosses", "minions" };
static const char AroundNames[][] = { "boss", "look", "target", "enemies", "allies", "aimed enemy", "nearest enemy", "random enemy" };
static const char OrderNames[][] = { "closest", "farthest", "crosshair", "random", "lowest health", "highest health", "most damage" };

static const char ClassNames[][] = { "", "scout", "sniper", "soldier", "demoman", "medic", "heavy", "pyro", "spy", "engineer" };
static const char StateNames[][] = { "ground", "air", "water" };
static const char HoldingNames[][] = { "primary", "secondary", "melee", "other" };
static int States[PEOPLE];
static int Held[PEOPLE];	// Number in HoldingNames, -1 for nothing

enum
{
	Around_Boss,
	Around_Look,
	Around_Target,
	Around_Enemies,
	Around_Allies,
	Around_Aimed,
	Around_Nearest,
	Around_Random
}

enum struct Wish
{
	bool Who[WHOS];
	int Around;
	float AroundDistance;
	float Move[3];	// Forward, right and up
	bool Moved;
	float Distance;
	float MinDistance;
	float Height;
	float Angle;
	float Width;
	bool Visible;
	int Count;
	bool Percent;
	int Order;
	int Skip;
	bool Classes[10];
	int MinHealth;
	int MaxHealth;
	bool MinPercent;
	bool MaxPercent;
	bool States[3];
	bool Needs[CONDITIONS];
	bool Without[CONDITIONS];
	int Looks;	// 1 to the boss, 2 away from it
	float LookAngle;
	bool Holding[4];
	bool Conditioned;
}

static int Goal;	// Person who is the target, 0 if there is none
static bool Small[PEOPLE];	// Minions
static int Second;	// Person who is a boss too
static bool Below;	// If somebody is under the ground

static bool Chance(int percent)
{
	return GetURandomInt() % 100 < percent;
}

static bool IsFriend(int person)
{
	return person >= 8;
}

static void Setting(char[] text, int length, const char[] key, float value)
{
	Format(text, length, "%s;%s=%.3f", text, key, value);
}

// In steps of 0.125, as those are exactly the same in the config
static float Dice(float low, float high)
{
	return float(RoundFloat(GetRandomFloat(low, high) * 8.0)) / 8.0;
}

static int Seed;

// TF2 remembers the pose of a player for a moment, so a shot can hit somebody where they were before the test moved them.
// That only happens here, where everyone moves many times at once. So "aimed enemy" is only tested when this is true: then
// everyone was at their place for a moment already
static bool Settled;

static void NextSeed()
{
	// Every scene has its own seed, which a failure shows. Define RANDOM_SEED as that number to start with the same scene
	static int next;
	if(!next)
	{
#if defined RANDOM_SEED
		next = RANDOM_SEED;
#else
		next = 1 + GetURandomInt() % 1000000000;
#endif
	}
	
	Seed = next++;
}

static void MakeScene()
{
	SetRandomSeed(Seed);
	SetURandomSeedSimple(Seed);
	
	Goal = Chance(80) ? 1 + GetURandomInt() % (PEOPLE - 1) : 0;
	Below = Chance(30);
	
	float ground[3], ang[3], pos[3];
	GetGround(ground);
	for(int i; i < PEOPLE; i++)
	{
		float size = i ? 180.0 : 30.0;
		pos = Middle;
		pos[0] += GetRandomFloat(-size, size);
		pos[1] += GetRandomFloat(-size, size);
		pos[2] += GetRandomFloat(-size, size) * 0.5;
		if(Below && i && Chance(30))
			pos[2] = ground[2] - 250.0;
		
		ang[0] = GetRandomFloat(-40.0, 40.0);
		ang[1] = GetRandomFloat(-180.0, 180.0);
		TeleportEntity(Person[i], pos, ang);
		
		Small[i] = i && i != Second && Chance(20);
		FF2R_SetClientMinion(Person[i], Small[i]);
		SetEntityHealth(Person[i], 50 + ((i * 3 + GetURandomInt() % 3) * 11));
		SetEntProp(Person[i], Prop_Send, "m_iClass", 1 + GetURandomInt() % 9);
		States[i] = GetURandomInt() % 3;
		SetState(Person[i], States[i]);
		for(int a; a < sizeof(Conditions); a++)
		{
			SetCondition(Person[i], Conditions[a], Chance(40));
		}
		
		Held[i] = GetURandomInt() % 3;
		int weapon = GetPlayerWeaponSlot(Person[i], Held[i]);
		if(weapon == -1)
			Held[i] = -1;
		
		SetEntPropEnt(Person[i], Prop_Send, "m_hActiveWeapon", weapon);
	}
	
	// Often somebody under the crosshair
	if(Chance(60))
	{
		float eyes[3];
		GetClientEyePosition(Person[0], eyes);
		GetClientEyePosition(Person[1 + GetURandomInt() % 7], pos);
		pos[2] -= 20.0;
		SubtractVectors(pos, eyes, pos);
		GetVectorAngles(pos, ang);
		if(ang[0] > 180.0)
			ang[0] -= 360.0;
		
		TeleportEntity(Person[0], NULL_VECTOR, ang);
	}
	
	FF2R_GetBossData(Person[0]).SetInt("target userid", Goal ? GetClientUserId(Person[Goal]) : 0);
}

// Every setting is left out now and then
static void MakeWish(Wish wish, char[] text, int length)
{
	text[0] = '\0';
	for(int i; i < WHOS; i++)
	{
		wish.Who[i] = false;
	}
	
	if(Chance(15))
	{
		wish.Who[0] = true;
		strcopy(text, length, "skip=0");
	}
	else
	{
		strcopy(text, length, "who=");
		int first = GetURandomInt() % WHOS;
		for(int i; i < WHOS; i++)
		{
			wish.Who[i] = i == first || Chance(25);
			if(wish.Who[i])
				Format(text, length, "%s%s%s", text, text[4] ? ", " : "", WhoNames[i]);
		}
	}
	
	wish.Around = Chance(15) ? Around_Boss : GetURandomInt() % sizeof(AroundNames);
	if(Settled && Chance(80))
		wish.Around = Around_Aimed;
	else if(!Settled && wish.Around == Around_Aimed)
		wish.Around = Around_Nearest;
	if(wish.Around || Chance(50))
		Format(text, length, "%s;around=%s", text, AroundNames[wish.Around]);
	
	// Farther than this, the boss could look at a wall. Without it, that is part of the test
	wish.AroundDistance = NOT_SET;
	if(Chance(50))
	{
		wish.AroundDistance = Dice(20.0, 280.0);
		Setting(text, length, "around distance", wish.AroundDistance);
	}
	
	static const char Moves[][] = { "forward", "right", "up" };
	wish.Moved = false;
	bool move = Chance(40) && !Below && (wish.Around != Around_Look || wish.AroundDistance != NOT_SET);
	for(int i; i < 3; i++)
	{
		wish.Move[i] = 0.0;
		if(move && Chance(60))
		{
			wish.Move[i] = Dice(-60.0, 60.0);
			wish.Moved = wish.Moved || wish.Move[i] != 0.0;
			Setting(text, length, Moves[i], wish.Move[i]);
		}
	}
	
	wish.Distance = NOT_SET;
	if(Chance(60))
	{
		wish.Distance = Dice(50.0, 400.0);
		Setting(text, length, "distance", wish.Distance);
	}
	
	wish.MinDistance = 0.0;
	if(Chance(25))
	{
		wish.MinDistance = Dice(0.0, 200.0);
		Setting(text, length, "min distance", wish.MinDistance);
	}
	
	wish.Height = 0.0;
	if(Chance(25))
	{
		wish.Height = Dice(0.0, 150.0);
		Setting(text, length, "height", wish.Height);
	}
	
	wish.Angle = 0.0;
	if(Chance(25))
	{
		wish.Angle = Dice(0.0, 180.0);
		Setting(text, length, "angle", wish.Angle);
	}
	
	wish.Width = 0.0;
	if(Chance(20))
	{
		wish.Width = Dice(0.0, 200.0);
		Setting(text, length, "width", wish.Width);
	}
	
	wish.Visible = Chance(Below ? 50 : 20);
	if(wish.Visible)
		Format(text, length, "%s;visible=true", text);
	
	wish.Count = 0;
	wish.Percent = false;
	if(Chance(50))
	{
		wish.Percent = Chance(40);
		wish.Count = wish.Percent ? 1 + GetURandomInt() % 100 : 1 + GetURandomInt() % 5;
		Format(text, length, "%s;count=%d%s", text, wish.Count, wish.Percent ? "%" : "");
	}
	
	wish.Order = Chance(20) ? 0 : GetURandomInt() % sizeof(OrderNames);
	if(wish.Order || Chance(50))
		Format(text, length, "%s;order=%s", text, OrderNames[wish.Order]);
	
	wish.Skip = Chance(20) ? GetURandomInt() % 4 : 0;
	if(wish.Skip)
		Format(text, length, "%s;skip=%d", text, wish.Skip);
	
	MakeConditions(wish, text, length);
}

// Several names with a comma in between, never none of them
static void Names(bool[] chosen, const char[][] names, int first, int amount, int percent, const char[] key, char[] text, int length)
{
	int always = first + GetURandomInt() % (amount - first);
	bool any;
	for(int i = first; i < amount; i++)
	{
		chosen[i] = i == always || Chance(percent);
		if(!chosen[i])
			continue;
		
		if(any)
			Format(text, length, "%s, %s", text, names[i]);
		else
			Format(text, length, "%s;%s=%s", text, key, names[i]);
		
		any = true;
	}
}

// Most combinations have none or one of these, or nobody would be left
static void MakeConditions(Wish wish, char[] text, int length)
{
	static const char Numbers[][] = { "1", "22", "27", "33" };
	
	for(int i; i < sizeof(ClassNames); i++)
	{
		wish.Classes[i] = false;
	}
	for(int i; i < sizeof(StateNames); i++)
	{
		wish.States[i] = false;
	}
	for(int i; i < sizeof(Conditions); i++)
	{
		wish.Needs[i] = false;
		wish.Without[i] = false;
	}
	for(int i; i < sizeof(HoldingNames); i++)
	{
		wish.Holding[i] = false;
	}
	wish.MinHealth = -1;
	wish.MaxHealth = -1;
	wish.MinPercent = false;
	wish.MaxPercent = false;
	wish.Looks = 0;
	wish.LookAngle = 45.0;
	wish.Conditioned = Chance(60);
	if(!wish.Conditioned)
		return;
	
	if(Chance(20))
		Names(wish.Classes, ClassNames, 1, sizeof(ClassNames), 50, "class", text, length);
	
	if(Chance(20))
	{
		wish.MinPercent = Chance(50);
		wish.MinHealth = wish.MinPercent ? GetURandomInt() % 120 : GetURandomInt() % 250;
		Format(text, length, "%s;min health=%d%s", text, wish.MinHealth, wish.MinPercent ? "%" : "");
	}
	
	if(Chance(20))
	{
		wish.MaxPercent = Chance(50);
		wish.MaxHealth = wish.MaxPercent ? 50 + GetURandomInt() % 150 : 100 + GetURandomInt() % 300;
		Format(text, length, "%s;max health=%d%s", text, wish.MaxHealth, wish.MaxPercent ? "%" : "");
	}
	
	if(Chance(20))
		Names(wish.States, StateNames, 0, sizeof(StateNames), 40, "state", text, length);
	
	if(Chance(20))
		Names(wish.Needs, Numbers, 0, sizeof(Numbers), 30, "condition", text, length);
	
	if(Chance(20))
		Names(wish.Without, Numbers, 0, sizeof(Numbers), 10, "without", text, length);
	
	if(Chance(20))
	{
		wish.Looks = Chance(50) ? 1 : 2;
		Format(text, length, "%s;looks at boss=%s", text, wish.Looks == 1 ? "true" : "false");
		if(Chance(60))
		{
			wish.LookAngle = Dice(10.0, 170.0);
			Setting(text, length, "look angle", wish.LookAngle);
		}
	}
	
	if(Chance(20))
		Names(wish.Holding, HoldingNames, 0, sizeof(HoldingNames), 40, "holding", text, length);
}

// ---- What the docs say

static float Between(int person, const float spot[3])
{
	float pos[3];
	GetClientAbsOrigin(Person[person], pos);
	return GetVectorDistance(pos, spot);
}

static bool Wall(const float from[3], const float to[3])
{
	TR_TraceRayFilter(from, to, MASK_SOLID_BRUSHONLY, RayType_EndPoint, OnlyWorld);
	return TR_DidHit();
}

// A spot also stops at doors and objects
static bool Obstacle(const float from[3], const float to[3])
{
	TR_TraceRayFilter(from, to, MASK_SOLID_BRUSHONLY, RayType_EndPoint, NoPlayers);
	return TR_DidHit();
}

static bool NoPlayers(int entity, int mask)
{
	return !entity || entity > MaxClients;
}

static bool OnlyWorld(int entity, int mask)
{
	return !entity;
}

static void Crosshair(float eyes[3], float dir[3], int person = 0)
{
	float ang[3];
	GetClientEyePosition(Person[person], eyes);
	GetClientEyeAngles(Person[person], ang);
	float pitch = DegToRad(ang[0]), yaw = DegToRad(ang[1]);
	dir[0] = Cosine(pitch) * Cosine(yaw);
	dir[1] = Cosine(pitch) * Sine(yaw);
	dir[2] = -Sine(pitch);
}

// How far along the crosshair a player is hit, when their box is this much bigger on every side. -1.0 is a miss
static float AimedAt(int person, float more)
{
	float eyes[3], dir[3], pos[3], mins[3], maxs[3];
	Crosshair(eyes, dir);
	GetClientAbsOrigin(Person[person], pos);
	GetClientMins(Person[person], mins);
	GetClientMaxs(Person[person], maxs);
	
	float near = 0.0, far = 100000.0;
	for(int i; i < 3; i++)
	{
		float low = pos[i] + mins[i] - more - eyes[i];
		float high = pos[i] + maxs[i] + more - eyes[i];
		if(FloatAbs(dir[i]) < 0.00001)
		{
			if(low > 0.0 || high < 0.0)
				return -1.0;
			
			continue;
		}
		
		float one = low / dir[i], two = high / dir[i];
		if(one > two)
		{
			float swap = one;
			one = two;
			two = swap;
		}
		
		if(one > near)
			near = one;
		
		if(two < far)
			far = two;
	}
	return near <= far ? near : -1.0;
}

static bool OnlyEnemies(int entity, int mask)
{
	for(int i = 1; i < PEOPLE; i++)
	{
		if(Person[i] == entity)
			return !IsFriend(i);
	}
	return !entity;
}

// The enemy that a shot hits, and how far away. 0 for nobody
static int GetShot(float &at)
{
	float eyes[3], dir[3];
	Crosshair(eyes, dir);
	ScaleVector(dir, 10000.0);
	AddVectors(eyes, dir, dir);
	TR_TraceRayFilter(eyes, dir, MASK_SHOT, RayType_EndPoint, OnlyEnemies);
	int entity = TR_GetEntityIndex();
	TR_GetEndPosition(dir);
	at = GetVectorDistance(eyes, dir);
	for(int i = 1; i < PEOPLE; i++)
	{
		if(Person[i] == entity)
			return i;
	}
	return 0;
}

// If the map is in the way of the crosshair, this far or closer
static bool WallBefore(float at, float size = 0.0)
{
	float eyes[3], dir[3], mins[3], maxs[3];
	Crosshair(eyes, dir);
	for(int i; i < 3; i++)
	{
		dir[i] = eyes[i] + dir[i] * at;
		maxs[i] = size;
		mins[i] = -size;
	}
	TR_TraceHullFilter(eyes, dir, mins, maxs, MASK_SOLID_BRUSHONLY, OnlyWorld);
	return TR_DidHit();
}

// If the boss looks exactly at the edge between two sides of the map, where rounding decides which of them it is
static bool LooksAtEdge()
{
	float eyes[3], dir[3], end[3], normal[3], other[3];
	Crosshair(eyes, dir);
	for(int turn; turn < 7; turn++)
	{
		for(int i; i < 3; i++)
		{
			end[i] = eyes[i] + dir[i] * 20000.0;
		}
		if(turn)
			end[(turn - 1) / 2] += turn % 2 ? 10.0 : -10.0;
		
		TR_TraceRayFilter(eyes, end, MASK_SHOT, RayType_EndPoint, NoPlayers);
		TR_GetPlaneNormal(null, turn ? other : normal);
		if(turn && GetVectorDotProduct(normal, other) < 0.99)
			return true;
	}
	return false;
}

// The spots of a part. With a random or aimed enemy, "pick" says which one it is. Returns -1 when a wall would stop a spot that moves
static int DocsSpots(Wish wish, int pick, float spots[PEOPLE][3])
{
	int count, owners[PEOPLE];
	float boss[3];
	GetClientAbsOrigin(Person[0], boss);
	switch(wish.Around)
	{
		case Around_Boss:
		{
			owners[count++] = 0;
		}
		case Around_Look:
		{
			float eyes[3], dir[3], normal[3];
			Crosshair(eyes, dir);
			float end[3];
			for(int i; i < 3; i++)
			{
				end[i] = eyes[i] + dir[i] * 20000.0;
			}
			
			TR_TraceRayFilter(eyes, end, MASK_SHOT, RayType_EndPoint, NoPlayers);
			TR_GetEndPosition(end);
			TR_GetPlaneNormal(null, normal);
			if(wish.AroundDistance != NOT_SET && GetVectorDistance(eyes, end) > wish.AroundDistance)
			{
				for(int i; i < 3; i++)
				{
					end[i] = eyes[i] + dir[i] * wish.AroundDistance;
				}
			}
			else if(normal[2] < 0.7)	// Not the ground
			{
				for(int i; i < 3; i++)
				{
					end[i] += normal[i] * 30.0;
				}
			}
			spots[0] = end;
			owners[count++] = 0;
		}
		case Around_Target:
		{
			if(Goal)
				owners[count++] = Goal;
		}
		case Around_Aimed, Around_Random:
		{
			if(pick)
				owners[count++] = pick;
		}
		case Around_Nearest:
		{
			int best;
			for(int i = 1; i < PEOPLE; i++)
			{
				if(!IsFriend(i) && (!best || Between(i, boss) < Between(best, boss)))
					best = i;
			}
			owners[count++] = best;
		}
		default:
		{
			for(int i = 1; i < PEOPLE; i++)
			{
				if(IsFriend(i) == (wish.Around == Around_Allies))
					owners[count++] = i;
			}
		}
	}
	
	int left;
	for(int i; i < count; i++)
	{
		if(wish.Around != Around_Look)
		{
			// The crosshair measures from the eyes, which OfAimed looks at
			if(wish.AroundDistance != NOT_SET && wish.Around != Around_Aimed && Between(owners[i], boss) > wish.AroundDistance)
				continue;
			
			GetClientAbsOrigin(Person[owners[i]], spots[left]);
		}
		
		if(wish.Moved)
		{
			float ang[3], from[3], to[3];
			GetClientEyeAngles(Person[owners[i]], ang);
			float yaw = DegToRad(ang[1]);
			to = spots[left];
			to[0] += Cosine(yaw) * wish.Move[0] + Sine(yaw) * wish.Move[1];
			to[1] += Sine(yaw) * wish.Move[0] - Cosine(yaw) * wish.Move[1];
			to[2] += wish.Move[2];
			
			from = spots[left];
			from[2] += 20.0;
			spots[left] = to;
			to[2] += 20.0;
			if(Obstacle(from, to))
				return -1;
		}
		left++;
	}
	return left;
}

static bool DocsWho(Wish wish, int person)
{
	if(!person)
		return wish.Who[2];
	
	return wish.Who[IsFriend(person) ? 1 : 0] || (wish.Who[3] && person == Goal) || (wish.Who[4] && person == Second) || (wish.Who[5] && Small[person]);
}

static bool AnyOf(const bool[] chosen, int amount)
{
	for(int i; i < amount; i++)
	{
		if(chosen[i])
			return true;
	}
	return false;
}

static bool DocsConditions(Wish wish, int person, bool &close)
{
	if(!wish.Conditioned)
		return true;
	
	int client = Person[person];
	if(AnyOf(wish.Classes, sizeof(ClassNames)) && !wish.Classes[GetEntProp(client, Prop_Send, "m_iClass")])
		return false;
	
	int health = GetClientHealth(client), most = GetMostHealth(client);
	if(wish.MinHealth != -1 && (wish.MinPercent ? health * 100 < wish.MinHealth * most : health < wish.MinHealth))
		return false;
	
	if(wish.MaxHealth != -1 && (wish.MaxPercent ? health * 100 > wish.MaxHealth * most : health > wish.MaxHealth))
		return false;
	
	if(AnyOf(wish.States, sizeof(StateNames)) && !wish.States[States[person]])
		return false;
	
	bool fits = !AnyOf(wish.Needs, sizeof(Conditions));
	for(int i; i < sizeof(Conditions); i++)
	{
		int bits = GetEntProp(client, Prop_Send, Conditions[i] < 32 ? "m_nPlayerCond" : "m_nPlayerCondEx");
		if(!(bits & (1 << (Conditions[i] % 32))))
			continue;
		
		if(wish.Without[i])
			return false;
		
		fits = fits || wish.Needs[i];
	}
	
	if(!fits)
		return false;
	
	if(AnyOf(wish.Holding, sizeof(HoldingNames)) && (Held[person] == -1 || !wish.Holding[Held[person]]))
		return false;
	
	if(wish.Looks && person)
	{
		float angle = DocsAngle(0, person);
		if(FloatAbs(angle - wish.LookAngle) < 0.05)
			close = true;
		
		return (angle <= wish.LookAngle) == (wish.Looks == 1);
	}
	return true;
}

static float DocsAngle(int person, int from = 0)
{
	float eyes[3], dir[3], pos[3];
	Crosshair(eyes, dir, from);
	GetClientEyePosition(Person[person], pos);
	SubtractVectors(pos, eyes, pos);
	return RadToDeg(ArcCosine(GetVectorDotProduct(pos, dir) / GetVectorLength(pos)));
}

// Distance between a player's body and the line in front of the boss, in small steps
static float DocsLine(int person)
{
	float eyes[3], dir[3], feet[3], head[3];
	Crosshair(eyes, dir);
	GetClientAbsOrigin(Person[person], feet);
	GetClientEyePosition(Person[person], head);
	
	// First in big steps over the whole body, and then in small ones around the best
	float best = 99999.0, middle = 0.5, reach = 0.5;
	for(int round; round < 2; round++)
	{
		float low = middle - reach;
		for(int step; step <= 200; step++)
		{
			float part = low + step / 100.0 * reach;
			if(part < 0.0 || part > 1.0)
				continue;
			
			float pos[3], cross[3];
			for(int i; i < 3; i++)
			{
				pos[i] = feet[i] + (head[i] - feet[i]) * part - eyes[i];
			}
			
			if(GetVectorDotProduct(pos, dir) <= 0.0)
				continue;
			
			GetVectorCrossProduct(pos, dir, cross);
			float away = GetVectorLength(cross);
			if(away < best)
			{
				best = away;
				middle = part;
			}
		}
		reach = 0.01;
	}
	return best;
}

static float DocsAway(int person, const float spots[PEOPLE][3], int amount)
{
	float best = 99999.0;
	for(int i; i < amount; i++)
	{
		float away = Between(person, spots[i]);
		if(away < best)
			best = away;
	}
	return best;
}

// Sets "close" when a player is right at the edge, where rounding can decide
static bool DocsArea(Wish wish, int person, const float spots[PEOPLE][3], int amount, bool &close)
{
	float pos[3];
	GetClientAbsOrigin(Person[person], pos);
	
	bool inside;
	for(int i; i < amount; i++)
	{
		float away = Between(person, spots[i]);
		float height = FloatAbs(pos[2] - spots[i][2]);
		if((wish.Distance != NOT_SET && FloatAbs(away - wish.Distance) < 0.02) || (wish.MinDistance > 0.0 && FloatAbs(away - wish.MinDistance) < 0.02) || (wish.Height > 0.0 && FloatAbs(height - wish.Height) < 0.02))
			close = true;
		
		if((wish.Distance == NOT_SET || away <= wish.Distance) && away >= wish.MinDistance && (wish.Height <= 0.0 || height <= wish.Height))
			inside = true;
	}
	
	if(!inside)
		return false;
	
	// These are about where the boss looks, so the boss itself always fits
	if(!person)
		return true;
	
	if(wish.Angle > 0.0)
	{
		float angle = DocsAngle(person);
		if(FloatAbs(angle - wish.Angle) < 0.05)
			close = true;
		
		if(angle > wish.Angle)
			return false;
	}
	
	if(wish.Width > 0.0)
	{
		float away = DocsLine(person);
		if(FloatAbs(away - wish.Width / 2.0) < 0.02)
			close = true;
		
		if(away > wish.Width / 2.0)
			return false;
	}
	
	if(wish.Visible)
	{
		float eyes[3];
		GetClientEyePosition(Person[0], eyes);
		GetClientEyePosition(Person[person], pos);
		if(Wall(eyes, pos))
			return false;
	}
	return true;
}

static float DocsKey(Wish wish, int person, const float spots[PEOPLE][3], int amount)
{
	switch(wish.Order)
	{
		case 0:
			return DocsAway(person, spots, amount);
		
		case 1:
			return -DocsAway(person, spots, amount);
		
		case 2:
			return person ? DocsAngle(person) : 1000.0;	// The boss is the last one
		
		case 4:
			return float(GetClientHealth(Person[person]));
		
		case 5:
			return -float(GetClientHealth(Person[person]));
		
		case 6:
		{
			int damage;
			FF2R_GetClientScore(Person[person], damage);
			return -float(damage);
		}
	}
	return 0.0;	// Any order is fine
}

static bool Blocked;	// A wall was in the way of a spot that moves, so this combination can't be compared

// If the docs allow these players for a part, when "had" were already chosen by the parts before it
static bool DocsAllow(Wish wish, int pick, const bool had[PEOPLE], const int[] found, int count, bool &close)
{
	float spots[PEOPLE][3];
	int amount = DocsSpots(wish, pick, spots);
	if(amount == -1)
	{
		Blocked = true;
		return true;
	}
	
	int fit[PEOPLE], fits;
	float keys[PEOPLE];
	for(int i; i < PEOPLE; i++)
	{
		if(!amount || !DocsWho(wish, i) || !DocsArea(wish, i, spots, amount, close) || !DocsConditions(wish, i, close))
			continue;
		
		keys[i] = DocsKey(wish, i, spots, amount);
		fit[fits++] = i;
	}
	
	for(int a; a < fits; a++)
	{
		for(int b = a + 1; b < fits; b++)
		{
			if(keys[fit[b]] < keys[fit[a]])
			{
				int swap = fit[a];
				fit[a] = fit[b];
				fit[b] = swap;
			}
			
			if(wish.Order != 3 && FloatAbs(keys[fit[b]] - keys[fit[a]]) < 0.01)
				close = true;
		}
	}
	
	int most = fits;
	if(wish.Count)
		most = wish.Percent ? RoundToCeil(fits * wish.Count / 100.0 - 0.0001) : wish.Count;
	
	int last = wish.Skip + most;
	if(last > fits)
		last = fits;
	
	if(wish.Order == 3)
	{
		// Anybody who fits, and the right number of them
		int before;
		for(int i; i < fits; i++)
		{
			if(had[fit[i]])
				before++;
		}
		
		int size = last > wish.Skip ? last - wish.Skip : 0;
		if(count > size || count < size - before || count > fits - before)
			return false;
		
		for(int i; i < count; i++)
		{
			bool fine;
			for(int a; a < fits; a++)
			{
				fine = fine || fit[a] == found[i];
			}
			
			if(!fine || had[found[i]])
				return false;
		}
		return true;
	}
	
	int at;
	for(int i = wish.Skip; i < last; i++)
	{
		if(had[fit[i]])
			continue;
		
		if(at >= count || found[at++] != fit[i])
			return false;
	}
	return at == count;
}

// Every enemy that can be the one of "around", 0 for nobody
static int OfAround(Wish wish, int picks[PEOPLE + 1])
{
	int count;
	if(wish.Around == Around_Random)
	{
		float boss[3];
		GetClientAbsOrigin(Person[0], boss);
		for(int i = 1; i < PEOPLE; i++)
		{
			if(!IsFriend(i) && (wish.AroundDistance == NOT_SET || Between(i, boss) <= wish.AroundDistance))
				picks[count++] = i;
		}
		
		if(!count)
			picks[count++] = 0;
		
		return count;
	}
	
	if(wish.Around == Around_Aimed)
	{
		// Somebody right under the crosshair goes first. A shot can go past a player within their box, as they lean in some
		// poses, so the game says who it hits. That player has to be there too, and not only where they were before
		float at;
		int shot = GetShot(at);
		static int lastSeed;
		if(shot && Seed != lastSeed)
		{
			lastSeed = Seed;
			float more;
			while(more < 1000.0 && AimedAt(shot, more) < 0.0)
				more += 1.0;
			char model[64];
			GetClientModel(Person[shot], model, sizeof(model));
			if(more > 8.0)
				Test_Write("LEAN seed %d: a shot at %.0f hits somebody %.0f outside of their box, %s, sequence %d, boss at %.0f away", Seed, at, more, model, GetEntProp(Person[shot], Prop_Send, "m_nSequence"), AimedAt(shot, 40.0));
		}
		if(shot && AimedAt(shot, LEAN) < 0.0)
			shot = 0;
		
		if(shot && (wish.AroundDistance == NOT_SET || at < wish.AroundDistance - 20.0))
		{
			picks[count++] = shot;
			return count;
		}
		
		// The crosshair is 20 units wide for the others
		bool any;
		for(int i = 1; i < PEOPLE; i++)
		{
			if(IsFriend(i))
				continue;
			
			at = AimedAt(i, -3.0);
			if(at >= 0.0 && !WallBefore(at, 11.0) && (wish.AroundDistance == NOT_SET || at < wish.AroundDistance - 20.0))
				any = true;
		}
		
		for(int i = 1; i < PEOPLE; i++)
		{
			if(IsFriend(i))
				continue;
			
			at = AimedAt(i, i == shot ? LEAN : 12.0);
			if(at >= 0.0 && !WallBefore(at) && (wish.AroundDistance == NOT_SET || at <= wish.AroundDistance + 20.0))
				picks[count++] = i;
		}
		
		if(!any)
			picks[count++] = 0;
		
		return count;
	}
	
	picks[count++] = 0;
	return count;
}

static int different, tried, edges, walls, somebody, moved, several, conditioned;
static int orders[sizeof(OrderNames)], arounds[sizeof(AroundNames)], whos[WHOS];

static void ClearCounts()
{
	different = 0;
	tried = 0;
	edges = 0;
	walls = 0;
	somebody = 0;
	moved = 0;
	several = 0;
	conditioned = 0;
	for(int i; i < sizeof(orders); i++)
	{
		orders[i] = 0;
	}
	for(int i; i < sizeof(arounds); i++)
	{
		arounds[i] = 0;
	}
	for(int i; i < sizeof(whos); i++)
	{
		whos[i] = 0;
	}
}

// Nobody is a minion or another boss after the tests
static void EndScenes()
{
	for(int i; i < PEOPLE; i++)
	{
		if(IsClientInGame(Person[i]))
			FF2R_SetClientMinion(Person[i], false);
	}
	Second = 0;
}

void Targets_Random()
{
	ClearCounts();
	for(int half; half < 2; half++)
	{
		// The second boss is an enemy first, and then on the team of the boss
		Second = half ? 9 : 5;
		MakeBoss(Second);
		for(int scene; scene < RANDOM_SCENES; scene++)
		{
			NextSeed();
			MakeScene();
			CompareScene(RANDOM_TRIES);
		}
		MakeBoss(Second, false);
	}
	EndScenes();
	CheckCounts();
}

static void CompareScene(int tries)
{
	for(int turn; turn < tries; turn++)
	{
		Blocked = false;
		Wish wishes[3];
		char text[2400], one[800];
		int parts = Chance(60) ? 1 : 2 + GetURandomInt() % 2;
		text[0] = '\0';
		for(int i; i < parts; i++)
		{
			Wish wish;
			MakeWish(wish, one, sizeof(one));
			wishes[i] = wish;
			Format(text, sizeof(text), "%s%s%s", text, i ? "|" : "", one);
		}
		
		ConfigData cfg = Section(text);
		int players[MAXTF2PLAYERS];
		Targets found;
		int count = GetTargets(Person[0], cfg, players, found);
		DeleteCfg(cfg);
		
		bool had[PEOPLE], close;
		bool fine = true;
		int at;
		for(int i; i < parts && fine; i++)
		{
			int some[PEOPLE], size;
			while(at < count && found.Part[players[at]] == i + 1)
			{
				for(int a; a < PEOPLE; a++)
				{
					if(Person[a] == players[at])
						some[size++] = a;
				}
				at++;
			}
			
			Wish wish;
			wish = wishes[i];
			int picks[PEOPLE + 1];
			int choices = OfAround(wish, picks);
			fine = false;
			for(int a; a < choices && !fine; a++)
			{
				fine = DocsAllow(wish, picks[a], had, some, size, close);
			}
			
			for(int a; a < size; a++)
			{
				had[some[a]] = true;
			}
			
			if(size)
			{
				orders[wish.Order]++;
				arounds[wish.Around]++;
				moved += wish.Moved ? 1 : 0;
				conditioned += wish.Conditioned ? 1 : 0;
				for(int a; a < WHOS; a++)
				{
					whos[a] += wish.Who[a] ? 1 : 0;
				}
			}
		}
		
		tried++;
		somebody += count ? 1 : 0;
		several += parts > 1 ? 1 : 0;
		if(Blocked)
		{
			walls++;
			continue;
		}
		
		if(fine && at == count)
			continue;
		
		if(close || (StrContains(text, "around=look") != -1 && LooksAtEdge()))
		{
			edges++;
			continue;
		}
		
		if(++different <= RANDOM_SHOWN)
		{
			char answer[PEOPLE + 1];
			int length;
			for(int i; i < count && length < PEOPLE; i++)
			{
				for(int a; a < PEOPLE; a++)
				{
					if(Person[a] == players[i])
						answer[length++] = Letters[a];
				}
			}
			answer[length] = '\0';
			Check(false, "not what the docs say: seed %d found '%s' for %s", Seed, answer, text);
		}
	}
}

static void CheckCounts()
{
	CheckInt(different, 0, "combinations that differ from the docs");
	Check(walls < tried / 20, "a wall was in the way of a spot in %d of %d combinations", walls, tried);
	Check(edges < tried / 50, "%d of %d combinations were too close to an edge to compare", edges, tried);
	Check(somebody > tried / 3, "only %d of %d combinations found somebody", somebody, tried);
	Check(moved > 100 && several > 100, "%d spots that moved, %d combinations with several parts", moved, several);
	Check(conditioned > tried / 10, "only %d parts with a condition found somebody", conditioned);
	for(int i; i < sizeof(OrderNames); i++)
	{
		Check(orders[i] > 100, "\"order\" \"%s\" only found somebody %d times", OrderNames[i], orders[i]);
	}
	for(int i; i < sizeof(AroundNames); i++)
	{
		if(!Settled && i == Around_Aimed)
			continue;
		
		Check(arounds[i] > (Settled ? 10 : 100), "\"around\" \"%s\" only found somebody %d times", AroundNames[i], arounds[i]);
	}
	for(int i; i < WHOS; i++)
	{
		Check(whos[i] > 100, "\"who\" \"%s\" only found somebody %d times", WhoNames[i], whos[i]);
	}
	Test_Write("NOTE targets: %d random combinations%s, %d with somebody, %d with several parts, %d with a wall in the way, %d at an edge, %d different", tried, Settled ? " with everyone still" : "", somebody, several, walls, edges, different);
}

// A random spot stops in front of a wall, so then it can be closer than the min distance
static bool WallAround(const float spot[3], float distance)
{
	float from[3], to[3];
	from = spot;
	from[2] += 20.0;
	for(float turn; turn < 360.0; turn += 5.0)
	{
		to = from;
		to[0] += Cosine(DegToRad(turn)) * distance;
		to[1] += Sine(DegToRad(turn)) * distance;
		if(Obstacle(from, to))
			return true;
	}
	return false;
}

// The places of "spot" and "random spot"
void Targets_RandomPlaces()
{
	ClearCounts();
	for(int scene; scene < RANDOM_SCENES; scene++)
	{
		NextSeed();
		MakeScene();
		ComparePlaces(4);
	}
	EndScenes();
	CheckPlaces();
}

static void ComparePlaces(int tries)
{
	for(int turn; turn < tries; turn++)
	{
		Wish wish;
		char text[800];
		MakeWish(wish, text, sizeof(text));
		bool dice = Chance(40) && !Below;
		
		// Instead of the players
		int start = StrContains(text, ";");
		Format(text, sizeof(text), "who=%s%s", dice ? "random spot" : "spot", text[start == -1 ? strlen(text) : start]);
		
		ConfigData cfg = Section(text);
		ArrayList places = GetPlaces(Person[0], cfg);
		DeleteCfg(cfg);
		
		int picks[PEOPLE + 1];
		int choices = OfAround(wish, picks);
		bool fine, wall;
		for(int a; a < choices && !fine && !wall; a++)
		{
			float spots[PEOPLE][3];
			int amount = DocsSpots(wish, picks[a], spots);
			if(amount == -1)
			{
				wall = true;
				break;
			}
			
			if(!dice)
			{
				fine = places.Length == amount;
				for(int i; i < amount && fine; i++)
				{
					bool there;
					for(int b; b < places.Length; b++)
					{
						Spot place;
						places.GetArray(b, place);
						there = there || GetVectorDistance(place.Pos, spots[i]) < 0.5;
					}
					fine = there;
				}
				continue;
			}
			
			// A percentage is of one spot
			int most = wish.Count ? (wish.Percent ? 1 : wish.Count) : 1;
			fine = places.Length == (amount ? most : 0);
			for(int i; i < places.Length && fine; i++)
			{
				Spot place;
				places.GetArray(i, place);
				bool there;
				for(int b; b < amount; b++)
				{
					float move[3];
					SubtractVectors(place.Pos, spots[b], move);
					move[2] = 0.0;
					float away = GetVectorLength(move);
					if(wish.Distance > wish.MinDistance)
						there = there || (away <= wish.Distance + 30.0 && (away >= wish.MinDistance - 1.0 || WallAround(spots[b], wish.Distance)));
					else
						there = there || GetVectorDistance(place.Pos, spots[b]) < 0.5;
				}
				
				fine = there;
			}
		}
		
		tried++;
		if(wall)
			walls++;
		else if(!fine && wish.Around == Around_Look && LooksAtEdge())
			edges++;
		else if(!fine && ++different <= RANDOM_SHOWN)
		{
			Check(false, "not what the docs say: seed %d found %d places for %s", Seed, places.Length, text);
			Explain(wish.AroundDistance == NOT_SET ? 99999.0 : wish.AroundDistance, "PLACE");
		}
		
		delete places;
	}
}

static void CheckPlaces()
{
	CheckInt(different, 0, "places that differ from the docs");
	Check(walls < tried / 20, "a wall was in the way of %d of %d places", walls, tried);
	Check(edges < tried / 50, "%d of %d places were too close to an edge to compare", edges, tried);
	Test_Write("NOTE targets: %d random places%s, %d with a wall in the way, %d at an edge, %d different", tried, Settled ? " with everyone still" : "", walls, edges, different);
}

// ---- The same with everyone still, for who is under the crosshair. It takes half a minute

static float OldPos[PEOPLE][3];
static float OldAng[PEOPLE][3];
static int OldHealth[PEOPLE];
static int OldTarget;
static int OldTeam;
static int Scene;	// How many were compared
static Looks OldLooks[PEOPLE];

void Targets_SettledStart(int client)
{
	FindPeople(client);
	OldTarget = GetTarget(client);
	for(int i; i < PEOPLE; i++)
	{
		GetClientAbsOrigin(Person[i], OldPos[i]);
		GetClientEyeAngles(Person[i], OldAng[i]);
		OldHealth[i] = GetClientHealth(Person[i]);
		OldLooks[i].Save(Person[i]);
		SetEntityMoveType(Person[i], MOVETYPE_NONE);
	}
	OldTeam = GetClientTeam(Person[1]);
	Scene = -1;
	CreateTimer(0.2, Timer_Settled, _, TIMER_REPEAT|TIMER_FLAG_NO_MAPCHANGE);
}

// Two people are allies, only while something is compared
static void SetAllies(bool on)
{
	int team = on ? GetClientTeam(Person[0]) : OldTeam;
	SetEntProp(Person[8], Prop_Send, "m_iTeamNum", team);
	SetEntProp(Person[9], Prop_Send, "m_iTeamNum", team);
}

// Compares the scene that was made the time before, and makes the next one. First combinations with an enemy as the second
// boss, then with an ally, and then places
static void Explain(float limit, const char[] what)
{
	float at;
	int shot = GetShot(at), players[MAXTF2PLAYERS];
	int limited = GetGroupWithin(Person[0], Group_Aimed, limit, 0.0, players) ? players[0] : 0;
	int without = GetGroupWithin(Person[0], Group_Aimed, 99999.0, 0.0, players) ? players[0] : 0;
	char text[900];
	FormatEx(text, sizeof(text), "EDGE %s seed %d limit %.1f shot %d at %.1f, game with %d without %d", what, Seed, limit, shot, at, limited, without);
	float eyes[3], pos[3], mins[3], maxs[3];
	GetClientEyePosition(Person[0], eyes);
	for(int i = 1; i < PEOPLE; i++)
	{
		GetClientAbsOrigin(Person[i], pos);
		GetClientMins(Person[i], mins);
		GetClientMaxs(Person[i], maxs);
		if(!IsFriend(i) && (GetVectorDistance(eyes, pos) < 260.0 || Person[i] == limited || Person[i] == without))
			Format(text, sizeof(text), "%s [%d=%d %.0f %.0f %.0f tall %.0f aimed %.1f %.1f %.1f wall %d]", text, i, Person[i], pos[0] - eyes[0], pos[1] - eyes[1], pos[2] - eyes[2], maxs[2], AimedAt(i, -3.0), AimedAt(i, 0.0), AimedAt(i, 12.0), WallBefore(AimedAt(i, 12.0)));
	}
	float ang[3];
	GetClientEyeAngles(Person[0], ang);
	Test_Write("%s angles %.1f %.1f", text, ang[0], ang[1]);
}

static void LookForEdges()
{
	for(int turn; turn < 60; turn++)
	{
		Wish wish;
		char text[800];
		do { MakeWish(wish, text, sizeof(text)); } while(wish.Around != Around_Aimed);
		float limit = turn % 2 ? float(50 + turn * 4) : (wish.AroundDistance == NOT_SET ? 99999.0 : wish.AroundDistance);
		wish.AroundDistance = limit;
		int players[MAXTF2PLAYERS], picks[PEOPLE + 1];
		int target = GetGroupWithin(Person[0], Group_Aimed, limit, 0.0, players) ? players[0] : 0;
		int choices = OfAround(wish, picks);
		bool fine;
		for(int i; i < choices; i++)
		{
			fine = fine || (picks[i] ? Person[picks[i]] == target : !target);
		}
		if(!fine)
			Explain(limit, "GROUP");
	}
}

static Action Timer_Settled(Handle timer)
{
	static const int Halves[] = { 0, SETTLED_SCENES * 2 / 5, SETTLED_SCENES * 4 / 5, SETTLED_SCENES };
	
	for(int i; i < PEOPLE; i++)
	{
		if(IsClientInGame(Person[i]) && IsPlayerAlive(Person[i]))
			continue;
		
		Check(false, "player %d is gone", i);
		Test_End();
		EndSettled();
		return Plugin_Stop;
	}
	
	Settled = true;
	SetAllies(true);
	if(Scene >= 0)
	{
		// The same numbers give the same scene, so nobody moves
		MakeScene();
		LookForEdges();
		if(Scene < Halves[2])
			CompareScene(20);
		else
			ComparePlaces(SETTLED_TRIES);
	}
	
	Scene++;
	if(Scene == Halves[1] || Scene == Halves[2])
		MakeBoss(Second, false);
	
	if(Scene == Halves[2])
	{
		Second = 0;
		CheckCounts();
		Test_End();
	}
	else if(Scene == Halves[3])
	{
		CheckPlaces();
		Test_End();
		EndSettled();
		return Plugin_Stop;
	}
	
	if(Scene == Halves[0] || Scene == Halves[2])
	{
		Test_Begin(Scene ? "targets: random places with everyone still" : "targets: random combinations with everyone still");
		ClearCounts();
	}
	
	if(Scene == Halves[0] || Scene == Halves[1])
	{
		Second = Scene ? 9 : 5;
		MakeBoss(Second);
	}
	
	NextSeed();
	MakeScene();
	SetAllies(false);
	Settled = false;
	
	// What the scene says about them only matters while it is compared
	for(int i; i < PEOPLE; i++)
	{
		OldLooks[i].Restore(Person[i]);
	}
	return Plugin_Continue;
}

static void EndSettled()
{
	Settled = false;
	if(IsClientInGame(Person[8]) && IsClientInGame(Person[9]))
		SetAllies(false);
	
	if(Second && IsClientInGame(Person[Second]))
		MakeBoss(Second, false);
	
	EndScenes();
	for(int i; i < PEOPLE; i++)
	{
		if(!IsClientInGame(Person[i]) || !IsPlayerAlive(Person[i]))
			continue;
		
		OldLooks[i].Restore(Person[i]);
		SetEntityHealth(Person[i], OldHealth[i]);
		SetEntityMoveType(Person[i], MOVETYPE_WALK);
		TeleportEntity(Person[i], OldPos[i], OldAng[i], view_as<float>({0.0, 0.0, 0.0}));
	}
	
	BossData boss = FF2R_GetBossData(Person[0]);
	if(boss)
	{
		SetTarget(Person[0], OldTarget);
		boss.GetAbility("rage_test_targets").SetInt("test settled", 1);
	}
	Tests_Done();
}
