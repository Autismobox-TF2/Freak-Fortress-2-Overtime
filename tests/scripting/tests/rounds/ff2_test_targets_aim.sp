/*
	"targets" of abilities that aim at somebody, and the same abilities without it, which go where the boss looks
*/

#pragma semicolon 1
#pragma newdecls required

static float BeamFrom[3], BeamTo[3];
static int Beams;
static float AttackOff;
static int AttackThinks, AttackHits, AttackPresses;
static char AttackView[64];

public void Steps_ff2_test_targets_aim()
{
	AddStep(Step_Shots);
	AddStep(Step_BeamListed);
	AddStep(Step_BeamBoss);
	AddStep(Step_BallBoss);
	AddStep(Step_Attack);
	AddStep(Step_Attacked);
	AddStep(Step_AttackBoss);
	AddStep(Step_AttackedBoss);
}

static void Use(int slot)
{
	Bosses_UseSlot(Boss, slot, slot);
}

// How many degrees a direction is off from the one to the middle of a player
static float GetOff(const float from[3], const float dir[3], int client)
{
	float pos[3], maxs[3], unit[3];
	GetClientAbsOrigin(client, pos);
	GetEntPropVector(client, Prop_Send, "m_vecMaxs", maxs);
	pos[2] += maxs[2] / 2.0;
	SubtractVectors(pos, from, pos);
	NormalizeVector(pos, pos);
	NormalizeVector(dir, unit);
	float dot = GetVectorDotProduct(pos, unit);
	return dot >= 1.0 ? 0.0 : RadToDeg(ArcCosine(dot));
}

static float GetOffView(const float dir[3])
{
	float ang[3], look[3], unit[3];
	GetClientEyeAngles(Boss, ang);
	GetAngleVectors(ang, look, NULL_VECTOR, NULL_VECTOR);
	NormalizeVector(dir, unit);
	float dot = GetVectorDotProduct(look, unit);
	return dot >= 1.0 ? 0.0 : RadToDeg(ArcCosine(dot));
}

static Action OnBeam(const char[] name, const int[] clients, int count, float delay)
{
	Beams++;
	TE_ReadVector("m_vecStartPoint", BeamFrom);
	TE_ReadVector("m_vecEndPoint", BeamTo);
	BeamFrom[2] += 10.0;	// It is drawn a bit below the eyes
	return Plugin_Continue;
}

static int CountRockets(int client)
{
	int count;
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "tf_projectile_rocket")) != -1)
	{
		float pos[3], ang[3], dir[3];
		GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", pos);
		GetEntPropVector(entity, Prop_Data, "m_angAbsRotation", ang);
		GetAngleVectors(ang, dir, NULL_VECTOR, NULL_VECTOR);
		if((client ? GetOff(pos, dir, client) : GetOffView(dir)) < 2.0)
			count++;
	}
	return count;
}

static void RemoveRockets()
{
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "tf_projectile_rocket")) != -1)
	{
		RemoveEntity(entity);
	}
}

static void LookUp()
{
	// Where nobody is
	TeleportEntity(Boss, NULL_VECTOR, {-80.0, 0.0, 0.0}, NULL_VECTOR);
}

static bool Step_Shots()
{
	LookUp();
	FindListed();
	Use(30);
	Check(CountRockets(Listed[0]) && CountRockets(Listed[1]), "the rockets with \"targets\" don't fly to both players");
	RemoveRockets();
	
	LookUp();
	Use(31);
	CheckInt(CountRockets(0), 1, "rockets that fly where the boss looks without \"targets\"");
	RemoveRockets();
	
	// The first player shoots at the second one and the boss, but not at their own feet
	Client(Boss).Cfg.SetInt("target userid", GetClientUserId(Listed[0]));
	Use(38);
	Check(CountRockets(Listed[1]) && CountRockets(Boss), "the rockets with \"by target\" and \"targets\" don't fly to the other player and the boss");
	int rockets;
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "tf_projectile_rocket")) != -1)
	{
		if(GetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity") == Listed[0])
			rockets++;
	}
	CheckInt(rockets, 2, "rockets that the target shoots with \"by target\" and \"targets\"");
	RemoveRockets();
	
	AddTempEntHook("BeamPoints", OnBeam);
	Use(32);
	Wait(0.2);
	return true;
}

static bool Step_BeamListed()
{
	float dir[3];
	SubtractVectors(BeamTo, BeamFrom, dir);
	Check(Beams > 0, "no beam with \"targets\"");
	Check(GetOff(BeamFrom, dir, Listed[0]) < 5.0, "the beam with \"targets\" is %.1f degrees off", GetOff(BeamFrom, dir, Listed[0]));
	
	Beams = 0;
	Use(33);
	Wait(0.2);
	return true;
}

