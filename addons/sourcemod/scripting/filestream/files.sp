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

ArrayList SetNames, SetFiles;	// Emptied at every map end
int SetVersion;					// Changes when a file was added

static int Largest;				// In bytes, of the files of this map
static ArrayList Folders;		// In tf/custom
static int PackTime;			// When a .vpk in tf/custom changed last

void Files_PluginStart()
{
	FileIds = new StringMap();
	SetIds = new StringMap();
	FilePaths = new ArrayList(ByteCountToCells(PLATFORM_MAX_PATH));
	SetNames = new ArrayList(ByteCountToCells(64));
	SetFiles = new ArrayList();
	Folders = new ArrayList(ByteCountToCells(PLATFORM_MAX_PATH));
	Files_MapStart();
	if(!DirExists(CACHE))
		CreateDirectory(CACHE, 511);
}

// What a file's change time can come from
void Files_MapStart()
{
	Folders.Clear();
	PackTime = 0;
	DirectoryListing dir = OpenDirectory("custom");
	if(!dir)
		return;

	char name[PLATFORM_MAX_PATH];
	FileType type;
	while(dir.GetNext(name, sizeof(name), type))
	{
		if(type == FileType_Directory && name[0] != '.')
		{
			Format(name, sizeof(name), "custom/%s", name);
			Folders.PushString(name);
		}
		else if(type == FileType_File && StrContains(name, ".vpk", false) != -1)
		{
			Format(name, sizeof(name), "custom/%s", name);
			int time = GetFileTime(name, FileTime_LastChange);
			if(time > PackTime)
				PackTime = time;
		}
	}
	delete dir;
}

// Another number when the file changed, wherever it is
int Files_Changed(const char[] path)
{
	char other[PLATFORM_MAX_PATH];
	int sum = PackTime;
	if(FileExists(path))
		sum = sum * 31 + GetFileTime(path, FileTime_LastChange);

	for(int i; i < Folders.Length; i++)
	{
		Folders.GetString(i, other, sizeof(other));
		Format(other, sizeof(other), "%s/%s", other, path);
		if(FileExists(other))
			sum = sum * 31 + GetFileTime(other, FileTime_LastChange);
	}
	return sum;
}

// Also when files came later than the configs
void Files_Settings()
{
	if(!Largest || !Fallback_Works())
		return;

	// The engine refuses larger files. This counts for what players send to the server too, so not more than needed
	Files_AtLeast("net_maxfilesize", (Largest + 1048575) / 1048576);

	// Otherwise the engine splits our packets too slowly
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
		delete view_as<ArrayList>(SetFiles.Get(i));
	}
	SetFiles.Clear();
	SetNames.Clear();
	SetIds.Clear();
	Largest = 0;
	SetVersion++;
}

// -1 when it doesn't exist, or when there are too many
int Files_FindSet(const char[] name, bool create = false)
{
	int set = -1;
	if(!SetIds.GetValue(name, set) && create)
	{
		if(SetFiles.Length >= MAX_SETS)
			return -1;

		set = SetNames.PushString(name);
		SetFiles.Push(new ArrayList());
		SetIds.SetValue(name, set);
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
		return -1;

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
	char name[64], raw[PLATFORM_MAX_PATH];
	GetNativeString(1, name, sizeof(name));
	GetNativeString(2, raw, sizeof(raw));
	if(Fallback_Decided())
		Files_Add(name, raw);
	else
		Fallback_AddEarly(name, raw);
	return 0;
}

void Files_Add(const char[] name, const char[] raw)
{
	if(!Fallback_AddFile(raw))
		return;

	char path[PLATFORM_MAX_PATH];
	Files_Clean(raw, path, sizeof(path));

	// TF2 doesn't take these two while playing, and has no use for them
	int length = strlen(path);
	if(length > 9 && (StrEqual(path[length - 9], ".dx80.vtx") || StrEqual(path[length - 7], ".sw.vtx")))
		return;

	int size = FileSize(raw, true);
	if(size < 1)
	{
		Log(1, "not on this server: %s", raw);
		return;
	}

	int set = Files_FindSet(name, true);
	int file = set == -1 ? -1 : Files_Register(raw);
	if(file == -1)
	{
		static bool told;
		if(!told)
			Log(0, "too many files, so the rest goes in the normal download list, from %s on", raw);
		told = true;
		AddFileToDownloadsTable(raw);
		return;
	}

	ArrayList list = SetFiles.Get(set);
	if(list.FindValue(file) == -1)
	{
		// It can have changed since the last map
		FileBytes[file] = size;
		if(size > Largest)
			Largest = size;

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
}
