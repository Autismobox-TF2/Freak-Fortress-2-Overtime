/*
	The engine packs a file with Snappy while it sends it, in one go, for every player again. A large file keeps the
	server busy for five ticks that way. This makes the same packed copy once, one block of 64 KB per tick, and keeps it.
*/
#define BLOCK		65536
#define HASH_BITS	13

static ArrayList Queue;
static StringMap Names;		// Which packed copy belongs to which file number
static File In, Out;
static int Busy = -1, Written;
static char OutPath[PLATFORM_MAX_PATH];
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

	FormatEx(name, length, "%s/%08x%08x_%x_%x.vtf", CACHE, hash, other, FileBytes[file], FileExists(path) ? GetFileTime(path, FileTime_LastChange) : 0);
}

void Packer_Add(int file)
{
	char key[12], name[PLATFORM_MAX_PATH];
	if(FileKind[file] != Kind_Visible || FileBytes[file] < 1024)
	{
		Files_GetPath(file, name, sizeof(name));
		AddToList(name);
		return;
	}

	IntToString(file, key, sizeof(key));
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
	int size = FileBytes[Busy];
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
	if(good && Written < FileBytes[Busy] * 0.95)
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
