#define WORDS		(MAX_FILES / 32)

#define MARKER_WAIT	5000	// Milliseconds

enum
{
	Filter_All = 0,
	Filter_NoSounds,
	Filter_Nothing
};

static int Has[LINKS][WORDS];
static int HasUser[LINKS];			// The bits belong to this user id
static int Level[LINKS][MAX_SETS];
static int LevelAll[MAX_SETS];
static int DoneVersion[LINKS][MAX_SETS];	// SetVersion at which the player had the whole set
static int Filter[LINKS];
static bool Known[LINKS];			// What the player has from earlier visits is loaded
static int NextFile[LINKS], NextLevel[LINKS];
static bool Dirty[LINKS];
static int FileLevel[LINKS];
static int Fails[LINKS], Got[LINKS];
static int PauseUntil[LINKS], StillSince[LINKS];	// In milliseconds, only to be compared by subtracting
static int Asked[LINKS];			// Settings that the player still has to answer about
static bool Proven;					// A player got a file since the server started
static int Refusals;

// The markers are small files that only this player has, one in every folder. When all are still there, so are the other files
static const char MarkerFolders[][] = {"materials", "models", "sound"};
static char Marker[LINKS][64];
static int MarkerFile[LINKS][sizeof(MarkerFolders)];	// Place in the list of files + 1
static int MarkerUntil[LINKS];				// 0 when no answer is awaited
static int MarkerSent[LINKS];				// How many
static bool Uploads[LINKS];
static ArrayList Pending;			// What still has to be written to the database: account, file

void Players_PluginStart()
{
	Pending = new ArrayList(2);
	RegServerCmd("filestream_forget", Players_Forget, "<name or #userid>: send a player all files again");
	CreateTimer(5.0, Players_Save, _, TIMER_REPEAT);
	CreateTimer(0.25, Players_Quarter, _, TIMER_REPEAT);
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			Players_PutInServer(client);
	}
}

static int ModelSeen[MAXPLAYERS + 1][MAX_FILES], ModelVersion[MAXPLAYERS + 1] = {1, ...};	// Remembers Players_HasModel
static bool HasAll[LINKS];			// Got everything with the normal download list

static bool HasFile(int link, int file)
{
	return HasAll[link] || (Has[link][file >> 5] & (1 << (file & 31))) != 0;
}

static void SetFile(int link, int file)
{
	Has[link][file >> 5] |= 1 << (file & 31);
}

static bool IsLink(int link)
{
	return link > MAXPLAYERS || (IsClientInGame(link) && !IsFakeClient(link));
}

static void ModelsChanged()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		ModelVersion[client]++;
	}
	StandIns_Changed();
}

void Players_PutInServer(int link)
{
	if(link <= MAXPLAYERS && IsFakeClient(link))
		return;

	int user = link > MAXPLAYERS ? link : GetClientUserId(link);
	Dirty[link] = true;
	NextFile[link] = -1;
	PauseUntil[link] = GetSysTickCount() + 1000;
	Fails[link] = 0;
	for(int set; set < MAX_SETS; set++)
	{
		Level[link][set] = 0;
		DoneVersion[link][set] = -1;
	}

	if(HasUser[link] != user)
	{
		HasUser[link] = user;
		Known[link] = link > MAXPLAYERS || !Db;
		Filter[link] = Filter_All;
		Marker[link][0] = 0;
		Sender_ForgetSpeed(link);
		StillSince[link] = GetSysTickCount() - 1000;
		MarkerUntil[link] = 0;
		MarkerSent[link] = 0;
		Uploads[link] = true;
		Got[link] = 0;
		for(int i; i < WORDS; i++)
		{
			Has[link][i] = 0;
		}

		if(!Known[link])
			Load(link);
	}

	HasAll[link] = Fallback_Decided() && !Fallback_Works();
	Sender_Attach(link);
	ModelsChanged();
	if(link <= MAXPLAYERS)
	{
		// Nothing goes out before the answers. A game that never answers gets its files after a while
		Asked[link] = 2;
		PauseUntil[link] = GetSysTickCount() + 10000;
		QueryClientConVar(link, "cl_allowdownload", Players_Setting);
		QueryClientConVar(link, "cl_downloadfilter", Players_Setting);
	}
}

