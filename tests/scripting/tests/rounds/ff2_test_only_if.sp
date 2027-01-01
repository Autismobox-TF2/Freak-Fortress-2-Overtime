/*
	"only if" of abilities that a player sets off: first with somebody who doesn't fit, then with a Medic who does
*/

#pragma semicolon 1
#pragma newdecls required

static int Other, Fit;
static int Jar;
static int Stabs;
static int HealthBefore;
static float AimUntil;
static int AimUses;
static float LastDamage;
static float Starts[2][3];	// Where the two players were at first

public void Steps_ff2_test_only_if()
{
	AddStep(Step_Hits);
	AddStep(Step_SenseOther);
	AddStep(Step_SenseFit);
	AddStep(Step_NextHitOther);
	AddStep(Step_NextHitFit);
	AddStep(Step_JarFlies);
	AddStep(Step_JarLands);
	AddStep(Step_JarUbered);
	AddStep(Step_JarFlies);
	AddStep(Step_JarLands);
	AddStep(Step_JarLanded);
	AddStep(Step_Spy);
	AddStep(Step_Stab);
	AddStep(Step_Press);
	AddStep(Step_Stabbed);
	AddStep(Step_Stab);
	AddStep(Step_Press);
	AddStep(Step_Stabbed);
	AddStep(Step_Aim);
	AddStep(Step_Aiming);
	AddStep(Step_Aimed);
	AddStep(Step_Aiming);
	AddStep(Step_AimedUnlucky);
	AddStep(Step_Kills);
}

static void ExpectUses(const char[] ability, int uses, const char[] text)
{
	CheckInt(Uses(ability), uses, text);
}

static void Airblast(int client)
{
	Event event = CreateEvent("object_deflected", true);
	event.SetInt("userid", GetClientUserId(Boss));
	event.SetInt("ownerid", GetClientUserId(client));
	event.SetInt("weaponid", 0);
	event.Fire();
}

static Action OnStabbed(int victim, int &attacker, int &inflictor, float &damage, int &type)
{
	LastDamage = damage;
	return Plugin_Continue;
}

static bool NotTheTwo(int entity, int mask)
{
	return entity != Boss && entity != Other;
}

// A bot doesn't press buttons by itself
static void OnSpyThink(int client)
{
	SetEntProp(client, Prop_Data, "m_nButtons", GetEntProp(client, Prop_Data, "m_nButtons")|IN_ATTACK);
}

static bool Step_Hits()
{
	Other = 0;
	Fit = 0;
	for(int client = 1; client <= MaxClients && !Fit; client++)
	{
		if(!IsLivingEnemy(client))
			continue;
		
		if(Other)
			Fit = client;
		else
			Other = client;
	}
	SetEntProp(Other, Prop_Send, "m_iClass", TFClass_Soldier);
	SetEntProp(Fit, Prop_Send, "m_iClass", TFClass_Medic);
	SetEntityHealth(Other, 1000);
	SetEntityHealth(Fit, 1000);
	GetClientAbsOrigin(Other, Starts[0]);
	GetClientAbsOrigin(Fit, Starts[1]);
	
	Hurt(Other, Boss, 1.0);
	ExpectUses("special_test_hit", 0, "\"special_hit\" with somebody who doesn't fit");
	Hurt(Fit, Boss, 1.0);
	ExpectUses("special_test_hit", 1, "\"special_hit\" with somebody who fits");
	
	Airblast(Other);
	ExpectUses("special_test_blast", 0, "\"special_airblast\" with somebody who doesn't fit");
	Airblast(Fit);
	ExpectUses("special_test_blast", 1, "\"special_airblast\" with somebody who fits");
	
	TF2_AddCondition(Other, TFCond_Ubercharged, 0.5);
	Wait(0.7);
	return true;
}

static bool Step_SenseOther()
{
	ExpectUses("special_test_sense", 0, "\"special_sense\" with somebody who doesn't fit");
	TF2_AddCondition(Fit, TFCond_Ubercharged, 0.5);
	Wait(0.7);
	return true;
}

