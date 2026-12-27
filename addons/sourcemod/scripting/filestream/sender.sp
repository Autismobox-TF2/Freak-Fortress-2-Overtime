/*
	The engine puts one part of a file in a packet, sends about one packet per tick, and keeps at most eight parts
	on their way. This sends several packets per tick, each with its own part, and reads in every packet of the
	player which of them arrived. The player's game does the same as always.

	Every packet tells with one bit per part number whether a part was taken, so only two parts with the same number
	between two answers can be mixed up. In that case the player's game is asked in the end whether the file is complete.
*/

#define ENGINE_GETPLAYERNETINFO	20

// Places in CNetChan and in a waiting file, checked by the Check pieces in the gamedata and by Sender_Sane
#define NET_OUTSEQ		0x8
#define NET_INSEQ		0xC
#define NET_OUTACK		0x10
#define NET_OUTREL		0x14
#define NET_INREL		0x18
#define NET_LOOSE		0x44	// Short messages that wait for the next packet: pointer to the bytes
#define NET_LOOSEBITS	0x50	// How many bits of them
#define NET_VOICEBITS	0x74	// The same for voices
#define NET_RATE		0xEC
#define NET_CLEARTIME	0xF0
#define NET_FILES		0x10C	// Waiting files: pointer to a list
#define NET_FILECOUNT	0x118
#define NET_SUB			0x378	// Eight of 0x1C bytes: start[2], count[2], sequence, state, index
#define NET_SUBSIZE		0x1C
#define NET_PACKING		0x461	// Whether the engine may pack what it sends
#define NET_ROUTABLE	0x2348

#define FILE_NAME		0x4
#define FILE_BYTES		0x10C
#define FILE_PACKED		0x118
#define FILE_UNPACKED	0x11C	// Size before packing
#define FILE_TOTAL		0x120	// In parts of 256 bytes
#define FILE_ACKED		0x124
#define FILE_PENDING	0x128

#define SUB_FREE		0
#define SUB_READY		1
#define SUB_SENT		2
#define SUB_LEFT		3		// The engine frees it when the last packet arrived or got lost
#define SUB_RESERVED	4		// The engine leaves a part number with this state alone

#define NO_MESSAGE	63			// No message in TF2 has this number
#define FULL_RATE	1000000
#define PARTS		7			// Per packet, the most that fits
#define RING		512
#define STALL		10000		// Milliseconds without anything arriving
#define START_SPEED	614400.0	// Bytes per second, until it's known what the connection takes
#define LOW_SPEED	20480.0

enum struct Link
{
	Address Chan;
	int User;			// 0 for a connection without a player
	bool Taken;			// The part numbers are ours
	char Stopping[64];	// The reason, while the last packets are still on their way
	bool Away;			// The map changes. SourceMod doesn't know the player then, but the connection lives on
	int RefusedAt;		// Since when the part numbers can't be taken, 0 for not

	int File;			// -1 for none
	bool Drop;			// Break off this file, something more urgent came up
	int Total;
	int Next;
	int Confirmed;
	int InFlight;
	int NextSub;
	int FirstSub;		// The part number that carries the start of a file, until its answer is there
	int Busy;			// Packets on their way per part number, only used at level 0
	bool Waiting;		// For the start of the file to arrive, after a restart
	bool Restart;
	int FileRestarts;
	bool FileLoss;
	int Pairs;
	int Asked;
	int Answers;
	int AskedAt;

	int Level;			// 2: the full burst, 1: at most seven packets, 0: a part goes out again only after its answer
	bool Gentle;		// Only every second packet of the player gets an answer
	bool Skip;
	int Credit;
	int Quiet;
	int LastSeq;		// Of the last packet with a part
	int ClientBits;
	int Routable;
	int Rate;			// The player's own rate
	int UpdateSeq;		// The player's last packet that the last game update confirmed
	int UpdateRel;		// The reliable bits that belong to it

	bool Inside;		// The part goes along with the next game update
	int ArmedSub;
	int ArmedStart;
	int ArmedCount;

	int Began;			// These are in milliseconds. A float of the engine loses its precision after a few hours
	int GainedAt;
	float Budget;
	float Speed;		// Bytes per second that the connection seems to take. Stays for the whole visit, also on the next map
	float Fair;			// What it may take when there isn't enough for everyone
	float Limit;		// What arrived when it went wrong the last time
	float Ping;			// The shortest in this visit
	float PingNow;		// The shortest in this second
	int SentNow;		// In this second
	int ArrivedNow;
	int JudgedNow;		// Packets
	int LostNow;

	int Head;
	int Tail;
	int Seq[RING];
	int Sub[RING];
	int Start[RING];
	int Count[RING];
	int SentAt[RING];
	bool Ask[RING];

	// For the log
	int Files;
	int Bytes;
	int Sent;
	int Lost;
	int Restarts;
	int Incomplete;
}

Link L[LINKS];
static ArrayList Lost[LINKS];
static Handle CallNetInfo, CallSendFile, CallTransmit, CallRequest;
static DynamicDetour Detour, SendDetour;
static int Transfer = 9000, Ticks, Counted, First, Taken;
static bool Own;			// One of our own packets is being made
static int PreLink = -1, PreBits, PreAck;
static Profiler Stopwatch;
static float Spent, SpentMost;
static float Together;		// What everyone together may send now

#if defined LAB
static Address Seen[32];
static int SeenAt[32];
static bool LabAway;
#endif