// Whoever came before the configs ran
void Players_Decided()
{
	for(int link; link < LINKS; link++)
	{
		HasAll[link] = !Fallback_Works();
	}
	ModelsChanged();
}

void Players_Disconnect(int client)
{
	StandIns_Left(client);
	StillSince[client] = GetSysTickCount() - 1000;
}

void Players_MapEnd()
{
	for(int set; set < MAX_SETS; set++)
	{
		LevelAll[set] = 0;
	}
	MarkerClean();

	for(int link; link < LINKS; link++)
	{
		Dirty[link] = true;
		NextFile[link] = -1;
	}
	Refusals = 0;
}

static void Players_Setting(QueryCookie cookie, int client, ConVarQueryResult result, const char[] name, const char[] value, any data)
{
	if(Asked[client] && !--Asked[client] && !Fails[client])
		PauseUntil[client] = GetSysTickCount();

	if(result != ConVarQuery_Okay)
		return;

	int filter = Filter_All;
	if(StrEqual(name, "cl_allowdownload"))
	{
		if(!StringToInt(value))
			filter = Filter_Nothing;
	}
	else if(StrEqual(value, "nosounds"))
	{
		filter = Filter_NoSounds;
	}
	else if(StrEqual(value, "none") || StrEqual(value, "mapsonly"))
	{
		filter = Filter_Nothing;
	}

	if(filter > Filter[client])
	{
		Filter[client] = filter;
		if(filter == Filter_Nothing)
			HasAll[client] = false;
		Dirty[client] = true;
		Log(1, "%N doesn't want %s", client, filter == Filter_Nothing ? "downloads" : "sounds");
	}
}

static void Load(int client)
{
	int account = GetSteamAccountID(client, false);
	if(!account)
	{
		Known[client] = true;
		return;
	}

	char query[256];
	FormatEx(query, sizeof(query), "SELECT marker, uploads FROM player WHERE account = %d", account);
	Db.Query(Loaded, query, GetClientUserId(client));
}

static void Loaded(Database db, DBResultSet results, const char[] error, int user)
{
	int client = GetClientOfUserId(user);
	if(!client)
		return;

	if(results && results.FetchRow())
	{
		results.FetchString(0, Marker[client], sizeof(Marker[]));
		Uploads[client] = view_as<bool>(results.FetchInt(1));
		MarkerSent[client] = sizeof(MarkerFolders);
		char query[256];
		FormatEx(query, sizeof(query), "SELECT path FROM has JOIN file ON file.id = has.file WHERE account = %d", GetSteamAccountID(client, false));
		Db.Query(LoadedFiles, query, user);
		return;
	}

	if(!results)
		Log(0, "the database gives an error: %s", error);
	Known[client] = true;
}

static void LoadedFiles(Database db, DBResultSet results, const char[] error, int user)
{
	int client = GetClientOfUserId(user);
	if(!client)
		return;

	int count;
	char path[PLATFORM_MAX_PATH];
	while(results && results.FetchRow())
	{
		results.FetchString(0, path, sizeof(path));
		int file = Files_Register(path);
		if(file != -1)
		{
			SetFile(client, file);
			count++;
		}
	}

	if(count && Uploads[client] && AskMarker(client))
		return;

	Known[client] = Dirty[client] = true;
	Log(1, "%N should have %d files of the last visit, not checked", client, count);
	ModelsChanged();
}

static bool AskMarker(int client)
{
	if(!Marker[client][0])
		return false;

	MarkerDelete(client);
	char path[PLATFORM_MAX_PATH];
	for(int i; i < sizeof(MarkerFolders); i++)
	{
		FormatEx(path, sizeof(path), "%s/%s", MarkerFolders[i], Marker[client]);
		if(!Sender_Request(client, path))
			return false;
	}

	MarkerUntil[client] = (GetSysTickCount() + MARKER_WAIT) | 1;
	return true;
}