static bool Step_SenseFit()
{
	ExpectUses("special_test_sense", 1, "\"special_sense\" with somebody who fits");
	
	Bosses_UseSlot(Boss, 30, 30);
	Hurt(Other, Boss, 1.0);
	Wait(0.1);
	return true;
}

static bool Step_NextHitOther()
{
	ExpectUses("special_test_next", 0, "\"rage_next_hit\" with somebody who doesn't fit");
	Hurt(Fit, Boss, 1.0);
	Wait(0.1);
	return true;
}

static bool Step_NextHitFit()
{
	ExpectUses("special_test_next", 1, "\"rage_next_hit\" with somebody who fits");
	ExpectUses("special_test_hit", 1, "\"special_hit\" within the cooldown of the player");
	
	// Without any slots, so its cooldown doesn't start either
	TF2_AddCondition(Fit, TFCond_Ubercharged, 5.0);
	ThrowJar();
	return true;
}

static bool Step_JarUbered()
{
	ExpectUses("special_test_jar", 0, "\"special_jar\" with an invulnerable enemy");
	TF2_RemoveCondition(Fit, TFCond_Ubercharged);
	ThrowJar();
	return true;
}

// It lands on the boss and both of them
static void ThrowJar()
{
	float pos[3];
	GetClientAbsOrigin(Boss, pos);
	TeleportEntity(Other, pos, NULL_VECTOR, {0.0, 0.0, 0.0});
	TeleportEntity(Fit, pos, NULL_VECTOR, {0.0, 0.0, 0.0});
	
	Jar = CreateEntityByName("tf_projectile_jar");
	SetEntPropEnt(Jar, Prop_Send, "m_hThrower", Boss);
	pos[2] += 40.0;
	TeleportEntity(Jar, pos, NULL_VECTOR, NULL_VECTOR);
	Jar = EntIndexToEntRef(Jar);
	Wait(0.1);
}

static bool Step_JarFlies()
{
	ExpectUses("special_test_jar", 0, "\"special_jar\" before it lands");
	RemoveEntity(Jar);
	return true;
}

static bool Step_JarLands()
{
	Wait(0.1);
	return true;
}

static bool Step_JarLanded()
{
	ExpectUses("special_test_jar", 1, "\"special_jar\" with one enemy who fits");
	ExpectUses("special_test_jar_ally", 0, "\"special_jar\" with a boss who doesn't fit");
	
	TF2_SetPlayerClass(Other, TFClass_Spy);
	TF2_RespawnPlayer(Other);
	Stabs = 0;
	Wait(0.5);
	return true;
}

static bool Step_Spy()
{
	FakeClientCommand(Other, "use tf_weapon_knife");
	Wait(1.0);
	return true;
}

// Once with too little health, and once with enough
static bool Step_Stab()
{
	// Both look away from the place behind the boss, which has to be free. The boss can be next to an object of the map
	float pos[3], behind[3], ang[3];
	bool free;
	for(int turn; turn < 16 && !free; turn++)
	{
		pos = Starts[turn / 8];
		ang[1] = turn * 45.0;
		behind = pos;
		behind[0] -= Cosine(DegToRad(ang[1])) * 55.0;
		behind[1] -= Sine(DegToRad(ang[1])) * 55.0;
		TR_TraceHullFilter(pos, behind, {-24.0, -24.0, 20.0}, {24.0, 24.0, 82.0}, MASK_PLAYERSOLID, NotTheTwo);
		free = !TR_DidHit();
	}
	if(!free)
	{
		char solid[64];
		int entity = TR_GetEntityIndex();
		if(entity > 0)
			GetEntityClassname(entity, solid, sizeof(solid));
		Check(false, "no room for a Spy behind the boss at %.0f %.0f %.0f, entity %d %s, started in it %d", pos[0], pos[1], pos[2], entity, solid, TR_StartSolid());
	}
	TeleportEntity(Boss, pos, ang, {0.0, 0.0, 0.0});
	TeleportEntity(Other, behind, ang, {0.0, 0.0, 0.0});
	SetEntityHealth(Other, Stabs ? 1000 : 100);
	LastDamage = -1.0;
	Wait(0.3);
	return true;
}