void Sender_PluginStart()
{
	Stopwatch = new Profiler();
	HookEvent("player_disconnect", Sender_Left, EventHookMode_Pre);
	for(int i; i < LINKS; i++)
	{
		Lost[i] = new ArrayList(2);
		L[i].File = -1;
	}

	Fallback_EngineFits(Sender_Load());
	RegServerCmd("filestream_status", Sender_Command, "Who gets which files");
	CreateTimer(1.0, Sender_Second, _, TIMER_REPEAT);

	#if defined LAB
	RegServerCmd("filestream_lab", Sender_Lab, "Treat the relays as players");
	RegServerCmd("filestream_lab_away", Sender_LabAway, "Seconds in which SourceMod doesn't know the relays, as in a map change");
	#endif
}

// Numbers of the next packet to a player, of the last one that arrived there, and of the last one from the player
bool Sender_GetNumbers(int link, int &next, int &arrived, int &last)
{
	if(!L[link].Chan)
		return false;

	next = Get(L[link].Chan, NET_OUTSEQ);
	arrived = Get(L[link].Chan, NET_OUTACK);
	last = Get(L[link].Chan, NET_INSEQ);
	return true;
}

static bool Sender_Load()
{
	GameData gamedata = new GameData("filestream");
	if(!gamedata)
	{
		Log(0, "gamedata/filestream.txt is missing");
		return false;
	}

	char name[32];
	for(int i = 1; i < 5; i++)
	{
		FormatEx(name, sizeof(name), "Check%d", i);
		if(!gamedata.GetMemSig(name))
		{
			Log(0, "piece %d of the engine looks different", i);
			delete gamedata;
			return false;
		}
	}

	StartPrepSDKCall(SDKCall_Engine);
	PrepSDKCall_SetVirtual(ENGINE_GETPLAYERNETINFO);
	PrepSDKCall_SetReturnInfo(SDKType_PlainOldData, SDKPass_Plain);
	PrepSDKCall_AddParameter(SDKType_PlainOldData, SDKPass_Plain);
	CallNetInfo = EndPrepSDKCall();

	StartPrepSDKCall(SDKCall_Raw);
	PrepSDKCall_SetFromConf(gamedata, SDKConf_Signature, "CNetChan::SendFile");
	PrepSDKCall_SetReturnInfo(SDKType_Bool, SDKPass_Plain);
	PrepSDKCall_AddParameter(SDKType_String, SDKPass_Pointer);
	PrepSDKCall_AddParameter(SDKType_PlainOldData, SDKPass_Plain);
	CallSendFile = EndPrepSDKCall();

	StartPrepSDKCall(SDKCall_Raw);
	PrepSDKCall_SetFromConf(gamedata, SDKConf_Signature, "CNetChan::Transmit");
	PrepSDKCall_SetReturnInfo(SDKType_Bool, SDKPass_Plain);
	PrepSDKCall_AddParameter(SDKType_Bool, SDKPass_Plain);
	CallTransmit = EndPrepSDKCall();

	StartPrepSDKCall(SDKCall_Raw);
	PrepSDKCall_SetFromConf(gamedata, SDKConf_Signature, "CNetChan::RequestFile");
	PrepSDKCall_SetReturnInfo(SDKType_PlainOldData, SDKPass_Plain);
	PrepSDKCall_AddParameter(SDKType_String, SDKPass_Pointer);
	CallRequest = EndPrepSDKCall();

	Detour = new DynamicDetour(Address_Null, CallConv_THISCALL, ReturnType_Void, ThisPointer_Address);
	SendDetour = new DynamicDetour(Address_Null, CallConv_THISCALL, ReturnType_Int, ThisPointer_Address);
	bool found = CallNetInfo && CallSendFile && CallTransmit && CallRequest
		&& Detour.SetFromConf(gamedata, SDKConf_Signature, "CNetChan::ProcessPacket")
		&& SendDetour.SetFromConf(gamedata, SDKConf_Signature, "CNetChan::SendDatagram");
	delete gamedata;
	if(!found)
	{
		Log(0, "a function of the engine was not found");
		return false;
	}

	Detour.AddParam(HookParamType_Int);
	Detour.AddParam(HookParamType_Bool);
	SendDetour.AddParam(HookParamType_Int);
	if(!Detour.Enable(Hook_Pre, Packet_Pre) || !Detour.Enable(Hook_Post, Packet_Post)
		|| !SendDetour.Enable(Hook_Pre, Datagram_Pre) || !SendDetour.Enable(Hook_Post, Datagram_Post))
	{
		Log(0, "a function of the engine can't be hooked");
		return false;
	}
	return true;
}

void Sender_PluginEnd()
{
	for(int i; i < LINKS; i++)
	{
		if(L[i].Taken && (Sender_Alive(i) || (L[i].Away && Connected(i))))
			Release(i, "plugin unloaded");
	}
}

// The connection lives on through a map change, so let the last packets land first
void Sender_MapEnd()
{
	Sender_StopAll("map change");
	for(int i; i < LINKS; i++)
	{
		L[i].Away = L[i].Taken;
	}
}

void Sender_StopAll(const char[] reason)
{
	for(int i; i < LINKS; i++)
	{
		if(L[i].Taken && !L[i].Stopping[0])
			strcopy(L[i].Stopping, sizeof(Link::Stopping), reason);
	}
}

static int Get(Address base, int offset)
{
	return LoadFromAddress(base + view_as<Address>(offset), NumberType_Int32);
}

static void Set(Address base, int offset, int value)
{
	StoreToAddress(base + view_as<Address>(offset), value, NumberType_Int32, false);
}

static int SubPlace(int sub)
{
	return NET_SUB + sub * NET_SUBSIZE;
}

static Address Waitlist(Address chan)
{
	if(Get(chan, NET_FILECOUNT) < 1)
		return Address_Null;

	return view_as<Address>(Get(view_as<Address>(Get(chan, NET_FILES)), 0));
}

