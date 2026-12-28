/*
	The engine packs a file with Snappy while it sends it, in one go, for every player again. A large file keeps the
	server busy for five ticks that way. This makes the same packed copy once, one block of 64 KB per tick, and keeps it.
*/
#define BLOCK		65536
#define HASH_BITS	13
#define KEEP_DAYS	90

static ArrayList Queue;
static StringMap Names;		// Which packed copy belongs to which file number
static File In, Out;
static int Busy = -1, Written;
static int BusySize, Seen;	// What the file should have, and what was read
static char OutPath[PLATFORM_MAX_PATH], OutName[PLATFORM_MAX_PATH];
static int Source[BLOCK + 4], Packed[BLOCK + BLOCK / 6 + 64], Table[1 << HASH_BITS];
static int Length;
static File List;			// What goes over the line, for tools/filestream-relay
static bool ListNew;

void Packer_PluginStart()
{
	Queue = new ArrayList();
	Names = new StringMap();
}

void Packer_MapEnd()
{
	Queue.Clear();
	delete List;
	Clean();
}

static void AddToList(const char[] path)
{
	if(!List)
		List = OpenFile(CACHE ... "/files.txt", "wt");

	if(List)
	{
		List.WriteLine("%s", path);
		ListNew = true;
	}
}

void Packer_Second()
{
	if(ListNew && List)
		List.Flush();

	ListNew = false;
}

// The name changes when the file does, so an old copy is never used
static void CacheName(int file, char[] name, int length)
{
	char path[PLATFORM_MAX_PATH];
	Files_GetPath(file, path, sizeof(path));
	int hash = 5381, other;
	for(int i; path[i]; i++)
	{
		hash = hash * 33 ^ path[i];
		other = other * 65599 + path[i];
	}

	FormatEx(name, length, "%s/%08x%08x_%x_%x.vtf", CACHE, hash, other, FileBytes[file], Files_Changed(path));
}

// Removes copies of files that changed, and copies that no boss of a while used
static void Clean()
{
	StringMap current = new StringMap();	// The part of the name that comes from the path, and the whole name
	char key[24], name[PLATFORM_MAX_PATH], other[PLATFORM_MAX_PATH];
	StringMapSnapshot snap = Names.Snapshot();
	for(int i; i < snap.Length; i++)
	{
		snap.GetKey(i, key, sizeof(key));
		Names.GetString(key, name, sizeof(name));
		strcopy(key, 17, name[sizeof(CACHE)]);
		current.SetString(key, name[sizeof(CACHE)]);
	}
	delete snap;

	ArrayList old = new ArrayList(ByteCountToCells(PLATFORM_MAX_PATH));
	DirectoryListing dir = OpenDirectory(CACHE);
	FileType type;
	while(dir && dir.GetNext(name, sizeof(name), type))
	{
		if(type != FileType_File || strlen(name) < 21 || name[16] != '_' || !IsHex(name, 16))
			continue;

		strcopy(key, 17, name);
		FormatEx(other, sizeof(other), "%s/%s", CACHE, name);
		if(current.GetString(key, name, sizeof(name)) ? !StrEqual(name, other[sizeof(CACHE)]) : GetTime() - GetFileTime(other, FileTime_LastChange) > KEEP_DAYS * 86400)
			old.PushString(other);
	}
	delete dir;
	delete current;

	for(int i; i < old.Length; i++)
	{
		old.GetString(i, name, sizeof(name));
		DeleteFile(name);
	}
	if(old.Length)
		Log(1, "removed %d old packed copies", old.Length);
	delete old;
}

void Packer_Add(int file)
{
	char key[12], name[PLATFORM_MAX_PATH];
	IntToString(file, key, sizeof(key));
	Names.Remove(key);		// Of an earlier map, the file can have changed
	if(FileKind[file] != Kind_Visible || FileBytes[file] < 1024)
	{
		Files_GetPath(file, name, sizeof(name));
		AddToList(name);
		return;
	}

	CacheName(file, name, sizeof(name));
	int size = FileExists(name) ? FileSize(name) : 0;
	if(size > 16)
	{
		Names.SetString(key, name);
		AddToList(name);
	}
	else if(!size)
	{
		Queue.Push(file);
	}
	else
	{
		Files_GetPath(file, name, sizeof(name));
		AddToList(name);
	}
}

bool Packer_GetFile(int file, char[] name, int length)
{
	char key[12];
	IntToString(file, key, sizeof(key));
	return Names.GetString(key, name, length) && FileExists(name);
}