static void MarkerDelete(int client)
{
	char path[PLATFORM_MAX_PATH];
	for(int i; i < sizeof(MarkerFolders); i++)
	{
		FormatEx(path, sizeof(path), "download/%s/%s", MarkerFolders[i], Marker[client]);
		if(FileExists(path))
			DeleteFile(path);
		if(FileExists(path[9]))
			DeleteFile(path[9]);
	}
}

static bool MarkerInUse(const char[] name)
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientConnected(client) && HasUser[client] == GetClientUserId(client) && StrEqual(name, Marker[client]))
			return true;
	}
	return false;
}

// Of players who left halfway
static void MarkerClean()
{
	char folder[PLATFORM_MAX_PATH], name[PLATFORM_MAX_PATH];
	for(int i; i < sizeof(MarkerFolders) * 2; i++)
	{
		FormatEx(folder, sizeof(folder), "%s%s", i % 2 ? "download/" : "", MarkerFolders[i / 2]);
		DirectoryListing dir = OpenDirectory(folder);
		if(!dir)
			continue;

		ArrayList old = new ArrayList(ByteCountToCells(PLATFORM_MAX_PATH));
		FileType type;
		while(dir.GetNext(name, sizeof(name), type))
		{
			if(type == FileType_File && strlen(name) == 21 && name[0] == 'm' && IsHex(name[1], 16) && StrEqual(name[17], ".txt") && !MarkerInUse(name))
				old.PushString(name);
		}
		delete dir;

		for(int a; a < old.Length; a++)
		{
			old.GetString(a, name, sizeof(name));
			Format(name, sizeof(name), "%s/%s", folder, name);
			DeleteFile(name);
		}
		delete old;
	}
}

bool IsHex(const char[] text, int length)
{
	for(int i; i < length; i++)
	{
		if(!IsCharNumeric(text[i]) && (text[i] < 'a' || text[i] > 'f'))
			return false;
	}
	return true;
}

static bool MarkerThere(int client)
{
	char path[PLATFORM_MAX_PATH];
	for(int i; i < sizeof(MarkerFolders); i++)
	{
		FormatEx(path, sizeof(path), "download/%s/%s", MarkerFolders[i], Marker[client]);
		if(!FileExists(path) && !FileExists(path[9]))
			return false;
	}
	return true;
}

static void Forget(int client)
{
	for(int i; i < WORDS; i++)
	{
		Has[client][i] = 0;
	}
	for(int set; set < MAX_SETS; set++)
	{
		DoneVersion[client][set] = 0;
	}
	MarkerSent[client] = 0;		// With the same names, so no old ones stay behind
	Dirty[client] = true;

	int account = GetSteamAccountID(client, false);
	for(int i = Pending.Length - 1; i >= 0; i--)
	{
		if(Pending.Get(i, 0) == account)
			Pending.Erase(i);
	}

	char query[128];
	FormatEx(query, sizeof(query), "DELETE FROM has WHERE account = %d", account);
	Db.Query(Database_Ignore, query);
	FormatEx(query, sizeof(query), "DELETE FROM player WHERE account = %d", account);
	Db.Query(Database_Ignore, query);
	ModelsChanged();
}

static Action Players_Forget(int args)
{
	char arg[64];
	GetCmdArgString(arg, sizeof(arg));
	int client = args ? FindTarget(0, arg, true, false) : -1;
	if(client < 1)
	{
		PrintToServer("[File Stream] filestream_forget <name or #userid>");
	}
	else if(!Db)
	{
		PrintToServer("[File Stream] There's no database");
	}
	else
	{
		Forget(client);
		PrintToServer("[File Stream] %N gets all files again", client);
	}
	return Plugin_Handled;
}

