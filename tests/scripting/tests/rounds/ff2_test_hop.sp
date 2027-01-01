/*
	"rage_hop"
*/

#pragma semicolon 1
#pragma newdecls required

static int HopFrames;
static int HopFramesWrong;
static float HopUntil;

public void Steps_ff2_test_hop()
{
	AddStep(Step_Hop);
	AddStep(Step_HopAir);
}

static bool Step_Hop()
{
	HopFrames = 0;
	HopFramesWrong = 0;
	HopUntil = GetGameTime() + 2.5;
	Bosses_UseSlot(Boss, 29, 29);
	return true;
}

// In the air, the boss can't count as standing on the ground, or the next jump begins there
static bool Step_HopAir()
{
	if(GetEntPropEnt(Boss, Prop_Send, "m_hGroundEntity") == -1)
	{
		HopFrames++;
		if(GetEntityFlags(Boss) & FL_ONGROUND)
			HopFramesWrong++;
	}
	
	if(GetGameTime() < HopUntil)
		return false;
	
	Check(HopFrames > 0, "the boss didn't jump");
	CheckInt(HopFramesWrong, 0, "frames of %d in the air as if on the ground", HopFrames);
	Wait(1.5);
	return true;
}