// Whether the connection is still the same one. The engine deletes it when a player leaves
bool Sender_Alive(int link)
{
	if(!L[link].Chan)
		return false;

	#if defined LAB
	if(link > MAXPLAYERS)
		return !LabAway;
	#endif

	int client = GetClientOfUserId(L[link].User);
	return client == link && IsClientConnected(client) && view_as<Address>(SDKCall(CallNetInfo, client)) == L[link].Chan;
}

// The same, but asks only the engine. That also works between two maps, when SourceMod doesn't know the players
static bool Connected(int link)
{
	#if defined LAB
	if(link > MAXPLAYERS)
		return true;
	#endif

	return view_as<Address>(SDKCall(CallNetInfo, link)) == L[link].Chan;
}

// The numbers of a connection that sends no file must look like one that sends no file
static bool Sender_Sane(Address chan)
{
	int routable = Get(chan, NET_ROUTABLE);
	if(routable < 576 || routable > 1500 || Get(chan, NET_FILECOUNT) != 0)
		return false;

	int ahead = Get(chan, NET_OUTSEQ) - Get(chan, NET_OUTACK);
	if(ahead < 0 || ahead > 1000)
		return false;

	for(int i; i < 8; i++)
	{
		int state = Get(chan, SubPlace(i) + 0x14);
		if(Get(chan, SubPlace(i) + 0x18) != i || state < 0 || state > 3)
			return false;
	}
	return true;
}


// Asks the player's game for a file. It comes in tf/download when it exists there
bool Sender_Request(int link, const char[] path)
{
	if(!CallRequest || !Sender_Alive(link))
		return false;

	SDKCall(CallRequest, L[link].Chan, path);
	return true;
}

bool Sender_Attach(int link)
{
	#if defined LAB
	if(link > MAXPLAYERS)
		return L[link].Chan != Address_Null;
	#endif

	Address chan = view_as<Address>(SDKCall(CallNetInfo, link));
	if(L[link].Taken && (L[link].User != GetClientUserId(link) || L[link].Chan != chan))
		Sender_Forget(link);

	L[link].User = GetClientUserId(link);
	L[link].Chan = chan;
	return L[link].Chan != Address_Null;
}

// For someone else on this place
void Sender_ForgetSpeed(int link)
{
	L[link].Speed = START_SPEED;
	L[link].RefusedAt = 0;
	L[link].Limit = L[link].Ping = L[link].PingNow = 0.0;
	L[link].SentNow = L[link].ArrivedNow = L[link].JudgedNow = L[link].LostNow = 0;
}

// Forgets a connection that is gone. Nothing may be written to it any more
void Sender_Forget(int link)
{
	if(L[link].Taken)
	{
		Taken--;
		Players_Stopped(link, L[link].File, "left");
	}

	L[link].Taken = L[link].Away = false;
	L[link].File = -1;
	L[link].Stopping[0] = 0;
	#if defined LAB
	if(link > MAXPLAYERS)
		return;
	#endif
	L[link].Chan = Address_Null;
}

// The engine deletes the connection right after this, also when it happens during a map change
static void Sender_Left(Event event, const char[] name, bool dontBroadcast)
{
	int user = event.GetInt("userid");
	for(int i = 1; i <= MaxClients; i++)
	{
		if(L[i].Taken && L[i].User == user)
			Sender_Forget(i);
	}
}

static bool Take(int link)
{
	Address chan = L[link].Chan;
	if(!Sender_Sane(chan))
	{
		if(!L[link].RefusedAt)
			L[link].RefusedAt = GetSysTickCount() | 1;
		else if(L[link].RefusedAt != -1 && GetSysTickCount() - L[link].RefusedAt > STALL)
		{
			L[link].RefusedAt = -1;
			Players_CantStart(link);
		}
		return false;
	}

	L[link].RefusedAt = 0;
	L[link].Away = false;
	L[link].Taken = true;
	Taken++;
	L[link].Stopping[0] = 0;
	L[link].Routable = Get(chan, NET_ROUTABLE);
	L[link].Rate = Get(chan, NET_RATE);
	L[link].ClientBits = Get(chan, NET_OUTREL) & 0xFF;
	L[link].UpdateSeq = L[link].ArmedSub = L[link].Credit = L[link].Quiet = L[link].LastSeq = 0;
	L[link].Head = L[link].Tail = L[link].InFlight = 0;
	L[link].Level = 2;
	L[link].Gentle = false;
	L[link].Budget = 0.0;
	L[link].Fair = Wanted(link);
	L[link].GainedAt = GetSysTickCount();
	L[link].Files = L[link].Bytes = L[link].Sent = L[link].Lost = L[link].Restarts = L[link].Incomplete = 0;
	Fallback_Started();
	return true;
}

// Gives the part numbers back to the engine
static void Release(int link, const char[] reason)
{
	Address chan = L[link].Chan;
	int file = L[link].File;
	if(file != -1)
		DropFile(link);

	int taken;
	if(L[link].ArmedSub)
		TakeBack(link);

	// Normally nothing is on its way any more. Otherwise the engine waits for the last packet
	int bits = L[link].ClientBits;
	int last[8];
	for(int at = L[link].Tail; at != L[link].Head; at = (at + 1) % RING)
	{
		int sub = L[link].Sub[at];
		bits ^= 1 << sub;
		last[sub] = L[link].Seq[at];
	}

	for(int i = 1; i < 8; i++)
	{
		if(Get(chan, SubPlace(i) + 0x14) == SUB_RESERVED)
		{
			taken |= 1 << i;
			for(int a; a <= 0x14; a += 4)
				Set(chan, SubPlace(i) + a, 0);

			if((bits ^ L[link].ClientBits) & (1 << i))
			{
				Set(chan, SubPlace(i) + 0x10, last[i]);
				Set(chan, SubPlace(i) + 0x14, SUB_LEFT);
			}
		}
	}

	Set(chan, NET_OUTREL, (Get(chan, NET_OUTREL) & ~taken) | (bits & taken));
	Set(chan, NET_ROUTABLE, L[link].Routable);
	if(Get(chan, NET_RATE) == FULL_RATE)
		Set(chan, NET_RATE, L[link].Rate);

	L[link].Taken = L[link].Away = false;
	Taken--;
	L[link].File = -1;
	L[link].Stopping[0] = 0;
	Players_Stopped(link, file, reason);
}

