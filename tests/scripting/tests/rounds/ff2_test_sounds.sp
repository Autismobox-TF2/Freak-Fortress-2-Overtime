/*
	Sounds of abilities: the one of "special_weighdown", and the song of "rage_music" for a boss without "sound_bgm"
*/

#pragma semicolon 1
#pragma newdecls required

static int WeighdownSounds;
static char RageSong[PLATFORM_MAX_PATH];
static char EndSong[PLATFORM_MAX_PATH];

public void Steps_ff2_test_sounds()
{
	AddStep(Step_SoundsJump);
	AddStep(Step_SoundsWeighdown);
	AddStep(Step_SoundsMusic);
	AddStep(Step_SoundsMusicPlayed);
	AddStep(Step_SoundsEnd);
}

static Action OnSound(int clients[MAXPLAYERS], int &numClients, char sample[PLATFORM_MAX_PATH], int &entity, int &channel, float &volume, int &level, int &pitch, int &flags, char soundEntry[PLATFORM_MAX_PATH], int &seed)
{
	if(StrEqual(sample, "items/gift_drop.wav"))
		WeighdownSounds++;
	else if(StrContains(sample, "gamestartup2") != -1)
		strcopy(RageSong, sizeof(RageSong), sample);
	else if(StrContains(sample, "gamestartup3") != -1)
		strcopy(EndSong, sizeof(EndSong), sample);
	
	return Plugin_Continue;
}

static bool Step_SoundsJump()
{
	float velocity[3];
	velocity[2] = 600.0;
	TeleportEntity(Boss, NULL_VECTOR, NULL_VECTOR, velocity);
	Wait(0.4);
	return true;
}

// As if the boss looks down and crouches in the air
static bool Step_SoundsWeighdown()
{
	AddNormalSoundHook(OnSound);
	WeighdownSounds = 0;
	
	float velocity[3], angles[3];
	angles[0] = 80.0;
	GlobalForward forwar = new GlobalForward("OnPlayerRunCmdPost", ET_Ignore, Param_Cell, Param_Cell, Param_Cell, Param_Array, Param_Array);
	Call_StartForward(forwar);
	Call_PushCell(Boss);
	Call_PushCell(IN_DUCK);
	Call_PushCell(0);
	Call_PushArray(velocity, sizeof(velocity));
	Call_PushArray(angles, sizeof(angles));
	Call_Finish();
	delete forwar;
	
	GetEntPropVector(Boss, Prop_Data, "m_vecAbsVelocity", velocity);
	Check(velocity[2] < -900.0, "the weigh-down didn't start, the speed upwards is %.0f", velocity[2]);
	Check(WeighdownSounds > 0, "the weigh-down has no sound");
	return true;
}

static bool Step_SoundsMusic()
{
	RageSong[0] = 0;
	Bosses_UseSlot(Boss, 30, 30);
	Wait(1.0);
	return true;
}

// Without # in front, TF2 ignores the player's music volume
static bool Step_SoundsMusicPlayed()
{
	CheckString(RageSong, "#ui/gamestartup2.mp3", "song of rage_music");
	
	EndSong[0] = 0;
	Hurt(Boss, FindEnemy(), 1000000.0);
	Wait(0.5);
	return true;
}

// FF2 has to know whose song was playing
static bool Step_SoundsEnd()
{
	RemoveNormalSoundHook(OnSound);
	CheckString(EndSong, "#ui/gamestartup3.mp3", "music at the end of the round");
	return true;
}
