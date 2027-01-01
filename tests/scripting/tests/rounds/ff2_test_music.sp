/*
	Music of a boss who is made during a round, such as with ff2_makeboss
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_music()
{
	AddStep(Step_MusicMakeBoss);
	AddStep(Step_MusicPlays);
}

static bool Step_MusicMakeBoss()
{
	// As in a round where no music plays yet
	Music_PlaySongToAll();
	
	int special;
	Client(Boss).Cfg.GetInt("special", special);
	int team = GetClientTeam(Boss);
	Bosses_Remove(Boss);
	Bosses_CreateFromSpecial(Boss, special, team);
	Wait(1.0);
	return true;
}

static bool Step_MusicPlays()
{
	char song[PLATFORM_MAX_PATH];
	Client(Boss).Cfg.Get("test music", song, sizeof(song));
	Check(StrContains(song, "gamestartup1") != -1, "the theme didn't start, the last music is \"%s\"", song);
	return true;
}