static void MarkerDone(int client, bool there)
{
	MarkerUntil[client] = 0;
	MarkerDelete(client);
	int account = GetSteamAccountID(client, false);
	char query[256];
	if(!Known[client])
	{
		// Known from an earlier visit
		Known[client] = Dirty[client] = true;
		if(!there)
		{
			Log(1, "%N doesn't have the files of the last visit any more", client);
			Forget(client);
		}
		else
		{
			Log(1, "%N still has the files of the last visit, %d missing now", client, Players_Missing(client));
		}
		ModelsChanged();
		return;
	}

	// Just sent, so it must be there. A game that doesn't give it has uploads turned off
	Uploads[client] = there;
	Log(1, "%N %s", client, there ? "can be asked for files" : "gives no files back, so the list of the last visit is trusted");
	FormatEx(query, sizeof(query), "REPLACE INTO player (account, marker, uploads, seen) VALUES (%d, '%s', %d, %d)", account, Marker[client], there, GetTime());
	Db.Query(Database_Ignore, query);
}

static Action Players_Save(Handle timer)
{
	if(!Db || !Pending.Length)
		return Plugin_Continue;

	Transaction all = new Transaction();
	char path[PLATFORM_MAX_PATH], safe[PLATFORM_MAX_PATH * 2 + 1], query[1024];
	for(int i; i < Pending.Length; i++)
	{
		Files_GetPath(Pending.Get(i, 1), path, sizeof(path));
		Db.Escape(path, safe, sizeof(safe));
		FormatEx(query, sizeof(query), "INSERT OR IGNORE INTO file (path) VALUES ('%s')", safe);
		all.AddQuery(query);
		FormatEx(query, sizeof(query), "INSERT OR IGNORE INTO has SELECT %d, id FROM file WHERE path = '%s'", Pending.Get(i, 0), safe);
		all.AddQuery(query);
	}
	Pending.Clear();
	Db.Execute(all, _, SaveFailed);
	return Plugin_Continue;
}

static void SaveFailed(Database db, any data, int numQueries, const char[] error, int failIndex, any[] queryData)
{
	Log(0, "the database gives an error: %s", error);
}

static Action Players_Quarter(Handle timer)
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!MarkerUntil[client] || !IsClientInGame(client) || HasUser[client] != GetClientUserId(client))
			continue;

		bool there = MarkerThere(client);
		if(there || GetSysTickCount() - MarkerUntil[client] > 0)
			MarkerDone(client, there);
	}
	return Plugin_Continue;
}

static int LevelOf(int link, int set)
{
	return Level[link][set] > LevelAll[set] ? Level[link][set] : LevelAll[set];
}

static bool Wants(int link, int file)
{
	return !HasFile(link, file) && (Filter[link] == Filter_All || (Filter[link] == Filter_NoSounds && FileKind[file] == Kind_Visible));
}

// Finds the most urgent file. Every choice starts from what is needed at this moment
static void Choose(int link)
{
	Dirty[link] = false;
	NextFile[link] = -1;
	NextLevel[link] = 0;
	if(Filter[link] == Filter_Nothing)
		return;

	for(int level = FileStream_Always; level >= FileStream_Later; level--)
	{
		int best = Kind_Music + 1;
		for(int set; set < SetFiles.Length; set++)
		{
			if(DoneVersion[link][set] == SetVersion || LevelOf(link, set) != level)
				continue;

			ArrayList list = SetFiles.Get(set);
			int length = list.Length;
			bool found;
			for(int i; i < length; i++)
			{
				int file = list.Get(i);
				if(!Wants(link, file))
					continue;

				found = true;
				if(FileKind[file] < best)
				{
					best = FileKind[file];
					NextFile[link] = file;
					NextLevel[link] = level;
				}
				break;
			}

			if(!found)
				DoneVersion[link][set] = SetVersion;
			else if(best == Kind_Visible || level == FileStream_Later)
				return;
		}

		if(NextFile[link] != -1)
			return;
	}
}