// The engine clears a file away that it thinks is done. The player's game forgets its half with the next file
static void DropFile(int link)
{
	Address file = Waitlist(L[link].Chan);
	if(file)
	{
		Set(file, FILE_ACKED, Get(file, FILE_TOTAL));
		Set(file, FILE_PENDING, 0);
	}
	L[link].File = -1;
}

// Takes part numbers 1 to 7 once the engine doesn't use them. Number 0 stays for the game's own messages
static bool Reserve(Address chan)
{
	bool all = true;
	for(int i = 1; i < 8; i++)
	{
		int state = Get(chan, SubPlace(i) + 0x14);
		if(state == SUB_FREE)
		{
			Set(chan, SubPlace(i) + 0x10, 0);
			Set(chan, SubPlace(i) + 0x14, SUB_RESERVED);
		}
		else if(state != SUB_RESERVED)
		{
			all = false;
		}
	}
	return all;
}

/*
	A normal packet also tells the player's game which of its moves arrived, together with the new position.
	Ours have no position, so they repeat what the last game update told. And they end with a message number that
	doesn't exist: the game has taken the file part by then, stops reading, and doesn't treat it as a game update.
*/
static void Transmit(int link, bool ending)
{
	Address chan = L[link].Chan;
	int low = Get(chan, NET_CLEARTIME);
	int high = Get(chan, NET_CLEARTIME + 4);
	int inSeq = Get(chan, NET_INSEQ);
	int inRel = Get(chan, NET_INREL);
	int loose = Get(chan, NET_LOOSEBITS);
	int voice = Get(chan, NET_VOICEBITS);
	Address text = view_as<Address>(Get(chan, NET_LOOSE));
	int first = Get(text, 0);

	// These two belong together. An old number with new bits makes the player's game throw the packet away
	Set(chan, NET_INSEQ, L[link].UpdateSeq);
	Set(chan, NET_INREL, L[link].UpdateRel);
	Set(chan, NET_LOOSEBITS, 0);
	Set(chan, NET_VOICEBITS, 0);
	if(ending)
	{
		// A message number has six bits
		Set(text, 0, (first & ~63) | NO_MESSAGE);
		Set(chan, NET_LOOSEBITS, 6);
	}

	Own = true;
	SDKCall(CallTransmit, chan, false);
	Own = false;

	Set(text, 0, first);
	Set(chan, NET_INSEQ, inSeq);
	Set(chan, NET_INREL, inRel);
	Set(chan, NET_LOOSEBITS, loose);
	Set(chan, NET_VOICEBITS, voice);
	Set(chan, NET_CLEARTIME, low);
	Set(chan, NET_CLEARTIME + 4, high);
}

static bool StartFile(int link, int file)
{
	char path[PLATFORM_MAX_PATH], packed[PLATFORM_MAX_PATH];
	Files_GetPath(file, path, sizeof(path));
	bool small = Packer_GetFile(file, packed, sizeof(packed));

	Address chan = L[link].Chan;
	if(!SDKCall(CallSendFile, chan, small ? packed : path, Transfer++))
		return false;

	Address wait = Waitlist(chan);
	if(!wait)
		return false;

	if(small)
	{
		// The player's game gets the real name, and unpacks the file as if the engine had packed it
		for(int i; ; i++)
		{
			StoreToAddress(wait + view_as<Address>(FILE_NAME + i), path[i], NumberType_Int8, false);
			if(!path[i])
				break;
		}
		StoreToAddress(wait + view_as<Address>(FILE_PACKED), 1, NumberType_Int8, false);
		Set(wait, FILE_UNPACKED, FileBytes[file]);
	}

	L[link].File = file;
	L[link].Drop = false;
	L[link].Total = Get(wait, FILE_TOTAL);
	Set(wait, FILE_PENDING, L[link].Total - Get(wait, FILE_ACKED));
	L[link].Bytes += Get(wait, FILE_BYTES);
	L[link].Began = GetSysTickCount();
	L[link].FileLoss = false;
	L[link].FileRestarts = 0;
	BeginParts(link);
	return true;
}

static void BeginParts(int link)
{
	L[link].Next = L[link].Confirmed = L[link].InFlight = L[link].Busy = 0;
	L[link].Head = L[link].Tail = 0;
	L[link].Waiting = L[link].Restart = false;
	L[link].Pairs = L[link].Asked = L[link].Answers = L[link].FirstSub = 0;
	L[link].GainedAt = GetSysTickCount();
	Lost[link].Clear();
}

static void PushLost(int link, int start, int count)
{
	int index = Lost[link].Push(start);
	Lost[link].Set(index, count, 1);
}

static bool SendPart(int link, int sub, int start, int count, bool ending, bool ask = false)
{
	Address chan = L[link].Chan;
	int place = SubPlace(sub);
	Set(chan, place, 0);
	Set(chan, place + 0x4, start);
	Set(chan, place + 0x8, 0);
	Set(chan, place + 0xC, count);
	Set(chan, place + 0x14, SUB_READY);

	// The player's game drops the rest of a question, so that never goes along with a game update
	if(L[link].Inside && !ask)
	{
		L[link].ArmedSub = sub;
		L[link].ArmedStart = start;
		L[link].ArmedCount = count;
		return true;
	}

	// Number 0 goes first when the game has something to say
	for(int i; i < 2 && Get(chan, place + 0x14) == SUB_READY; i++)
	{
		Transmit(link, ending);
	}

	return Collect(link, sub, start, count, ask);
}

