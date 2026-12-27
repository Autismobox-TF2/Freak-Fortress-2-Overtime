/*
	Streaming writes to places inside the engine. This decides whether that is safe, and otherwise puts all files
	in the normal download list, so players get them while joining.

	Reasons to stop: a piece of the engine looks different, the server crashed twice while sending, or nobody
	gets files any more. After three maps it tries again.
*/
#define REST_MAPS	3

static bool Works, Checked, Sending;
static bool EngineFits;
static int RestMaps, Crashes;
static char Why[128];
static ArrayList AllFiles;	// Also the ones that streaming leaves out
static ArrayList EarlySets, EarlyFiles;	// Added before it was decided

void Fallback_PluginStart()
{
	AllFiles = new ArrayList(ByteCountToCells(PLATFORM_MAX_PATH));
	EarlySets = new ArrayList(ByteCountToCells(64));
	EarlyFiles = new ArrayList(ByteCountToCells(PLATFORM_MAX_PATH));
	RegServerCmd("filestream_decide", Fallback_DecideCommand, "File Stream uses this itself, after the configs");
	RegServerCmd("filestream_fallback", Fallback_Command, "Stop streaming and use the normal download list, for this map and the next ones");

	// A new version of this plugin starts fresh
	int version = StringToInt(PLUGIN_VERSION) * 10000 + StringToInt(PLUGIN_VERSION[2]) * 100 + StringToInt(PLUGIN_VERSION[4]);
	if(Database_GetState("version") == version)
	{
		RestMaps = Database_GetState("rest");
		Crashes = Database_GetState("crashes");
		if(Database_GetState("sending") && ++Crashes >= 2)
		{
			// Not sure that streaming did it, but a server that keeps crashing is worse than slow joining
			RestMaps = REST_MAPS;
			Crashes = 0;
			Log(0, "the server stopped twice while files were sent, so streaming rests for %d maps", REST_MAPS);
		}
	}

	if(RestMaps)
		strcopy(Why, sizeof(Why), "it went wrong in the last maps, see the log");
	Database_SetState("version", version, true);
	Fallback_Save(true);
}

static void Fallback_Save(bool wait = false)
{
	Database_SetState("rest", RestMaps, wait);
	Database_SetState("crashes", Crashes, wait);
	Database_SetState("sending", Sending, wait);
}

void Fallback_EngineFits(bool fits)
{
	EngineFits = fits;
}

// False until it's decided
bool Fallback_Works()
{
	return Checked && Works;
}

bool Fallback_Decided()
{
	return Checked;
}

// Runs after all configs and before OnConfigsExecuted of any plugin, because those already add files
void Fallback_ConfigsBuffered()
{
	ServerCommand("filestream_decide");
}

static Action Fallback_DecideCommand(int args)
{
	Fallback_Decide();
	return Plugin_Handled;
}

// Once per map. Not before the configs, because filestream_enabled can be in there
void Fallback_Decide()
{
	if(Checked)
		return;

	Checked = true;
	Works = EngineFits && !RestMaps && CvarEnabled.BoolValue;
	if(!Works)
	{
		if(!EngineFits)
			strcopy(Why, sizeof(Why), "the engine looks different than expected, probably because of a TF2 update");
		else if(!CvarEnabled.BoolValue)
			strcopy(Why, sizeof(Why), "filestream_enabled is 0");
		Log(CvarEnabled.BoolValue ? 0 : 1, "not streaming, files go through the normal download list: %s", Why);
	}

	Players_Decided();
	char name[64], path[PLATFORM_MAX_PATH];
	for(int i; i < EarlyFiles.Length; i++)
	{
		EarlySets.GetString(i, name, sizeof(name));
		EarlyFiles.GetString(i, path, sizeof(path));
		Files_Add(name, path);
	}
	EarlySets.Clear();
	EarlyFiles.Clear();
}

void Fallback_AddEarly(const char[] name, const char[] path)
{
	EarlySets.PushString(name);
	EarlyFiles.PushString(path);
}

void Fallback_MapEnd()
{
	if(Checked && RestMaps)
		RestMaps--;

	Checked = false;
	Sending = false;
	AllFiles.Clear();
	EarlySets.Clear();
	EarlyFiles.Clear();
	Fallback_Save();
}

void Fallback_PluginEnd()
{
	Sending = false;
	Fallback_Save(true);
}

// Returns whether to stream the file
bool Fallback_AddFile(const char[] path)
{
	AllFiles.PushString(path);
	if(Fallback_Works())
		return true;

	AddFileToDownloadsTable(path);
	return false;
}

// The database tells the next start whether the server stopped in the middle of sending
void Fallback_Started()
{
	if(!Sending)
	{
		Sending = true;
		Database_SetState("sending", 1);
	}
}

void Fallback_Paused()
{
	if(Sending)
	{
		Sending = false;
		Crashes = 0;
		Fallback_Save();
	}
}

void Fallback_Stop(const char[] reason)
{
	if(!Fallback_Works())
		return;

	Works = false;
	RestMaps = REST_MAPS;
	strcopy(Why, sizeof(Why), reason);
	Fallback_Save();
	Log(0, "streaming stopped, files go through the normal download list from now on: %s", reason);

	// Who joins from now on downloads these while joining, the others at the next map change
	char path[PLATFORM_MAX_PATH];
	for(int i; i < AllFiles.Length; i++)
	{
		AllFiles.GetString(i, path, sizeof(path));
		AddFileToDownloadsTable(path);
	}

	Sender_StopAll("streaming stopped");
	Call_StartForward(ForwardWorks);
	Call_PushCell(false);
	Call_Finish();
}

static Action Fallback_Command(int args)
{
	Fallback_Stop("stopped by hand");
	return Plugin_Handled;
}

void Fallback_GetWhy(char[] buffer, int length)
{
	strcopy(buffer, length, !Checked ? "the configs didn't run yet" : Works ? "works" : Why);
}

any Native_Works(Handle plugin, int params)
{
	return Fallback_Works();
}