int Players_Next(int link)
{
	if(!Known[link] || PauseUntil[link] - GetSysTickCount() > 0 || !Fallback_Works() || (link <= MAXPLAYERS && !IsClientInGame(link)))
		return -1;

	if(Dirty[link])
		Choose(link);

	if(NextFile[link] != -1 && NextLevel[link] == FileStream_Later && CvarLater.IntValue < 1)
		return -1;

	FileLevel[link] = NextLevel[link];
	return NextFile[link];
}

bool Players_Urgent(int link)
{
	return (L[link].File == -1 ? NextLevel[link] : FileLevel[link]) >= FileStream_Now;
}

int Players_Missing(int link)
{
	int count;
	for(int set; set < SetFiles.Length; set++)
	{
		ArrayList list = SetFiles.Get(set);
		for(int i; i < list.Length; i++)
		{
			if(!HasFile(link, list.Get(i)))
				count++;
		}
	}
	return count;
}

void Players_CantStart(int link)
{
	char name[64];
	GetName(link, name, sizeof(name));
	Log(0, "%s: can't start sending, the engine still uses the connection for something else", name);
}

static void GetName(int link, char[] name, int length)
{
	if(link <= MAXPLAYERS && IsClientConnected(link))
		FormatEx(name, length, "%N", link);
	else
		FormatEx(name, length, "link %d", link);
}

void Players_Got(int link, int file, float time, int sent, int restarts)
{
	char name[64], path[PLATFORM_MAX_PATH];
	GetName(link, name, sizeof(name));
	Files_GetPath(file, path, sizeof(path));
	bool client = link <= MAXPLAYERS;
	Log(2, "%s got %s: %d KB, sent as %d KB in %.2f s = %.0f KB/s, ping %.0f ms, restarts %d, level %d", name, path, FileBytes[file] / 1024, sent / 1024, time,
		sent / 1024.0 / time, client ? GetClientLatency(link, NetFlow_Outgoing) * 1000.0 : 0.0, restarts, FileLevel[link]);

	if(client && Marker[link][0] && StrContains(path, Marker[link]) != -1)
	{
		Dirty[link] = true;
		if(++MarkerSent[link] < sizeof(MarkerFolders))
			SendMarker(link);
		else
			CreateTimer(0.5, Players_AskAgain, GetClientUserId(link), TIMER_FLAG_NO_MAPCHANGE);
		return;
	}

	SetFile(link, file);
	Proven = true;
	Got[link]++;
	Fails[link] = 0;
	Refusals = 0;
	Dirty[link] = true;
	if(client && Db && GetSteamAccountID(link, false))
	{
		int index = Pending.Push(GetSteamAccountID(link, false));
		Pending.Set(index, file, 1);
	}
	Players_CheckSets(link, file);
}

static void Players_CheckSets(int link, int file)
{
	char name[64];
	for(int set; set < SetFiles.Length; set++)
	{
		ArrayList list = SetFiles.Get(set);
		if(list.FindValue(file) == -1)
			continue;

		bool sounds = FileKind[file] != Kind_Visible;
		if(!HasWholeSet(link, set, sounds))
			continue;

		ModelsChanged();
		SetNames.GetString(set, name, sizeof(name));
		Call_StartForward(ForwardReady);
		Call_PushCell(link);
		Call_PushString(name);
		Call_PushCell(HasWholeSet(link, set, true));
		Call_Finish();
	}
}

static bool HasWholeSet(int link, int set, bool sounds)
{
	if(HasAll[link])
		return true;

	ArrayList list = SetFiles.Get(set);
	for(int i; i < list.Length; i++)
	{
		int file = list.Get(i);
		if(!sounds && FileKind[file] != Kind_Visible)
			break;

		if(!HasFile(link, file))
			return false;
	}
	return Known[link] || !list.Length;
}

void Players_Refused(int link, int file)
{
	char path[PLATFORM_MAX_PATH];
	Files_GetPath(file, path, sizeof(path));
	Log(0, "the engine refuses %s, so it goes in the normal download list", path);
	AddFileToDownloadsTable(path);
	for(int i; i < LINKS; i++)
	{
		SetFile(i, file);
	}
	Dirty[link] = true;
	if(++Refusals >= 10)
		Fallback_Stop("the engine refuses all files");
}