static bool Step_Press()
{
	SDKHook(Boss, SDKHook_OnTakeDamage, OnStabbed);
	SDKHook(Other, SDKHook_PreThink, OnSpyThink);
	HealthBefore = Client(Boss).Health;
	Wait(0.3);
	return true;
}

static bool Step_Stabbed()
{
	SDKUnhook(Other, SDKHook_PreThink, OnSpyThink);
	SDKUnhook(Boss, SDKHook_OnTakeDamage, OnStabbed);
	
	float pos1[3], pos2[3];
	GetClientAbsOrigin(Boss, pos1);
	GetClientAbsOrigin(Other, pos2);
	float ang1[3], ang2[3];
	GetClientEyeAngles(Boss, ang1);
	GetClientEyeAngles(Other, ang2);
	char weapon[64] = "nothing";
	int active = GetEntPropEnt(Other, Prop_Send, "m_hActiveWeapon");
	if(active != -1)
	{
		GetEntityClassname(active, weapon, sizeof(weapon));
		Format(weapon, sizeof(weapon), "%s (ready in %.2f)", weapon, GetEntPropFloat(active, Prop_Send, "m_flNextPrimaryAttack") - GetGameTime());
	}
	Check(HealthBefore - Client(Boss).Health > 200, "the Spy with %s, %.0f units away, looking at %.0f and the boss at %.0f, didn't backstab the boss, who lost %d health, damage %.0f, conditions %d %d and %d %d", weapon, GetVectorDistance(pos1, pos2), ang2[1], ang1[1], HealthBefore - Client(Boss).Health, LastDamage, GetEntProp(Boss, Prop_Send, "m_nPlayerCond"), GetEntProp(Boss, Prop_Send, "m_nPlayerCondEx"), GetEntProp(Other, Prop_Send, "m_nPlayerCond"), GetEntProp(Other, Prop_Send, "m_nPlayerCondEx"));
	ExpectUses("special_test_stab", Stabs, Stabs ? "\"special_stabbed\" with a Spy who fits" : "\"special_stabbed\" with a Spy who doesn't fit");
	if(!Stabs++)
	{
		Wait(2.5);
	}
	return true;
}

// The player behind the boss aims like a Sniper, and the boss may notice it again at once
static bool Step_Aim()
{
	float eyes[3], pos[3], ang[3];
	GetClientEyePosition(Other, eyes);
	GetClientAbsOrigin(Boss, pos);
	pos[2] += 50.0;
	SubtractVectors(pos, eyes, pos);
	GetVectorAngles(pos, ang);
	TeleportEntity(Other, NULL_VECTOR, ang, {0.0, 0.0, 0.0});
	SetEntProp(Other, Prop_Send, "m_iClass", TFClass_Medic);
	StartAim(2.0);
	return true;
}

static void StartAim(float time)
{
	AimUses = Uses("special_test_sense");
	AimUntil = GetGameTime() + time;
}

static bool Step_Aiming()
{
	TF2_AddCondition(Other, TFCond_Zoomed, 1.0);
	return GetGameTime() >= AimUntil;
}

static bool Step_Aimed()
{
	int uses = Uses("special_test_sense") - AimUses;
	Check(uses >= 6, "\"special_sense\" with somebody who aims for 2 seconds: %d times", uses);
	
	Client(Boss).Cfg.Set("special_sense.only if.chance", "25%");
	StartAim(5.0);
	return true;
}

// Each time it works it is tried again, until it fails once. Trying all the time would be about 6 times
static bool Step_AimedUnlucky()
{
	int uses = Uses("special_test_sense") - AimUses;
	Check(uses < 6, "\"special_sense\" tries its chance again while somebody aims: %d times in 5 seconds", uses);
	TF2_RemoveCondition(Other, TFCond_Zoomed);
	SetEntProp(Other, Prop_Send, "m_iClass", TFClass_Spy);
	return true;
}

static bool Step_Kills()
{
	Hurt(Other, Boss, 5000.0);
	ExpectUses("special_test_streak", 0, "\"special_kill_streak\" with somebody who doesn't fit");
	Hurt(Fit, Boss, 5000.0);
	ExpectUses("special_test_streak", 1, "\"special_kill_streak\" with somebody who fits");
	return true;
}
