/*
	Uses File Stream when it's there, so players get the files of bosses while they play and not while they join.
	Everything of a boss is one set with the boss's file name. Which boss gets picked never depends on it.
*/
#pragma semicolon 1
#pragma newdecls required

#define STREAM_LIBRARY	"filestream"
#define STREAM_LIKELY	4	// Most bosses to send early for a next player
#define STREAM_NEXT		2	// For how many next players
#define VISION_ROME		4

static bool Loaded;
static bool Used;				// Whether it sends the files of this map
static ArrayList Files;			// Files that something asked about, the number of a file is its place
static StringMap FileNumbers;
static StringMap Levels;		// Sets that are needed soon or now
static bool Changed;

void Stream_PluginStart()
{
	Loaded = LibraryExists(STREAM_LIBRARY);
	Files = new ArrayList(ByteCountToCells(PLATFORM_MAX_PATH));
	FileNumbers = new StringMap();
	Levels = new StringMap();
	CreateTimer(5.0, Stream_Timer, _, TIMER_REPEAT);
}

void Stream_LibraryAdded(const char[] name)
{
	if(StrEqual(name, STREAM_LIBRARY))
	{
		Loaded = true;	// Used from the next OnConfigsExecuted on, when the files are added
		Levels.Clear();
		Stream_Changed();
	}
}

void Stream_LibraryRemoved(const char[] name)
{
	if(StrEqual(name, STREAM_LIBRARY))
	{
		Loaded = Used = false;

		// Its vision goes away with it
		for(int client = 1; client <= MaxClients; client++)
		{
			if(IsClientInGame(client))
				Stream_SetVision(client, GetClientTeam(client));
		}
	}
}

// File Stream knows it from here on, not earlier
void Stream_ConfigsExecuted()
{
	Used = Loaded && FileStream_Works();
}

void Stream_MapEnd()
{
	Used = false;
	Levels.Clear();
}

void Stream_PrintStatus()
{
	PrintToServer("'%s' is %sloaded", STREAM_LIBRARY, Loaded ? "" : "not ");
}

// Stays the same for the whole map, also when sending stops halfway
bool Stream_Used()
{
	return Used;
}

// Whether a missing file is still on its way
bool Stream_Sends()
{
	return Stream_Used() && FileStream_Works();
}

// Whether File Stream takes care of the file. It uses the download list itself when it can't send
bool Stream_AddFile(const char[] boss, const char[] file)
{
	if(!Stream_Used())
		return false;

	FileStream_AddFile(boss, file);
	return true;
}

// A number for Stream_HasFile, always below 0
int Stream_GetFile(const char[] file)
{
	int number;
	if(!FileNumbers.GetValue(file, number))
	{
		number = Files.PushString(file);
		FileNumbers.SetValue(file, number);
	}
	return -1 - number;
}

bool Stream_HasFile(int client, int number)
{
	if(!Stream_Used() || number >= 0)
		return true;

	char file[PLATFORM_MAX_PATH];
	Files.GetString(-1 - number, file, sizeof(file));
	return FileStream_HasFile(client, file);
}

public void FileStream_OnSetReady(int client, const char[] set, bool sounds)
{
	if(sounds)
		Music_FilesReady(client);
}

/* Which files are needed when */

// Bosses came, went or can be picked differently. Looked at once for everything that changes together
void Stream_Changed()
{
	if(!Changed && Stream_Used())
	{
		Changed = true;
		RequestFrame(Stream_Update);
	}
}

static Action Stream_Timer(Handle timer)
{
	Stream_Changed();
	return Plugin_Continue;
}

static void Stream_Update()
{
	Changed = false;
	if(!Stream_Used())
		return;

	StringMap levels = new StringMap();
	if(Enabled)
		AddLikely(levels);

	char name[64];
	for(int client = 1; client <= MaxClients; client++)
	{
		if(Client(client).IsBoss && Client(client).Cfg.Get("filename", name, sizeof(name)))
			levels.SetValue(name, FileStream_Now);
	}

	int level, old;
	StringMapSnapshot snap = Levels.Snapshot();
	for(int i; i < snap.Length; i++)
	{
		snap.GetKey(i, name, sizeof(name));
		if(!levels.ContainsKey(name))
			FileStream_SetLevel(name, FileStream_Later);
	}
	delete snap;

	snap = levels.Snapshot();
	for(int i; i < snap.Length; i++)
	{
		snap.GetKey(i, name, sizeof(name));
		levels.GetValue(name, level);
		if(!Levels.GetValue(name, old) || old != level)
			FileStream_SetLevel(name, level);
	}
	delete snap;
	delete Levels;
	Levels = levels;
}

// Only a hint, because the boss is picked at the start of the round and lists can change until then
static void AddLikely(StringMap levels)
{
	int[] players = new int[MaxClients];
	int count = Preference_GetBossQueue(players, STREAM_NEXT, 0);
	char name[64];
	for(int i; i < count; i++)
	{
		ArrayList bosses = Preference_GetLikelyBosses(players[i]);
		for(int a; a < bosses.Length && bosses.Length <= STREAM_LIKELY; a++)
		{
			ConfigMap cfg = Bosses_GetConfig(bosses.Get(a));
			if(cfg && cfg.Get("filename", name, sizeof(name)))
				levels.SetValue(name, FileStream_Soon);
		}
		delete bosses;
	}
}

/* Vision. Disguises and File Stream both use it to show players different models */

// On Halloween and at a full moon File Stream needs the one of Rome too, for as long as someone waits for files.
// Then everyone sees the same model of a disguised Spy, the one that's meant for enemies
bool Stream_NeedsRome()
{
	return Stream_Used() && FileStream_GetVision() == VISION_ROME;
}

void Stream_SetVision(int client, int team)
{
	int flags = Stream_Used() ? FileStream_GetVision(client) : 0;
	if(!(team % 2) && Cvar[DisguiseModels].BoolValue && !Stream_NeedsRome())
		flags |= VISION_ROME;

	if(flags)
	{
		Attrib_Set(client, "vision opt in flags", 406, float(flags));
	}
	else
	{
		Attrib_Remove(client, "vision opt in flags", 406);
	}
}

public void FileStream_OnVision(int client, int &flags)
{
	if(!(GetClientTeam(client) % 2) && Cvar[DisguiseModels].BoolValue && !Stream_NeedsRome())
		flags |= VISION_ROME;
}

public void FileStream_OnVisionUsed(int flag, bool used)
{
	if(flag != VISION_ROME || !Cvar[DisguiseModels].BoolValue || !Stream_Used())
		return;

	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsClientInGame(client))
			continue;

		Stream_SetVision(client, GetClientTeam(client));
		if(TF2_IsPlayerInCondition(client, TFCond_Disguised))
		{
			if(used)
				SetEntProp(client, Prop_Send, "m_nModelIndexOverrides", 0, _, 3);
			Gamemode_UpdateDisguise(client);
		}
	}
}