// Takes a part number back after a packet, and remembers with which packet it went
static bool Collect(int link, int sub, int start, int count, bool ask = false)
{
	Address chan = L[link].Chan;
	int place = SubPlace(sub);
	bool done = Get(chan, place + 0x14) == SUB_SENT;
	int sequence = Get(chan, place + 0x10);
	Set(chan, place + 0x10, 0);
	Set(chan, place + 0x14, SUB_RESERVED);
	if(!done)
		return false;

	int head = L[link].Head;
	L[link].Seq[head] = L[link].LastSeq = sequence;
	L[link].Sub[head] = sub;
	L[link].Start[head] = start;
	L[link].Count[head] = count;
	L[link].Ask[head] = ask;
	L[link].SentAt[head] = GetSysTickCount();
	L[link].Head = (head + 1) % RING;
	L[link].InFlight++;
	L[link].Busy |= 1 << sub;
	L[link].Sent++;
	L[link].SentNow += count * 256;
	return true;
}

static void TakeBack(int link)
{
	int sub = L[link].ArmedSub;
	L[link].ArmedSub = 0;
	if(!Collect(link, sub, L[link].ArmedStart, L[link].ArmedCount))
		PushLost(link, L[link].ArmedStart, L[link].ArmedCount);
}

/*
	A game that has the whole file refuses another part of it, and one that misses something takes it.
	What it takes counts for the file, so the questions together must stay smaller than anything that can be missing,
	or be exactly the last part. Otherwise the game would write a file with a hole.
*/
static int Questions(int link)
{
	int last = L[link].Total % PARTS;
	return (last && last * 2 < PARTS) || (last ? last : PARTS) > 2 ? 2 : 1;
}

static void Ask(int link)
{
	if(L[link].InFlight && !L[link].Asked)
		return;

	if(L[link].Asked >= Questions(link) || (L[link].Asked && Ticks - L[link].AskedAt < 3))
		return;

	int last = L[link].Total % PARTS;
	int count = last && (last * 2 < PARTS || last <= 2) ? last : 1;
	if(SendPart(link, L[link].Asked + 1, L[link].Total - count, count, true, true))
	{
		L[link].Asked++;
		L[link].AskedAt = Ticks;
	}
}

void Sender_Frame()
{
	Ticks++;
	Counted++;
	if(!Taken && !Fallback_Works())
		return;

	Stopwatch.Start();
	float time;
	float most = CvarTime.FloatValue / 1000.0;
	if(Taken > 1 && Ticks % 8 == 0)
		Divide();

	// What everyone together may still send
	float total = CvarTotal.FloatValue * 1024.0;
	Together += total * GetTickInterval();
	if(Together > total / 20.0)
		Together = total / 20.0;

	int next = -1;
	for(int pass; pass < 2; pass++)
	{
		for(int i; i < LINKS; i++)
		{
			int link = (First + i) % LINKS;
			if(!L[link].Chan || (Players_Urgent(link) ? 0 : 1) != pass)
				continue;

			if(!Sender_Alive(link))
			{
				if(!L[link].Away || !Connected(link))
					Sender_Forget(link);
				continue;
			}
			L[link].Away = false;

			if(Together > 0.0 && time < most)
			{
				Together -= Work(link);
				Stopwatch.Stop();
				time += Stopwatch.Time;
				Stopwatch.Start();
				continue;
			}

			if(next == -1)
				next = link;

			if(!L[link].InFlight)
				L[link].GainedAt = GetSysTickCount();	// It isn't stuck, it has to wait
		}
	}

	// Who was left out goes first in the next tick
	if(next != -1)
		First = next;

	Stopwatch.Stop();
	time += Stopwatch.Time;
	Spent += time;
	if(time > SpentMost)
		SpentMost = time;
}

// Bytes per second that this connection can use
static float Wanted(int link)
{
	float cap = Players_Urgent(link) || CvarLater.FloatValue < 1.0 ? CvarRate.FloatValue : CvarLater.FloatValue;
	cap *= 1024.0;
	return cap < L[link].Speed ? cap : L[link].Speed;
}

// Everyone gets the same part of what may be sent together, and what someone can't use goes to the others.
// First those who need something now, and the rest gets what is left
static void Divide()
{
	float left = CvarTotal.FloatValue * 1024.0;
	for(int pass; pass < 2; pass++)
	{
		int count;
		int links[LINKS];
		float wanted[LINKS];
		for(int i; i < LINKS; i++)
		{
			if(L[i].Taken && (Players_Urgent(i) ? 0 : 1) == pass)
			{
				links[count] = i;
				wanted[count++] = Wanted(i);
			}
		}

		bool again = true;
		while(again && count)
		{
			again = false;
			float fair = left / count;
			for(int i = count - 1; i >= 0; i--)
			{
				if(wanted[i] > fair)
					continue;

				// The parts of the others only get larger by this
				L[links[i]].Fair = wanted[i];
				left -= wanted[i];
				count--;
				links[i] = links[count];
				wanted[i] = wanted[count];
				again = true;
			}
		}

		for(int i; i < count; i++)
		{
			L[links[i]].Fair = left / count;
		}

		if(count)
			left = 0.0;
	}
}