// Sending ended before there was nothing left to send, or a single file was broken off
void Players_Stopped(int link, int file, const char[] reason, bool ended = true)
{
	char name[64], path[PLATFORM_MAX_PATH];
	GetName(link, name, sizeof(name));
	Dirty[link] = true;
	if(file != -1)
		Files_GetPath(file, path, sizeof(path));

	if(!ended)
	{
		Log(2, "%s: %s broken off, %s", name, path, reason);
		return;
	}

	if(L[link].Files || file != -1)
		Log(1, "%s: stopped (%s), %d files, %d KB. Packets %d, lost %d, restarts %d, incomplete %d%s%s", name, reason, L[link].Files, L[link].Bytes / 1024,
			L[link].Sent, L[link].Lost, L[link].Restarts, L[link].Incomplete, file == -1 ? "" : ", unfinished ", path);

	if(StrEqual(reason, "done"))
	{
		SendMarker(link);
		return;
	}

	bool failed = StrEqual(reason, "nothing arrived for ten seconds") || StrEqual(reason, "too many restarts") || StrEqual(reason, "no answer") || StrEqual(reason, "the engine keeps the last file");
	if(!failed || (link <= MAXPLAYERS && (!IsClientInGame(link) || IsClientTimingOut(link))))
		return;

	Fails[link]++;
	PauseUntil[link] = GetSysTickCount() + 5000 * Fails[link];
	Log(0, "%s: sending failed %d times in a row (%s)", name, Fails[link], reason);
	if(Fails[link] < 3)
		return;

	// Something is wrong with this player's connection, or with streaming itself
	PauseUntil[link] = GetSysTickCount() + 120000;
	int broken, fine;
	for(int i = 1; i < LINKS; i++)
	{
		if(Fails[i] >= 3 && L[i].Chan)
			broken++;
		else if(L[i].Chan && IsLink(i) && (Got[i] || (Known[i] && !Players_Missing(i))))
			fine++;
	}

	// One bad connection says nothing when others got their files before
	if(broken > fine && (broken > 1 || !Proven))
		Fallback_Stop("players don't get their files");
}

// After everything else, so it proves that the rest is there
static void SendMarker(int client)
{
	if(client > MAXPLAYERS || !Db || MarkerSent[client] >= sizeof(MarkerFolders) || !Got[client] || MarkerUntil[client] || !GetSteamAccountID(client, false))
		return;

	if(!Marker[client][0])
		FormatEx(Marker[client], sizeof(Marker[]), "m%08x%08x.txt", GetURandomInt(), GetURandomInt());

	int folder = MarkerSent[client];
	if(!DirExists(MarkerFolders[folder]))
		CreateDirectory(MarkerFolders[folder], 509);

	char path[PLATFORM_MAX_PATH];
	FormatEx(path, sizeof(path), "%s/%s", MarkerFolders[folder], Marker[client]);
	File file = OpenFile(path, "wb");
	if(!file)
		return;

	file.WriteLine(Marker[client]);
	delete file;
	int id = Files_Replace(MarkerFile[client][folder] - 1, path);
	if(id == -1)
		return;

	MarkerFile[client][folder] = id + 1;
	NextFile[client] = id;
	NextLevel[client] = FileStream_Soon;	// Files for later can be turned off, but not this one
	Dirty[client] = false;
}

static Action Players_AskAgain(Handle timer, int user)
{
	int client = GetClientOfUserId(user);
	if(client && IsClientInGame(client))
		AskMarker(client);
	return Plugin_Stop;
}