static bool Step_BeamBoss()
{
	RemoveTempEntHook("BeamPoints", OnBeam);
	float dir[3];
	SubtractVectors(BeamTo, BeamFrom, dir);
	Check(Beams > 0, "no beam without \"targets\"");
	Check(GetOffView(dir) < 5.0, "the beam without \"targets\" is %.1f degrees off", GetOffView(dir));
	
	Use(34);
	CheckBall(Listed[0]);
	Use(34);	// Teleports to the ball, which is removed at the end of the frame
	return true;
}

static bool Step_BallBoss()
{
	Use(35);
	CheckBall(0);
	Use(35);
	return true;
}

// The ball starts in the eyes, turned to where it goes
static void CheckBall(int client)
{
	float eyes[3], pos[3], ang[3], dir[3];
	GetClientEyePosition(Boss, eyes);
	
	int balls;
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "prop_dynamic*")) != -1)
	{
		GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", pos);
		if(GetVectorDistance(eyes, pos) > 1.0)
			continue;
		
		balls++;
		GetEntPropVector(entity, Prop_Data, "m_angAbsRotation", ang);
		GetAngleVectors(ang, dir, NULL_VECTOR, NULL_VECTOR);
		float off = client ? GetOff(eyes, dir, client) : GetOffView(dir);
		Check(off < 2.0, "the ball %s \"targets\" is %.1f degrees off", client ? "with" : "without", off);
	}
	CheckInt(balls, 1, "balls");
}

// The view during the command is what counts for an attack
static void OnBossThink(int client)
{
	float eyes[3], ang[3], dir[3];
	GetClientEyePosition(client, eyes);
	GetClientEyeAngles(client, ang);
	GetAngleVectors(ang, dir, NULL_VECTOR, NULL_VECTOR);
	AttackOff = GetOff(eyes, dir, Listed[0]);
	AttackThinks++;
	if(GetClientButtons(client) & (IN_ATTACK|IN_ATTACK2))
		AttackPresses++;
	
	char buffer[64];
	FormatEx(buffer, sizeof(buffer), "%.0f %.0f, %d", ang[0], ang[1], GetClientButtons(client) & (IN_ATTACK|IN_ATTACK2));
	AttackView = buffer;
}

static Action OnAttacked(int victim, int &attacker, int &inflictor, float &damage, int &type)
{
	if(attacker == Boss)
		AttackHits++;
	
	return Plugin_Continue;
}

static bool Step_Attack()
{
	// In front of the boss, which looks away from there
	float pos[3];
	GetClientAbsOrigin(Boss, pos);
	pos[0] += 50.0;
	TeleportEntity(Listed[0], pos, NULL_VECTOR, {0.0, 0.0, 0.0});
	TeleportEntity(Boss, NULL_VECTOR, {0.0, 180.0, 0.0}, NULL_VECTOR);
	FindListed();
	SetEntityMoveType(Listed[0], MOVETYPE_NONE);
	SDKHook(Boss, SDKHook_PostThink, OnBossThink);
	SDKHook(Listed[0], SDKHook_OnTakeDamage, OnAttacked);
	Use(36);
	Wait(1.3);
	return true;
}

static bool Step_Attacked()
{
	SDKUnhook(Boss, SDKHook_PostThink, OnBossThink);
	SDKUnhook(Listed[0], SDKHook_OnTakeDamage, OnAttacked);
	Check(AttackThinks && AttackOff < 10.0, "the boss attacks %.1f degrees off after %d commands, with the view and buttons %s", AttackOff, AttackThinks, AttackView);
	Check(AttackHits > 0, "the boss didn't hit the player it attacks");
	if(IsPlayerAlive(Listed[0]))
		SetEntityMoveType(Listed[0], MOVETYPE_WALK);
	return true;
}

// Once the attacks of the step before are over
static bool Step_AttackBoss()
{
	Wait(0.5);
	return true;
}

static bool Step_AttackedBoss()
{
	static bool started;
	if(!started)
	{
		started = true;
		TeleportEntity(Boss, NULL_VECTOR, {0.0, 180.0, 0.0}, NULL_VECTOR);
		AttackPresses = 0;
		SDKHook(Boss, SDKHook_PostThink, OnBossThink);
		Use(37);
		Wait(0.7);
		return false;
	}
	
	SDKUnhook(Boss, SDKHook_PostThink, OnBossThink);
	float ang[3];
	GetClientEyeAngles(Boss, ang);
	Check(AttackPresses > 0, "the boss doesn't attack without \"targets\"");
	Check(FloatAbs(FloatAbs(ang[1]) - 180.0) < 1.0, "the boss turned to %.1f during attacks without \"targets\"", ang[1]);
	return true;
}