// Returns how many bytes went out
static float Work(int link)
{
	if(!L[link].Taken)
	{
		int file = Players_Next(link);
		if(file == -1 || !Take(link))
			return 0.0;
	}

	Address chan = L[link].Chan;

	// Still waiting for the next game update
	if(L[link].ArmedSub)
	{
		if(!L[link].Stopping[0])
			return 0.0;
		TakeBack(link);
	}

	bool notices = Players_Notices(link);
	L[link].Inside = notices && CvarEnding.IntValue == 0;
	bool ending = notices && CvarEnding.IntValue == 1;

	int rate = Get(chan, NET_RATE);
	if(rate != FULL_RATE)
	{
		L[link].Rate = rate;
		Set(chan, NET_RATE, FULL_RATE);
	}

	if(L[link].Stopping[0] || L[link].Drop)
	{
		// Only stop when it's known what the player got
		if(L[link].InFlight && ++L[link].Quiet <= 132)
			return 0.0;

		if(L[link].Stopping[0])
		{
			char reason[64];
			strcopy(reason, sizeof(reason), L[link].Stopping);
			Release(link, reason);
			return 0.0;
		}

		if(L[link].InFlight)
		{
			// What is still on its way would be counted for the next file
			strcopy(L[link].Stopping, sizeof(Link::Stopping), "no answer");
			return 0.0;
		}

		int file = L[link].File;
		DropFile(link);
		L[link].Drop = false;
		Players_Stopped(link, file, "something else is needed first", false);
		return 0.0;
	}

	// Nothing before the first game update, so it's known what that confirmed
	if(!L[link].UpdateSeq || !Reserve(chan))
		return 0.0;

	if(L[link].File == -1)
	{
		// The engine clears a finished file away with the next packet of the player
		if(Waitlist(chan))
		{
			if(GetSysTickCount() - L[link].GainedAt > STALL)
				Release(link, "the engine keeps the last file");
			return 0.0;
		}

		int file = Players_Next(link);
		if(file == -1)
		{
			Release(link, "done");
			return 0.0;
		}

		if(!StartFile(link, file))
		{
			Players_Refused(link, file);
			return 0.0;
		}
	}

	int stuck = GetSysTickCount() - L[link].GainedAt;
	if(stuck > STALL)
	{
		strcopy(L[link].Stopping, sizeof(Link::Stopping), "nothing arrived for ten seconds");
		return 0.0;
	}

	// The player's game answers, but refuses everything
	if(!L[link].Restart && L[link].InFlight && stuck > 2000)
		L[link].Restart = true;

	if(L[link].Restart)
	{
		// Wait until nothing is on its way, then send the first part again: the player's game starts the file over
		if(L[link].InFlight)
			return 0.0;

		L[link].Restarts++;
		L[link].FileRestarts++;
		if(L[link].Level == 2)
			L[link].Level = 1;
		else if(!L[link].Gentle)
			L[link].Gentle = true;
		else if(L[link].FileRestarts > 5)
			L[link].Level = 0;

		if(L[link].FileRestarts > 25)
		{
			strcopy(L[link].Stopping, sizeof(Link::Stopping), "too many restarts");
			return 0.0;
		}

		BeginParts(link);
		L[link].Waiting = true;
	}

	if(L[link].Confirmed >= L[link].Total && L[link].Pairs)
	{
		Ask(link);
		return 0.0;
	}

	// Without files for later, what is on its way still has to arrive. This counts every tick, because a player
	// with few frames per second gets fewer bursts, and those have to be bigger
	float cap = Wanted(link);
	if(Taken > 1 && cap > L[link].Fair)
		cap = L[link].Fair;

	L[link].Budget += cap * GetTickInterval();
	if(L[link].Budget > cap / 20.0)
		L[link].Budget = cap / 20.0;

	if(L[link].Budget <= 0.0 && !L[link].InFlight)
		L[link].GainedAt = GetSysTickCount();	// It isn't stuck, it has to wait

	// One burst for every packet of the player, so two bursts seldom arrive between two of those
	if(L[link].Credit > 0)
	{
		L[link].Credit--;
		L[link].Quiet = 0;
		L[link].Skip = !L[link].Skip;
		if(L[link].Gentle && L[link].Skip && !L[link].Inside)
			return 0.0;
	}
	else if(L[link].InFlight && ++L[link].Quiet < 20)
	{
		return 0.0;
	}

	Set(chan, NET_ROUTABLE, 1380);
	int packets = CvarPackets.IntValue;
	int burst = L[link].Inside ? 1 : packets < 7 || L[link].Level == 2 ? packets : 7;
	float sent;
	for(int i; i < burst && L[link].Budget > 0.0 && L[link].InFlight < RING - 1; i++)
	{
		if(L[link].Level == 0)
		{
			int tries;
			while(tries < 7 && (L[link].Busy & (1 << (L[link].NextSub + 1))))
			{
				L[link].NextSub = (L[link].NextSub + 1) % 7;
				tries++;
			}
			if(tries == 7)
				break;
		}

		int start, count;
		if(Lost[link].Length)
		{
			start = Lost[link].Get(0, 0);
			count = Lost[link].Get(0, 1);
			Lost[link].Erase(0);
		}
		else if(L[link].Next < L[link].Total && !(L[link].Waiting && L[link].Next))
		{
			start = L[link].Next;
			count = L[link].Total - start;
			if(count > PARTS)
				count = PARTS;
			L[link].Next += count;
		}
		else
		{
			break;
		}

		// Without its start a file can't arrive, so nothing may make that answer unclear
		if(L[link].FirstSub == L[link].NextSub + 1)
			L[link].NextSub = (L[link].NextSub + 1) % 7;

		if(!SendPart(link, L[link].NextSub + 1, start, count, ending))
		{
			PushLost(link, start, count);
			break;
		}

		if(!start)
			L[link].FirstSub = L[link].NextSub + 1;

		L[link].NextSub = (L[link].NextSub + 1) % 7;
		L[link].Budget -= count * 256.0;
		sent += count * 256.0;
	}

	Set(chan, NET_ROUTABLE, L[link].Routable);
	return sent;
}

