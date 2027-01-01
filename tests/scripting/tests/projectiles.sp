/*
	The values of rockets and grenades that the game doesn't give a name, see freak_fortress_2/projectiles.sp
	A TF2 update can move them, so these tests use real ones: each shot hits a dispenser, and a grenade has to explode in time

	They run one after another during a round, because the game removes everything when the next round begins
*/

#pragma semicolon 1
#pragma newdecls required

#define SHOT_DAMAGE		1370.0	// Nothing in TF2 does this much by itself
#define SHOT_WAIT		1.0
#define FUSE_TIME		0.7
#define FUSE_WAIT		2.0
#define SHOT_ROUNDS		5		// How many rounds may end in the middle of the tests

static const char Shots[][] = { "tf_projectile_rocket", "tf_projectile_sentryrocket", "tf_projectile_energy_ball", "tf_projectile_pipe" };

static int Current;		// Index in Shots, or the number of them for the time of a grenade
static int Rounds;
static int ShotRef = INVALID_ENT_REFERENCE;
static int TargetRef = INVALID_ENT_REFERENCE;
static float ShotAt;
static float Found;
static bool Running;

void Projectiles_Start()
{
	HookEvent("arena_round_start", OnShotsRound, EventHookMode_PostNoCopy);
	HookEvent("teamplay_round_start", OnShotsReset, EventHookMode_PostNoCopy);
}

static void OnShotsRound(Event event, const char[] name, bool dontBroadcast)
{
	if(Running || Current > sizeof(Shots))
		return;
	
	Rounds++;
	Running = true;
	NextShot();
}

static void OnShotsReset(Event event, const char[] name, bool dontBroadcast)
{
	if(Running && Rounds < SHOT_ROUNDS)
		Running = false;
}

static void NextShot()
{
	Found = -1.0;
	
	float pos[3], ang[3], vel[3];
	int owner = -1;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && IsPlayerAlive(client))
			owner = client;
	}
	
	// High above the control point, where nobody is in the way
	int point = FindEntityByClassname(-1, "team_control_point");
	if(point != -1)
		GetEntPropVector(point, Prop_Data, "m_vecAbsOrigin", pos);
	
	pos[2] += 300.0;
	
	bool fuse = Current == sizeof(Shots);
	int shot = CreateEntityByName(fuse ? "tf_projectile_pipe" : Shots[Current]);
	if(owner == -1 || shot == -1)
	{
		Finish(false);
		return;
	}
	
	int team = GetClientTeam(owner);
	SetEntPropEnt(shot, Prop_Send, "m_hOwnerEntity", owner);
	SetEntProp(shot, Prop_Send, "m_iTeamNum", team);
	if(HasEntProp(shot, Prop_Send, "m_hThrower"))
		SetEntPropEnt(shot, Prop_Send, "m_hThrower", owner);
	
	if(!fuse)
	{
		int target = CreateEntityByName("obj_dispenser");
		SetEntProp(target, Prop_Send, "m_iTeamNum", team == 2 ? 3 : 2);
		TeleportEntity(target, pos);
		DispatchSpawn(target);
		SDKHook(target, SDKHook_OnTakeDamage, OnShotHit);
		TargetRef = EntIndexToEntRef(target);
		
		SetEntDataFloat(shot, GetDamageOffset(shot), SHOT_DAMAGE, true);
		pos[2] += 200.0;
		ang[0] = 90.0;
		vel[2] = -1000.0;
	}
	
	TeleportEntity(shot, pos, ang);
	DispatchSpawn(shot);
	if(fuse)
		SetFuse(shot, FUSE_TIME);
	
	TeleportEntity(shot, NULL_VECTOR, NULL_VECTOR, vel);
	
	ShotRef = EntIndexToEntRef(shot);
	ShotAt = GetGameTime();
	RequestFrame(WatchShot, Rounds);
}

static Action OnShotHit(int victim, int &attacker, int &inflictor, float &damage, int &damagetype)
{
	if(inflictor == EntRefToEntIndex(ShotRef) && Found == -1.0)
		Found = damage;
	
	return Plugin_Handled;
}

static void WatchShot(int round)
{
	// The round was over too early, so this shot is done again in the next one
	if(!Running || round != Rounds)
		return;
	
	bool fuse = Current == sizeof(Shots);
	float passed = GetGameTime() - ShotAt;
	bool gone = EntRefToEntIndex(ShotRef) == -1;
	if(fuse && gone)
		Found = passed;
	
	if(Found == -1.0 && passed < (fuse ? FUSE_WAIT : SHOT_WAIT))
	{
		RequestFrame(WatchShot, round);
		return;
	}
	
	Finish(fuse);
}

static void Finish(bool fuse)
{
	if(fuse)
	{
		// The game looks every 0.2 seconds
		Test_Begin("projectiles: time of a grenade");
		Check(Found >= FUSE_TIME - 0.05 && Found <= FUSE_TIME + 0.3, "explodes after %.2f seconds: found %.2f, and -1 is not in %.1f seconds", FUSE_TIME, Found, FUSE_WAIT);
	}
	else
	{
		char name[64];
		FormatEx(name, sizeof(name), "projectiles: damage of %s", Current < sizeof(Shots) ? Shots[Current] : "a grenade");
		Test_Begin(name);
		// An explosion does up to half less to a building, depending on where it is hit
		Check(Found >= SHOT_DAMAGE * 0.5 && Found <= SHOT_DAMAGE + 0.1, "a hit with %.0f damage: found %.2f, and -1 is no hit", SHOT_DAMAGE, Found);
	}
	Test_End();
	
	int target = EntRefToEntIndex(TargetRef);
	if(target != -1)
		RemoveEntity(target);
	
	int shot = EntRefToEntIndex(ShotRef);
	if(shot != -1)
		RemoveEntity(shot);
	
	Current++;
	if(Current <= sizeof(Shots))
	{
		NextShot();
		return;
	}
	
	Running = false;
	Test_Write("DONE abilities");
}