// Whether a jerk would be seen: only while a living player walks during a round
bool Players_Notices(int client)
{
	if(client > MaxClients || !IsClientInGame(client) || !IsPlayerAlive(client) || GetClientTeam(client) < 2)
		return false;

	float speed[3];
	GetEntPropVector(client, Prop_Data, "m_vecAbsVelocity", speed);
	const int keys = IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP|IN_DUCK|IN_ATTACK|IN_ATTACK2|IN_ATTACK3;
	if((GetClientButtons(client) & keys) || !(GetEntityFlags(client) & FL_ONGROUND) || GetVectorLength(speed) > 1.0)
		StillSince[client] = GetSysTickCount();

	return GetSysTickCount() - StillSince[client] < 500;
}

void Players_Frame()
{
	static int version;
	if(version != SetVersion)
	{
		version = SetVersion;
		for(int link; link < LINKS; link++)
		{
			Dirty[link] = true;
		}
		Files_Settings();
		StandIns_NewFiles();
		ModelsChanged();
	}
}

any Native_SetLevel(Handle plugin, int params)
{
	char name[64];
	GetNativeString(1, name, sizeof(name));
	int level = GetNativeCell(2);
	int client = GetNativeCell(3);
	int set = Files_FindSet(name, true);
	if(set == -1)
		return 0;

	if(level < FileStream_Later || level > FileStream_Always || client < 0 || client > MaxClients)
		return ThrowNativeError(SP_ERROR_NATIVE, "Wrong level or client");

	Players_SetLevel(set, level, client);
	return 0;
}

void Players_SetLevel(int set, int level, int client)
{
	if(client)
		Level[client][set] = level;
	else
		LevelAll[set] = level;

	ModelsChanged();
	ArrayList list = SetFiles.Get(set);
	for(int link = 1; link < LINKS; link++)
	{
		if(client && link != client)
			continue;

		Dirty[link] = true;
		int file = L[link].File;
		if(file == -1)
			continue;

		// The file on its way may not be needed any more
		if(level < FileLevel[link] && list.FindValue(file) != -1)
			FileLevel[link] = level;

		if(level < FileStream_Now || FileLevel[link] >= level)
			continue;

		if(list.FindValue(file) != -1)
		{
			FileLevel[link] = level;
			continue;
		}

		// Finishing a small rest is quicker than starting it over later
		Choose(link);
		if(NextLevel[link] > FileLevel[link] && L[link].Total - L[link].Confirmed > 1200)
		{
			L[link].Quiet = 0;
			L[link].Drop = true;
		}
	}
}

any Native_HasSet(Handle plugin, int params)
{
	char name[64];
	GetNativeString(2, name, sizeof(name));
	int client = GetNativeCell(1);
	int set = Files_FindSet(name);
	return set == -1 || IsFakeClient(client) || HasWholeSet(client, set, GetNativeCell(3));
}

any Native_HasFile(Handle plugin, int params)
{
	char path[PLATFORM_MAX_PATH];
	GetNativeString(2, path, sizeof(path));
	int client = GetNativeCell(1);
	int file = Files_Find(path);
	return file == -1 || IsFakeClient(client) || HasFile(client, file);
}

// Whether the player misses models of a set with this level or more
bool Players_LacksModels(int client, int level)
{
	if(HasAll[client])
		return false;

	for(int set; set < SetFiles.Length; set++)
	{
		if(DoneVersion[client][set] != SetVersion && LevelOf(client, set) >= level && !HasWholeSet(client, set, false))
			return true;
	}
	return false;
}

// Whether a model can be shown, so with its materials
bool Players_HasModel(int client, int file)
{
	if(HasAll[client])
		return true;

	int have = ModelSeen[client][file];
	if(have >> 1 == ModelVersion[client])
		return view_as<bool>(have & 1);

	bool has;
	if(HasFile(client, file))
	{
		for(int set; set < SetFiles.Length && !has; set++)
		{
			ArrayList list = SetFiles.Get(set);
			has = list.FindValue(file) != -1 && HasWholeSet(client, set, false);
		}
	}
	ModelSeen[client][file] = ModelVersion[client] << 1 | view_as<int>(has);
	return has;
}

bool Players_HasFile(int client, int file)
{
	return HasFile(client, file);
}