static int FindLink(Address chan)
{
	if(Taken)
	{
		for(int i; i < LINKS; i++)
		{
			if(L[i].Taken && L[i].Chan == chan)
				return i;
		}
	}
	return -1;
}

static MRESReturn Packet_Pre(Address pThis, DHookParam params)
{
	#if defined LAB
	if(params.Get(2))
		Remember(pThis);
	#endif

	PreLink = FindLink(pThis);
	if(PreLink == -1)
		return MRES_Ignored;

	// Someone who joins again can get a new connection in the same place in memory. Its numbers start low
	if((L[PreLink].Away && !Connected(PreLink)) || Get(pThis, NET_OUTSEQ) < L[PreLink].LastSeq)
	{
		Sender_Forget(PreLink);
		PreLink = -1;
		return MRES_Ignored;
	}

	Address packet = params.Get(1);
	Address data = view_as<Address>(Get(packet, 0x1C));
	PreAck = Get(data, 4);
	PreBits = LoadFromAddress(data + view_as<Address>(11), NumberType_Int8) & 0xFF;
	return MRES_Ignored;
}

static MRESReturn Packet_Post(Address pThis, DHookParam params)
{
	int link = PreLink;
	PreLink = -1;

	// The engine only takes the numbers of a packet that is newer than the last one
	if(link != -1 && L[link].Taken && L[link].Chan == pThis && Get(pThis, NET_OUTACK) == PreAck)
	{
		Judge(link);

		// The engine needs the part numbers for the next map, and the connection is certainly there now
		if(L[link].Away && !L[link].InFlight)
			Release(link, "map change");
	}

	#if defined EARLY
	// The real engine reads packets just before it runs a tick, and the relay after it
	if(link != -1 && L[link].Taken && Fallback_Works())
		Work(link);
	#endif
	return MRES_Ignored;
}

static void Judge(int link)
{
	if(L[link].Credit < 3)
		L[link].Credit++;

	int flipped = (L[link].ClientBits ^ PreBits) & 0xFF;
	L[link].ClientBits = PreBits;

	int count[8], last[8];
	int head = L[link].Head;
	int tail = L[link].Tail;
	while(tail != head && L[link].Seq[tail] <= PreAck)
	{
		int sub = L[link].Sub[tail];
		count[sub]++;
		last[sub] = tail;
		tail = (tail + 1) % RING;
	}

	if(tail == L[link].Tail)
		return;

	float ping = (GetSysTickCount() - L[link].SentAt[(tail + RING - 1) % RING]) / 1000.0;
	if(L[link].PingNow <= 0.0 || ping < L[link].PingNow)
		L[link].PingNow = ping;

	bool complete = L[link].File != -1 && L[link].Confirmed >= L[link].Total && !L[link].Restart;
	for(int at = L[link].Tail; at != tail; at = (at + 1) % RING)
	{
		int sub = L[link].Sub[at];
		int start = L[link].Start[at];
		int parts = L[link].Count[at];
		int odd = (flipped >> sub) & 1;
		L[link].InFlight--;
		L[link].JudgedNow++;
		L[link].Busy &= ~(1 << sub);

		if(L[link].Ask[at])
		{
			// A game that still waits for parts of this file takes the part, and turns its bit around
			L[link].Answers++;
			if(odd)
				L[link].Restart = true;
			continue;
		}

		if(count[sub] == 1 && !odd)
		{
			L[link].Lost++;
			L[link].LostNow++;
			L[link].FileLoss = true;
			if(!start)
			{
				L[link].FirstSub = 0;

				// The player's game refused everything that came after it
				if(!L[link].Waiting)
					L[link].Restart = true;
			}
			PushLost(link, start, parts);
			continue;
		}

		if(count[sub] > 1)
		{
			if((count[sub] & 1) != odd)
			{
				// One of these is lost, and nothing says which
				L[link].Lost++;
				L[link].LostNow++;
				L[link].FileLoss = true;
				L[link].Restart = true;
			}
			else if(last[sub] == at)
			{
				L[link].Pairs++;
			}
		}

		if(!start)
		{
			L[link].Waiting = false;
			L[link].FirstSub = 0;
		}

		L[link].Confirmed += parts;
		L[link].ArrivedNow += parts * 256;
		L[link].GainedAt = GetSysTickCount();
	}
	L[link].Tail = tail;

	if(complete && L[link].Restart)
	{
		L[link].Incomplete++;
		L[link].FileLoss = true;
	}

	if(L[link].Restart || L[link].File == -1 || L[link].Confirmed < L[link].Total)
		return;

	// With two packets on one part number, two losses look the same as none. Then only the player's game knows
	if(L[link].Pairs && (!L[link].Asked || L[link].Answers != L[link].Asked || L[link].Asked != Questions(link)))
		return;

	int file = L[link].File;
	DropFile(link);
	L[link].Files++;
	L[link].GainedAt = GetSysTickCount();
	if(L[link].Level == 0)
		L[link].Level = 1;
	else if(!L[link].FileLoss && L[link].Gentle)
		L[link].Gentle = false;
	else if(!L[link].FileLoss)
		L[link].Level = 2;

	Players_Got(link, file, (GetSysTickCount() - L[link].Began) / 1000.0, L[link].Total * 256, L[link].FileRestarts);
}

