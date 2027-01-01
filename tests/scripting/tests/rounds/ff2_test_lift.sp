/*
	Abilities that lift players: "rage_firework", "rage_pull", "rage_lightning_orb" and "rage_launch"
*/

#pragma semicolon 1
#pragma newdecls required

static int Slot;
static int AirFrames;
static int AirFramesWrong;
static float AirUntil;

public void Steps_ff2_test_lift()
{
	Slot = 29;
	for(int i; i < 4; i++)
	{
		AddStep(Step_LiftPlace);
		AddStep(Step_Lift);
		AddStep(Step_LiftAir);
	}
}

// For the two that pull, an enemy near the boss with nothing in between
static bool Step_LiftPlace()
{
	if(Slot != 30 && Slot != 31)
		return true;
	
	float pos[3], end[3], dir[3], ang[3];
	GetClientAbsOrigin(Boss, pos);
	pos[2] += 10.0;
	bool found;
	for(; ang[1] < 360.0 && !found; ang[1] += 15.0)
	{
		GetAngleVectors(ang, dir, NULL_VECTOR, NULL_VECTOR);
		for(int i; i < 3; i++)
		{
			end[i] = pos[i] + dir[i] * 300.0;
		}
		TR_TraceHullFilter(pos, end, view_as<float>({-25.0, -25.0, 0.0}), view_as<float>({25.0, 25.0, 83.0}), MASK_PLAYERSOLID, Trace_Walls);
		found = !TR_DidHit();
	}
	Check(found, "there is no room near the boss");
	TeleportEntity(FindEnemy(), end, NULL_VECTOR, view_as<float>({0.0, 0.0, 0.0}));
	Wait(1.0);
	return true;
}

// Not the weapons and other things that players wear
static bool Trace_Walls(int entity, int mask)
{
	return !entity;
}

static bool Step_Lift()
{
	AirFrames = 0;
	AirFramesWrong = 0;
	AirUntil = GetGameTime() + 1.0;
	
	// The orb starts where the boss is. From above, it lifts the enemy
	if(Slot == 31)
	{
		float pos[3];
		GetClientAbsOrigin(Boss, pos);
		pos[2] += 100.0;
		TeleportEntity(Boss, pos);
	}
	
	Bosses_UseSlot(Boss, Slot, Slot);
	return true;
}

// Other abilities ask the game if a player stands on the ground
static bool Step_LiftAir()
{
	int client = Slot == 29 ? Boss : FindEnemy();
	if(GetEntPropEnt(client, Prop_Send, "m_hGroundEntity") == -1)
	{
		AirFrames++;
		if(GetEntityFlags(client) & FL_ONGROUND)
			AirFramesWrong++;
	}
	
	if(GetGameTime() < AirUntil)
		return false;
	
	Check(AirFrames > 0, "slot %d lifted nobody", Slot);
	CheckInt(AirFramesWrong, 0, "frames of %d in the air as if on the ground, after slot %d", AirFrames, Slot);
	Slot++;
	Wait(2.0);
	return true;
}