void Packer_Frame()
{
	if(Busy == -1)
	{
		if(Queue.Length)
		{
			Busy = Queue.Get(0);
			Queue.Erase(0);
			Begin();
		}
		return;
	}

	int size = In.Read(Source, BLOCK, 1);
	if(size > 0)
	{
		Seen += size;
		Length = 0;
		PackBlock(size);
		Out.Write(Packed, Length, 1);
		Written += Length;
	}

	if(size < BLOCK)
		Finish(size >= 0);
}

static void Begin()
{
	char path[PLATFORM_MAX_PATH];
	Files_GetPath(Busy, path, sizeof(path));
	FormatEx(OutPath, sizeof(OutPath), "%s/unfinished.tmp", CACHE);
	CacheName(Busy, OutName, sizeof(OutName));
	BusySize = FileBytes[Busy];
	Seen = 0;
	In = OpenFile(path, "rb", true);
	Out = OpenFile(OutPath, "wb");
	if(!In || !Out)
	{
		Log(0, "can't pack %s", path);
		delete In;
		delete Out;
		Busy = -1;
		return;
	}

	// The name of the method, then the size before packing, seven bits at a time
	Length = 0;
	Packed[Length++] = 'S';
	Packed[Length++] = 'N';
	Packed[Length++] = 'A';
	Packed[Length++] = 'P';
	int size = BusySize;
	while(size > 127)
	{
		Packed[Length++] = (size & 127) | 128;
		size >>= 7;
	}
	Packed[Length++] = size;
	Out.Write(Packed, Length, 1);
	Written = Length;
}

static void Finish(bool good)
{
	delete In;
	delete Out;
	char name[PLATFORM_MAX_PATH], key[12];
	CacheName(Busy, name, sizeof(name));
	if(Seen != BusySize || !StrEqual(name, OutName))
	{
		// Changed in the meantime. This map sends it as it is
		Files_GetPath(Busy, name, sizeof(name));
		Log(1, "%s changed while it was packed", name);
		AddToList(name);
	}
	else if(good && Written < BusySize * 0.95)
	{
		DeleteFile(name);
		if(RenameFile(name, OutPath))
		{
			IntToString(Busy, key, sizeof(key));
			Names.SetString(key, name);
			AddToList(name);
		}
	}
	else if(good)
	{
		// Hardly smaller. A tiny file remembers that
		File file = OpenFile(name, "wb");
		if(file)
			file.WriteInt8(0);
		delete file;

		Files_GetPath(Busy, name, sizeof(name));
		AddToList(name);
	}
	Busy = -1;
}

static void Literal(int from, int to)
{
	int size = to - from - 1;
	if(size < 0)
		return;

	if(size < 60)
	{
		Packed[Length++] = size << 2;
	}
	else if(size < 256)
	{
		Packed[Length++] = 60 << 2;
		Packed[Length++] = size;
	}
	else
	{
		Packed[Length++] = 61 << 2;
		Packed[Length++] = size & 255;
		Packed[Length++] = size >> 8;
	}

	for(int i = from; i < to; i++)
	{
		Packed[Length++] = Source[i];
	}
}

static void PackBlock(int size)
{
	for(int i; i < sizeof(Table); i++)
	{
		Table[i] = -1;
	}

	int done;	// Everything before this is written
	int at;
	int tries = 32;
	int end = size - 4;
	while(at <= end)
	{
		int four = Source[at] | (Source[at + 1] << 8) | (Source[at + 2] << 16) | (Source[at + 3] << 24);
		int hash = (four * 0x1E35A7BD) >>> (32 - HASH_BITS);
		int old = Table[hash];
		Table[hash] = at;
		if(old == -1 || Source[old] != Source[at] || Source[old + 1] != Source[at + 1] || Source[old + 2] != Source[at + 2] || Source[old + 3] != Source[at + 3])
		{
			// Goes faster through parts that don't repeat
			at += tries++ >> 5;
			continue;
		}

		Literal(done, at);
		int back = at - old;
		int from = at;
		at += 4;
		old += 4;
		while(at < size && Source[at] == Source[old])
		{
			at++;
			old++;
		}

		int count = at - from;
		while(count > 0)
		{
			int part = count > 64 ? 64 : count;
			Packed[Length++] = ((part - 1) << 2) | 2;
			Packed[Length++] = back & 255;
			Packed[Length++] = back >> 8;
			count -= part;
		}
		done = at;
		tries = 32;
	}
	Literal(done, size);
}