static MRESReturn Datagram_Pre(Address pThis, DHookReturn ret, DHookParam params)
{
	// The engine gives the game update to this function, so a packet without one has nothing here
	if(Own || !Taken || !params.Get(1))
		return MRES_Ignored;

	int link = FindLink(pThis);
	if(link != -1)
	{
		L[link].UpdateSeq = Get(pThis, NET_INSEQ);
		L[link].UpdateRel = Get(pThis, NET_INREL);
	}
	return MRES_Ignored;
}

static MRESReturn Datagram_Post(Address pThis, DHookReturn ret, DHookParam params)
{
	if(Own || !Taken)
		return MRES_Ignored;

	int link = FindLink(pThis);
	if(link != -1 && L[link].ArmedSub && Get(pThis, SubPlace(L[link].ArmedSub) + 0x14) == SUB_SENT)
		TakeBack(link);
	return MRES_Ignored;
}

// Once per second. A connection that can't take the speed shows it with a higher ping, or by losing packets
static void Measure(int link)
{
	float now = L[link].PingNow;
	if(now > 0.0)
	{
		// The ping can also change for good, so slowly forget a shorter one
		L[link].Ping += 0.002;
		if(L[link].Ping > now || L[link].Ping < 0.003)
			L[link].Ping = now;
	}

	float speed = L[link].Speed;
	float highest = CvarRate.FloatValue * 1024.0;
	if(speed > highest)
		speed = highest;

	// A few percent of loss is normal on wireless, and isn't a reason to send less
	if(now > L[link].Ping + 0.1 || (L[link].LostNow > 3 && L[link].LostNow * 10 > L[link].JudgedNow))
	{
		// Somewhat less than what did arrive
		float arrived = L[link].ArrivedNow * 0.9;
		if(arrived > 0.0)
		{
			L[link].Limit = speed < L[link].ArrivedNow ? speed : float(L[link].ArrivedNow);
			if(L[link].Limit < speed * 0.5)
				L[link].Limit = speed * 0.5;
		}

		if(arrived < speed * 0.5)
			speed *= 0.5;
		else if(arrived > speed * 0.8)
			speed *= 0.8;
		else
			speed = arrived;

		if(speed < LOW_SPEED)
			speed = LOW_SPEED;
	}
	else if(!L[link].JudgedNow)
	{
		// Without answers nothing says that it went well. After a whole second it's more likely a full line
		if(L[link].Tail != L[link].Head && GetSysTickCount() - L[link].SentAt[L[link].Tail] >= 1000)
			speed = speed * 0.5 > LOW_SPEED ? speed * 0.5 : LOW_SPEED;
	}
	else if(L[link].SentNow > speed * 0.6)
	{
		// Quickly when nothing went wrong yet, carefully around the speed at which it did
		if(L[link].Limit <= 0.0)
			speed *= 1.5;
		else if(speed < L[link].Limit * 0.85 || speed > L[link].Limit * 1.2)
			speed *= 1.15;
		else
			speed *= 1.02;
	}

	L[link].Speed = speed;
	L[link].PingNow = 0.0;
	L[link].SentNow = L[link].ArrivedNow = L[link].JudgedNow = L[link].LostNow = 0;
}

static Action Sender_Second(Handle timer)
{
	Packer_Second();
	if(!Taken)
		Fallback_Paused();

	for(int i; i < LINKS; i++)
	{
		if(L[i].Taken)
			Measure(i);
	}
	return Plugin_Continue;
}

static Action Sender_Command(int args)
{
	char why[128], path[PLATFORM_MAX_PATH];
	Fallback_GetWhy(why, sizeof(why));
	PrintToServer("[File Stream] %s. Per tick %.2f ms, at most %.2f ms", why, Counted ? Spent * 1000.0 / Counted : 0.0, SpentMost * 1000.0);
	Spent = SpentMost = 0.0;
	Counted = 0;
	for(int i; i < LINKS; i++)
	{
		if(!L[i].Chan)
			continue;

		path[0] = 0;
		if(L[i].File != -1)
			Files_GetPath(L[i].File, path, sizeof(path));
		PrintToServer("  %d: %s %s %d%%, files %d, KB %d, packets %d, lost %d, restarts %d, incomplete %d, takes %d KB/s, missing %d", i, L[i].Taken ? "busy" : "idle", path,
			L[i].Total ? L[i].Confirmed * 100 / L[i].Total : 0, L[i].Files, L[i].Bytes / 1024, L[i].Sent, L[i].Lost, L[i].Restarts, L[i].Incomplete, RoundFloat(L[i].Speed / 1024.0), Players_Missing(i));
	}
	return Plugin_Handled;
}

#if defined LAB
static void Remember(Address chan)
{
	int old;
	for(int i; i < sizeof(Seen); i++)
	{
		if(Seen[i] == chan)
		{
			SeenAt[i] = GetGameTickCount();
			return;
		}
		if(SeenAt[i] < SeenAt[old])
			old = i;
	}
	Seen[old] = chan;
	SeenAt[old] = GetGameTickCount();
}

static Action Sender_LabAway(int args)
{
	LabAway = true;
	Sender_MapEnd();
	CreateTimer(GetCmdArgFloat(1), Sender_LabBack);
	return Plugin_Handled;
}

static Action Sender_LabBack(Handle timer)
{
	LabAway = false;
	return Plugin_Stop;
}

static Action Sender_Lab(int args)
{
	int link = MAXPLAYERS + 1;
	for(int i; i < sizeof(Seen) && link < LINKS; i++)
	{
		if(Seen[i] && GetGameTickCount() - SeenAt[i] < 66)
		{
			L[link].Chan = Seen[i];
			L[link].User = 0;
			Sender_ForgetSpeed(link);
			Players_PutInServer(link);
			PrintToServer("[FILESTREAM] link %d", link);
			link++;
		}
	}
	return Plugin_Handled;
}
#endif
