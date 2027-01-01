/*
	"rage_firework"
*/

#pragma semicolon 1
#pragma newdecls required

static int AirFrames;
static int AirFramesWrong;
static float AirUntil;

public void Steps_ff2_test_firework()
{
	AddStep(Step_Firework);
	AddStep(Step_FireworkAir);
}

static bool Step_Firework()
{
	AirFrames = 0;
	AirFramesWrong = 0;
	AirUntil = GetGameTime() + 1.0;
	Bosses_UseSlot(Boss, 29, 29);
	return true;
}

// Other abilities ask the game if a player stands on the ground
static bool Step_FireworkAir()
{
	if(GetEntPropEnt(Boss, Prop_Send, "m_hGroundEntity") == -1)
	{
		AirFrames++;
		if(GetEntityFlags(Boss) & FL_ONGROUND)
			AirFramesWrong++;
	}
	
	if(GetGameTime() < AirUntil)
		return false;
	
	Check(AirFrames > 0, "the boss wasn't launched");
	CheckInt(AirFramesWrong, 0, "frames of %d in the air as if on the ground", AirFrames);
	Wait(2.0);
	return true;
}
