enum
{
	Kind_Visible = 0,	// Models and materials
	Kind_Sound,
	Kind_Music			// Large sounds, always last
};

#define MUSIC_SIZE	700000

StringMap FileIds, SetIds;
ArrayList FilePaths;		// Stays for as long as the plugin runs, so a file keeps its number
int FileKind[MAX_FILES], FileBytes[MAX_FILES];
int FileCount;

ArrayList SetNames, SetFiles;	// Emptied at every map end, the numbers stay
int SetVersion;					// Changes when a file was added

void Files_PluginStart()
{
	FileIds = new StringMap();
	SetIds = new StringMap();
	FilePaths = new ArrayList(ByteCountToCells(PLATFORM_MAX_PATH));
	SetNames = new ArrayList(ByteCountToCells(64));
	SetFiles = new ArrayList();
	if(!DirExists(CACHE))
		CreateDirectory(CACHE, 511);
}

void Files_ConfigsExecuted()
{
	if(!Fallback_Works())
		return;

	// The engine refuses files over 16 MB otherwise, and splits our packets too slowly
	Files_AtLeast("net_maxfilesize", 64);
	Files_AtLeast("net_splitrate", 8);
	Files_AtLeast("net_splitpacket_maxrate", 1048576);
}

static void Files_AtLeast(const char[] name, int value)
{
	ConVar cvar = FindConVar(name);
	if(cvar && cvar.IntValue < value)
		cvar.IntValue = value;
}

void Files_MapEnd()
{
	for(int i; i < SetFiles.Length; i++)
	{
		view_as<ArrayList>(SetFiles.Get(i)).Clear();
	}
	SetVersion++;
}

int Files_FindSet(const char[] name, bool create = false)
{
	int set = -1;
	if(!SetIds.GetValue(name, set) && create)
	{
		set = SetNames.PushString(name);
		SetFiles.Push(new ArrayList());
		SetIds.SetValue(name, set);
		Players_NewSet(set);
	}
	return set;
}

int Files_Find(const char[] raw)
{
	char path[PLATFORM_MAX_PATH];
	Files_Clean(raw, path, sizeof(path));
	int file = -1;
	FileIds.GetValue(path, file);
	return file;
}

static void Files_Clean(const char[] raw, char[] path, int length)
{
	strcopy(path, length, raw);
	ReplaceString(path, length, "\\", "/");
	for(int i; path[i]; i++)
	{
		path[i] = CharToLower(path[i]);
	}
}

void Files_GetPath(int file, char[] path, int length)
{
	FilePaths.GetString(file, path, length);
}

// Gives a file a number, -1 if the server doesn't have it
int Files_Register(const char[] raw)
{
	char path[PLATFORM_MAX_PATH];
	Files_Clean(raw, path, sizeof(path));
	int file;
	if(FileIds.GetValue(path, file))
		return file;

	int size = FileSize(raw, true);
	if(size < 1 || FileCount >= MAX_FILES)
	{
		Log(1, "not on this server, or too many files: %s", raw);
		return -1;
	}

	// The engine sends files under their real name, and Linux sees the difference
	file = FileCount++;
	strcopy(path, sizeof(path), raw);
	ReplaceString(path, sizeof(path), "\\", "/");
	FilePaths.PushString(path);
	Files_Clean(raw, path, sizeof(path));
	FileIds.SetValue(path, file);
	FileBytes[file] = size;
	FileKind[file] = !StrContains(path, "models/") || !StrContains(path, "materials/") ? Kind_Visible : size < MUSIC_SIZE ? Kind_Sound : Kind_Music;
	return file;
}

// Gives the place of a small file that isn't needed any more to another one
int Files_Replace(int file, const char[] raw)
{
	if(file < 0)
		return Files_Register(raw);

	char path[PLATFORM_MAX_PATH];
	FilePaths.GetString(file, path, sizeof(path));
	Files_Clean(path, path, sizeof(path));
	FileIds.Remove(path);
	FilePaths.SetString(file, raw);
	Files_Clean(raw, path, sizeof(path));
	FileIds.SetValue(path, file);
	FileBytes[file] = FileSize(raw, true);
	return file;
}

any Native_AddFile(Handle plugin, int params)
{
	char name[64], raw[PLATFORM_MAX_PATH], path[PLATFORM_MAX_PATH];
	GetNativeString(1, name, sizeof(name));
	GetNativeString(2, raw, sizeof(raw));
	Files_Clean(raw, path, sizeof(path));

	if(!Fallback_AddFile(raw))
		return 0;

	// TF2 doesn't take these two while playing, and has no use for them
	int length = strlen(path);
	if(length > 9 && (StrEqual(path[length - 9], ".dx80.vtx") || StrEqual(path[length - 7], ".sw.vtx")))
		return 0;

	int file = Files_Register(raw);
	if(file == -1)
		return 0;

	ArrayList list = SetFiles.Get(Files_FindSet(name, true));
	if(list.FindValue(file) == -1)
	{
		// Sorted by kind, so what everyone sees goes first
		int i = list.Length;
		while(i && FileKind[list.Get(i - 1)] > FileKind[file])
			i--;

		if(i == list.Length)
		{
			list.Push(file);
		}
		else
		{
			list.ShiftUp(i);
			list.Set(i, file);
		}
		SetVersion++;
		Packer_Add(file);
	}
	return 0;
}
