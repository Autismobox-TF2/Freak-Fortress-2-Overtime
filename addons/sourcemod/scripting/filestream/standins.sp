/*
	Shows a normal TF2 model to players who don't have the files of a model yet, and the real one to everyone else,
	without a second copy of any file. It finds the models by itself, so other plugins do nothing for it.

	TF2 can show another model of the same entity to players with a "vision", such as the one of Halloween. Players
	without the files get that vision, and the other model for it is the normal one. A model that has no normal one
	is left out for them. FF2 uses the vision of Rome for the models of disguised Spies, which goes together with this,
	because the game looks at the one of Halloween first. On Halloween and at a full moon everyone has that one, so then
	this takes the one of Rome too. FF2 only shares it then for as long as someone waits, see FileStream_OnVisionUsed.

	The player's game must not even look at the real model before it has the files, because then it shows an ERROR
	until the next map. It looks at a custom model that has a name, so the name is left out for as long as someone waits.
	And it learns about its vision one frame later than about the model, so the vision has to be there first. Of itself
	a player's game also loads the server's own model, because it predicts its own player. So for as long as a player
	waits for their own model, the normal one stands there while the update is made.

	A player who just joined has a busy game, which can read many updates in one frame. So nothing with a model that the
	player misses goes out until the game has answered in a few frames after the vision was sent. A game that sees a
	player for the first time also loads that player's own model number, so while someone waits this is a normal one too.

	The server's list of models can also tell the player's game to load a model at once. A custom model always gets that
	mark, so it's taken off again before the list goes out. Without it a model loads when it's first seen.

	The scan runs right before the game makes an update for the players, so no update goes out with a wrong model.
*/
#define VISION_ATTRIBUTE	406
#define MODES				4
#define PRELOAD				2		// The mark in the list of models
#define TAUNT_WAIT			10.0
#define WATCH_TIME			0.5		// Plugins give a new entity its model a little later
#define VISION_UPDATES		3		// So many updates carry the vision before an answer counts
#define VISION_ANSWERS		3		// So many frames of the player's game after that
#define VISION_WAIT			10.0	// Longer than this nobody has to miss a boss

static const char ClassModels[][] =
{
	"models/player/scout.mdl",
	"models/player/scout.mdl",
	"models/player/sniper.mdl",
	"models/player/soldier.mdl",
	"models/player/demo.mdl",
	"models/player/medic.mdl",
	"models/player/heavy.mdl",
	"models/player/pyro.mdl",
	"models/player/spy.mdl",
	"models/player/engineer.mdl"
};

native bool TF2Attrib_SetByDefIndex(int entity, int index, float value);
native bool TF2Attrib_RemoveByDefIndex(int entity, int index);

static int Mode, Flag;						// The vision, as a place in m_nModelIndexOverrides and as a flag
static bool Active;							// Some player doesn't have everything
static bool Used;							// Some player has the vision
static bool Changed;
static int LastScan;						// Tick
static int NameOffset = -1;

static int IndexFile[4096];					// File of a precached model, -1 for none of ours, -2 for not known yet

static char Model[MAXPLAYERS + 1][PLATFORM_MAX_PATH];
static int ModelFile[MAXPLAYERS + 1];		// -1 for a model that isn't ours
static int LastName[MAXPLAYERS + 1];		// Pointer to the name
static int LastIndex[MAXPLAYERS + 1];		// The server's own model
static bool Hidden[MAXPLAYERS + 1];			// Someone waits, so the name is left out
static int Swapped[MAXPLAYERS + 1];		// The server's own model, while the update is made
static float TauntUntil[MAXPLAYERS + 1];
static int SeenName[MAXPLAYERS + 1];		// To see when a model is new
static bool Fresh[MAXPLAYERS + 1];
static bool Delayed[MAXPLAYERS + 1];		// Gets the model once the player's own game has the vision
static bool Disguise[MAXPLAYERS + 1];		// Only looks like a player with a model of ours
static int Before[MAXPLAYERS + 1];			// What another plugin put in our place

static bool Late[MAXPLAYERS + 1];			// Has the vision
static float SafeAt[MAXPLAYERS + 1];		// Not before then
static float PlaysSince[MAXPLAYERS + 1];	// When the player's game sent its first move, 0 for not yet
static float VisionSince[MAXPLAYERS + 1];
static int Updates[MAXPLAYERS + 1];			// Sent since the player got the vision
static int UpdateSeq[MAXPLAYERS + 1];		// Number of the last one that has to arrive
static int Answers[MAXPLAYERS + 1];			// Packets of the player's game after it, at most one per frame
static int LastPacket[MAXPLAYERS + 1];		// Of the player's game

static ArrayList Watch;						// New entities: reference, until when
static int Normal[2048];						// World model of a weapon before a plugin gave it another
static ArrayList Shown;						// Entities with a model of ours: reference, file, leave out, what was in our place, ours, what was in 1 and 2, in the world model, in 0

#if defined LAB
static bool LabLate[MAXPLAYERS + 1];
static int LabHoliday = -1;
#endif

void StandIns_PluginStart()
{
	Watch = new ArrayList(2);
	Shown = new ArrayList(9);
	NameOffset = FindSendPropInfo("CTFPlayer", "m_iszCustomModel");
	HookEvent("player_death", StandIns_Death, EventHookMode_Pre);
	CreateTimer(1.0, StandIns_Timer, _, TIMER_REPEAT);
	AddNormalSoundHook(StandIns_Sound);
	Reset();
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			StandIns_PutInServer(client);
	}

	#if defined LAB
	RegServerCmd("filestream_lab_holiday", StandIns_LabHoliday, "<0/1>: which vision to use");
	RegServerCmd("filestream_lab_late", StandIns_Lab, "<userid> <0/1>: pretend that a bot doesn't have any files");
	#endif
}

// Whether everyone has the vision of Halloween. TF2_IsHolidayActive of SourceMod 1.12.0.7268 says yes on every day,
// so this asks the game itself
static bool IsHoliday()
{
	// While the server starts there's no game yet to ask. The map start comes here again
	if(FindEntityByClassname(-1, "tf_gamerules") == -1)
		return false;

	int entity = CreateEntityByName("info_target");
	if(entity == -1)
		return false;

	SetEntProp(entity, Prop_Data, "m_iHammerID", 0);
	SetVariantString("if(IsHolidayActive(Constants.EHoliday.kHoliday_HalloweenOrFullMoon)) NetProps.SetPropInt(self, `m_iHammerID`, 1)");
	AcceptEntityInput(entity, "RunScriptCode");
	bool holiday = GetEntProp(entity, Prop_Data, "m_iHammerID") == 1;
	RemoveEntity(entity);
	return holiday;
}

static void Reset()
{
	bool holiday = IsHoliday();
	#if defined LAB
	if(LabHoliday != -1)
		holiday = view_as<bool>(LabHoliday);
	#endif
	Mode = holiday ? 3 : 2;
	Flag = holiday ? 4 : 2;
	Used = false;
	Watch.Clear();
	Shown.Clear();
	StandIns_NewFiles();
	for(int client; client <= MAXPLAYERS; client++)
	{
		Forget(client);
		Late[client] = Disguise[client] = false;
	}
}

static void Forget(int client)
{
	Model[client][0] = 0;
	ModelFile[client] = LastIndex[client] = -1;
	LastName[client] = 0;
	if(!Disguise[client])
		Before[client] = 0;
	Hidden[client] = Delayed[client] = false;
	Swapped[client] = 0;
}

void StandIns_MapStart()
{
	Reset();
	for(int i; i < sizeof(ClassModels); i++)
	{
		PrecacheModel(ClassModels[i], true);
	}
}

void StandIns_NewFiles()
{
	for(int i; i < sizeof(IndexFile); i++)
	{
		IndexFile[i] = -2;
	}
}

void StandIns_PluginEnd()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsClientInGame(client))
			continue;

		if(Late[client])
		{
			Late[client] = false;
			SetVision(client);
		}
		if(Hidden[client])
			ShowPlain(client);
	}

	for(int i; i < Shown.Length; i++)
	{
		int entity = EntRefToEntIndex(Shown.Get(i, 0));
		if(entity != INVALID_ENT_REFERENCE)
			PutBack(i, entity);
	}
}

void StandIns_PutInServer(int client)
{
	Forget(client);
	PlaysSince[client] = 0.0;
	SDKHook(client, SDKHook_SpawnPost, StandIns_SpawnPost);
	SDKHook(client, SDKHook_SetTransmit, StandIns_Player);
	StandIns_Changed();
}

void StandIns_Left(int client)
{
	Forget(client);
	Late[client] = Disguise[client] = false;
	PlaysSince[client] = 0.0;
	#if defined LAB
	LabLate[client] = false;
	#endif
	StandIns_Changed();
}

// Someone got or misses something else than before
void StandIns_Changed()
{
	Changed = true;
}

static Action StandIns_Timer(Handle timer)
{
	Changed = true;
	return Plugin_Continue;
}

static int ModelTable()
{
	static int table = INVALID_STRING_TABLE;
	if(table == INVALID_STRING_TABLE)
		table = FindStringTable("modelprecache");

	return table;
}

static int FileOf(int index)
{
	if(index < 1 || index >= sizeof(IndexFile))
		return -1;

	if(IndexFile[index] == -2)
	{
		int table = ModelTable();
		if(index >= GetStringTableNumStrings(table))
			return -1;

		char path[PLATFORM_MAX_PATH];
		ReadStringTable(table, index, path, sizeof(path));
		IndexFile[index] = path[0] ? Files_Find(path) : -1;
	}
	return IndexFile[index];
}

static void DontPreload(int index)
{
	if(FileOf(index) == -1 || GetStringTableDataLength(ModelTable(), index) != 1)
		return;

	char mark[8];		// With less room SourceMod leaves out a byte that looks like the start of a longer letter
	GetStringTableData(ModelTable(), index, mark, sizeof(mark));
	if(mark[0] & PRELOAD)
	{
		mark[0] &= ~PRELOAD;
		SetStringTableData(ModelTable(), index, mark, 1);
	}
}

// Whoever joins gets the whole list
void StandIns_Connecting()
{
	for(int i = 1; i < sizeof(IndexFile); i++)
	{
		DontPreload(i);
	}
}

static void DontPreloadAny()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			DontPreload(GetEntProp(client, Prop_Data, "m_nModelIndex"));
	}

	for(int i = Shown.Length - 1; i >= 0; i--)
	{
		int entity = EntRefToEntIndex(Shown.Get(i, 0));
		if(entity != INVALID_ENT_REFERENCE)
			DontPreload(GetEntProp(entity, Prop_Data, "m_nModelIndex"));
	}

	static int next;
	for(int i; i < 128; i++)
	{
		next = (next + 1) % sizeof(IndexFile);
		DontPreload(next);
	}
}

// Without anyone in the game there are no updates, but someone can be joining
void StandIns_Frame()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(Swapped[client] && IsClientInGame(client))
			SetEntProp(client, Prop_Data, "m_nModelIndex", Swapped[client]);
		Swapped[client] = 0;
	}

	if(LastScan < GetGameTickCount() - 1 || LastScan > GetGameTickCount())
		DontPreloadAny();
}

static bool Waits(int client, int file)
{
	#if defined LAB
	if(IsFakeClient(client))
		return LabLate[client];
	#endif
	return !IsFakeClient(client) && !Players_HasModel(client, file);
}

static bool AnyWaits(int file, bool late[MAXPLAYERS + 1])
{
	bool any;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && Waits(client, file))
			any = late[client] = true;
	}
	return any;
}

static void Scan()
{
	bool late[MAXPLAYERS + 1];
	if(Changed)
	{
		Changed = false;
		Active = false;
		for(int client = 1; client <= MaxClients && !Active; client++)
		{
			Active = IsClientInGame(client) && !IsFakeClient(client) && Players_LacksModels(client, FileStream_Later);
			#if defined LAB
			Active = Active || LabLate[client];
			#endif
		}
	}
	else if(!Active)
	{
		return;
	}

	// The vision goes first, so whatever is needed now can be shown at any moment. Not earlier, because with it
	// a player sees the normal model of everyone somebody else waits for
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && !IsFakeClient(client))
			late[client] = Active && Players_LacksModels(client, FileStream_Now);
		#if defined LAB
		if(LabLate[client])
			late[client] = true;
		#endif
	}

	bool any[MAXPLAYERS + 1], taunt;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && IsPlayerAlive(client))
		{
			FindModel(client);
			any[client] = ModelFile[client] != -1 && AnyWaits(ModelFile[client], late);
			if(any[client] || !Hidden[client])
				TauntUntil[client] = GetGameTime() + TAUNT_WAIT;
			else if(TF2_IsPlayerInCondition(client, TFCond_Taunting) && TauntUntil[client] > GetGameTime())
				any[client] = taunt = true;
		}
	}

	// Another model would break off the movements of a taunt, so whoever is about to see it waits until the end
	for(int client = 1; client <= MaxClients && taunt; client++)
	{
		if(Late[client])
			late[client] = true;
	}
	if(taunt)
		Changed = true;		// So it's looked at again in the next tick

	FindEntities();
	for(int i = Shown.Length - 1; i >= 0; i--)
	{
		AnyWaits(Shown.Get(i, 1), late);
	}

	bool used;
	for(int client = 1; client <= MaxClients && !used; client++)
	{
		used = late[client] && IsClientInGame(client);
	}

	if(used && !Used)
	{
		// Other plugins make room first. That can change which models there are, so everything is looked at again
		SetUsed(true);
		Scan();
		return;
	}

	bool ended = Used && !used;
	Used = used;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsClientInGame(client) || late[client] == Late[client])
			continue;

		Late[client] = late[client];
		if(Late[client])
			Unsafe(client, 0.25);
		SetVision(client);
		Log(2, "%N %s", client, late[client] ? "sees stand-ins" : "sees the real models");
	}

	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsClientInGame(client))
			continue;

		if(!IsPlayerAlive(client))
		{
			Swap(client, ClassModel(client));
			continue;
		}

		if(any[client])
			ShowHidden(client);
		else if(Hidden[client] || Delayed[client] || Disguise[client])
			ShowPlain(client);
	}

	for(int i = Shown.Length - 1; i >= 0; i--)
	{
		ShowEntity(i, late);
	}

	if(ended)
		SetUsed(false);
}

static void SetUsed(bool used)
{
	Used = used;
	Call_StartForward(ForwardVisionUsed);
	Call_PushCell(Flag);
	Call_PushCell(used);
	Call_Finish();
}

static void Unsafe(int client, float time)
{
	VisionSince[client] = GetGameTime();
	SafeAt[client] = VisionSince[client] + time + Trip(client);
	Updates[client] = Answers[client] = 0;
}

// Whether the game of a player with the vision surely knows about it
static bool IsSafe(int client)
{
	return SafeAt[client] <= GetGameTime() && (IsFakeClient(client) || Answers[client] >= VISION_ANSWERS);
}

void StandIns_Moves(int client)
{
	if(!PlaysSince[client])
		PlaysSince[client] = GetGameTime();
}

static void CountAnswers()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!Late[client] || Answers[client] >= VISION_ANSWERS || !IsClientInGame(client))
			continue;

		int next, arrived, last;
		if(!Sender_GetNumbers(client, next, arrived, last))
		{
			// Without the numbers there's only the time
			Answers[client] = VISION_ANSWERS;
			continue;
		}

		if(PlaysSince[client] && GetClientTeam(client) > 0)
		{
			float now = GetGameTime();
			if(now > SafeAt[client] + VISION_WAIT && now > PlaysSince[client] + VISION_WAIT)
			{
				Answers[client] = VISION_ANSWERS;
				Log(1, "%N doesn't answer about the vision", client);
			}
			else if(last != LastPacket[client] && Updates[client] >= VISION_UPDATES && arrived >= UpdateSeq[client] && ++Answers[client] == VISION_ANSWERS)
			{
				Log(2, "%N knows about the vision, after %.2f s", client, now - (PlaysSince[client] > VisionSince[client] ? PlaysSince[client] : VisionSince[client]));
			}
		}
		LastPacket[client] = last;
	}
}

static float Trip(int client)
{
	return IsFakeClient(client) ? 0.0 : GetClientLatency(client, NetFlow_Both) * 2.0;
}

/* Vision */

// The game takes the attributes of a script away at every spawn and death, but not those of TF2Attributes
static bool Stays()
{
	return GetFeatureStatus(FeatureType_Native, "TF2Attrib_SetByDefIndex") == FeatureStatus_Available;
}

static void SetVision(int client)
{
	// Another plugin can want a vision too
	int flags = StandIns_Vision(client);
	Call_StartForward(ForwardVision);
	Call_PushCell(client);
	Call_PushCellRef(flags);
	Call_Finish();

	if(Stays())
	{
		if(flags)
			TF2Attrib_SetByDefIndex(client, VISION_ATTRIBUTE, float(flags));
		else
			TF2Attrib_RemoveByDefIndex(client, VISION_ATTRIBUTE);
		return;
	}

	char code[96];
	if(flags)
		FormatEx(code, sizeof(code), "self.AddCustomAttribute(`vision opt in flags`, %d, -1)", flags);
	else
		strcopy(code, sizeof(code), "self.RemoveCustomAttribute(`vision opt in flags`)");
	SetVariantString(code);
	AcceptEntityInput(client, "RunScriptCode");
}

int StandIns_Vision(int client)
{
	return (client ? Late[client] : Used) ? Flag : 0;
}

static void StandIns_SpawnPost(int client)
{
	if(Late[client] && IsClientInGame(client))
		SetVision(client);
}

static void StandIns_AfterDeath(int user)
{
	int client = GetClientOfUserId(user);
	if(client && IsClientInGame(client) && Late[client])
		SetVision(client);
}

/* Players */

static int GetOverride(int entity, int mode)
{
	return GetEntProp(entity, Prop_Send, "m_nModelIndexOverrides", _, mode);
}

static void SetOverride(int entity, int mode, int model)
{
	if(GetOverride(entity, mode) != model)
		SetEntProp(entity, Prop_Send, "m_nModelIndexOverrides", model, _, mode);
}

static int ClassModel(int client)
{
	int class = GetEntProp(client, Prop_Send, "m_iClass");
	if(TF2_IsPlayerInCondition(client, TFCond_Disguised))
		class = GetEntProp(client, Prop_Send, "m_nDisguiseClass");

	return PrecacheModel(ClassModels[class < 1 || class >= sizeof(ClassModels) ? 1 : class]);
}

static void FindFresh()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		Fresh[client] = false;
		if(!IsClientInGame(client) || Hidden[client])
			continue;

		int name = GetEntData(client, NameOffset);
		Fresh[client] = name && (Delayed[client] || name != SeenName[client]);
		SeenName[client] = name;
	}
}

// Whether someone who has to see the normal model may not know about the vision yet
static bool TooEarly(int client)
{
	if(Late[client] && !IsSafe(client))
		return true;

	if(!Fresh[client] && !Delayed[client])
		return false;

	for(int other = 1; other <= MaxClients; other++)
	{
		if(IsClientInGame(other) && Late[other] && SafeAt[other] > GetGameTime() && Waits(other, ModelFile[client]))
			return true;
	}
	return false;
}

// Which model of ours a player has now, whoever gave it
static void FindModel(int client)
{
	int name = GetEntData(client, NameOffset);
	int index = GetEntProp(client, Prop_Data, "m_nModelIndex");
	if(name && (name != LastName[client] || !Hidden[client]))
	{
		if(name != LastName[client])
		{
			LastName[client] = name;
			GetEntPropString(client, Prop_Send, "m_iszCustomModel", Model[client], sizeof(Model[]));
			LastIndex[client] = index;
		}
		DontPreload(index);
		ModelFile[client] = Files_Find(Model[client]);
		Delayed[client] = false;
	}
	else if(!name && !Delayed[client] && (!Hidden[client] || index != LastIndex[client]))
	{
		// It was taken away
		if(Hidden[client])
		{
			SetOverride(client, 0, 0);
			SetOverride(client, Mode, Before[client]);
		}
		Forget(client);
	}

	if(ModelFile[client] != -1)
		return;

	// A disguised Spy can look like a boss
	static const int modes[] = {0, 1, 3};
	for(int i; i < sizeof(modes); i++)
	{
		int file = modes[i] == Mode ? -1 : FileOf(GetOverride(client, modes[i]));
		if(file != -1)
		{
			ModelFile[client] = file;
			return;
		}
	}
}

static void GiveModel(int client)
{
	SetVariantString(Model[client]);
	AcceptEntityInput(client, "SetCustomModelWithClassAnimations");
	DontPreload(GetEntProp(client, Prop_Data, "m_nModelIndex"));
}

static void Swap(int client, int model)
{
	int now = GetEntProp(client, Prop_Data, "m_nModelIndex");
	int file = FileOf(now);
	if(Swapped[client] || file == -1)
		return;

	bool any;
	for(int other = 1; other <= MaxClients && !any; other++)
	{
		any = IsClientInGame(other) && Late[other] && Waits(other, file);
	}
	if(!any)
		return;

	Swapped[client] = now;
	SetEntProp(client, Prop_Send, "m_nModelIndex", model);
}

static void ShowPlain(int client)
{
	bool hidden = Hidden[client];
	Hidden[client] = Delayed[client] = Disguise[client] = false;
	SetOverride(client, Mode, Before[client]);
	Before[client] = 0;
	if(!Model[client][0])
		return;

	GiveModel(client);
	LastName[client] = GetEntData(client, NameOffset);
	if(hidden)
		SetOverride(client, 0, 0);
}

static void ShowHidden(int client)
{
	int model = ClassModel(client);
	int now = GetOverride(client, Mode);
	if(!Hidden[client] && !Disguise[client] && now != model)
		Before[client] = now;

	if(!Model[client][0])
	{
		Disguise[client] = true;
		SetOverride(client, Mode, model);
		return;
	}

	if(TooEarly(client))
	{
		// Better a moment later than a moment without the player
		if(!Delayed[client])
		{
			SetVariantString("");
			AcceptEntityInput(client, "SetCustomModelWithClassAnimations");
			SetOverride(client, 0, 0);
		}
		Hidden[client] = false;
		Delayed[client] = true;
		return;
	}

	if(Delayed[client])
	{
		GiveModel(client);
		LastName[client] = GetEntData(client, NameOffset);
		LastIndex[client] = GetEntProp(client, Prop_Data, "m_nModelIndex");
		Delayed[client] = false;
	}

	// The server itself keeps the real model, for where shots hit
	SetOverride(client, 0, LastIndex[client]);
	SetOverride(client, Mode, model);
	if(GetEntData(client, NameOffset))
		SetEntData(client, NameOffset, 0, 4, true);
	Hidden[client] = true;
	Swap(client, model);
}

// The first call before every update looks at everything
static Action StandIns_Player(int entity, int client)
{
	if(LastScan != GetGameTickCount())
	{
		LastScan = GetGameTickCount();
		CountAnswers();
		FindFresh();
		if(Active || Changed)
			Scan();
		DontPreloadAny();
	}

	// An update for this player is being made. Without a team there may be no attributes yet
	if(entity == client && Late[client] && Updates[client] < VISION_UPDATES && GetClientTeam(client) > 0)
	{
		int arrived, last;
		Updates[client]++;
		Sender_GetNumbers(client, UpdateSeq[client], arrived, last);
	}

	return Active && entity != client && client > 0 && client <= MaxClients && Late[client] && !IsSafe(client)
		&& !Delayed[entity] && ModelFile[entity] != -1 && Waits(client, ModelFile[entity]) ? Plugin_Handled : Plugin_Continue;
}

// The ragdoll takes the model by its name
static Action StandIns_Death(Event event, const char[] name, bool dontBroadcast)
{
	int client = GetClientOfUserId(event.GetInt("userid"));
	if(!client || (event.GetInt("death_flags") & TF_DEATHFLAG_DEADRINGER))
		return Plugin_Continue;

	if(Hidden[client])
	{
		SetEntData(client, NameOffset, LastName[client], 4, true);
		if(Late[client])
			SetOverride(client, 0, ClassModel(client));
	}

	if(Late[client] && !Stays())
	{
		// The vision goes away in this tick, so it starts over
		Unsafe(client, 0.5);
		RequestFrame(StandIns_AfterDeath, GetClientUserId(client));
	}
	return Plugin_Continue;
}

/* Everything else: weapons, buildings, projectiles, props */

void StandIns_EntityCreated(int entity, const char[] classname)
{
	if(entity <= MaxClients || entity >= 2048)
		return;

	if(StrEqual(classname, "tf_ragdoll"))
	{
		SDKHook(entity, SDKHook_SetTransmit, StandIns_Ragdoll);
		return;
	}

	Normal[entity] = 0;
	if(!StrContains(classname, "tf_weapon") || StrEqual(classname, "saxxy"))
		SDKHook(entity, SDKHook_SpawnPost, StandIns_Weapon);

	int index = Watch.Push(EntIndexToEntRef(entity));
	Watch.Set(index, GetGameTime() + WATCH_TIME, 1);

	// These have another look on Halloween, which players with our vision shouldn't see
	if(Flag == 2 && !StrContains(classname, "item_healthkit"))
		SDKHook(entity, SDKHook_SpawnPost, StandIns_Healthkit);
}

static void StandIns_Weapon(int entity)
{
	int model = GetEntProp(entity, Prop_Send, "m_iWorldModelIndex");
	if(FileOf(model) == -1)
		Normal[entity] = model;
}

static void StandIns_Healthkit(int entity)
{
	SetOverride(entity, Mode, 0);
}

static void FindEntities()
{
	float now = GetGameTime();
	for(int i = Watch.Length - 1; i >= 0; i--)
	{
		int entity = EntRefToEntIndex(Watch.Get(i, 0));
		if(entity == INVALID_ENT_REFERENCE || !Look(entity) && view_as<float>(Watch.Get(i, 1)) < now)
			Watch.Erase(i);
	}

	// Models can change later too
	static int next;
	for(int i; i < 32; i++)
	{
		next = (next + 1) % 2048;
		if(next > MaxClients && IsValidEntity(next))
			Look(next);
	}
}

static bool Look(int entity)
{
	if(!IsValidEdict(entity) || !HasEntProp(entity, Prop_Send, "m_nModelIndexOverrides"))
		return true;

	int file = -1, own = FileOf(GetEntProp(entity, Prop_Send, "m_nModelIndex"));
	bool leave = own != -1;
	if(HasEntProp(entity, Prop_Send, "m_iWorldModelIndex"))
	{
		own = FileOf(GetEntProp(entity, Prop_Send, "m_iWorldModelIndex"));
		leave = own != -1 && !Normal[entity];
	}

	for(int mode; mode < MODES && file == -1; mode++)
	{
		file = FileOf(GetOverride(entity, mode));
	}

	if(file == -1)
		file = own;
	if(file == -1)
		return false;

	int ref = EntIndexToEntRef(entity);
	int i = Shown.FindValue(ref);
	if(i == -1)
	{
		i = Shown.Push(ref);
		for(int place = 3; place < 9; place++)
		{
			Shown.Set(i, 0, place);
		}
		SDKHook(entity, SDKHook_SetTransmit, StandIns_Entity);
	}
	Shown.Set(i, file, 1);
	Shown.Set(i, leave, 2);
	return true;
}

static void PutBack(int i, int entity)
{
	int ours = Shown.Get(i, 4);
	if(!ours)
		return;

	if(GetOverride(entity, Mode) == ours)
		SetOverride(entity, Mode, Shown.Get(i, 3));
	Shown.Set(i, 0, 4);
	if(Shown.Get(i, 7))
	{
		SetEntProp(entity, Prop_Send, "m_iWorldModelIndex", Shown.Get(i, 7));
		SetOverride(entity, 0, Shown.Get(i, 8));
		Shown.Set(i, 0, 7);
	}
	for(int mode = 1; mode < 3; mode++)
	{
		if(Shown.Get(i, 4 + mode))
			SetOverride(entity, mode, Shown.Get(i, 4 + mode));
		Shown.Set(i, 0, 4 + mode);
	}
}

static void ShowEntity(int i, const bool late[MAXPLAYERS + 1])
{
	int entity = EntRefToEntIndex(Shown.Get(i, 0));
	if(entity == INVALID_ENT_REFERENCE)
	{
		Shown.Erase(i);
		return;
	}

	bool any;
	for(int client = 1; client <= MaxClients && !any; client++)
	{
		any = late[client] && IsClientInGame(client) && Waits(client, Shown.Get(i, 1));
	}

	if(!any)
	{
		PutBack(i, entity);
		return;
	}

	if(Shown.Get(i, 2))
		return;		// Has no normal model, so it's left out

	int normal;
	if(HasEntProp(entity, Prop_Send, "m_iWorldModelIndex"))
	{
		normal = GetEntProp(entity, Prop_Send, "m_iWorldModelIndex");
		if(FileOf(normal) != -1)
		{
			// The game looks at this one whatever the vision is, so it moves to where the others see it
			Shown.Set(i, normal, 7);
			Shown.Set(i, GetOverride(entity, 0), 8);
			if(!GetOverride(entity, 0))
				SetOverride(entity, 0, normal);
			normal = Normal[entity];
			SetEntProp(entity, Prop_Send, "m_iWorldModelIndex", normal);
		}
	}
	else
	{
		normal = GetEntProp(entity, Prop_Send, "m_nModelIndex");
	}

	int now = GetOverride(entity, Mode);
	if(now != normal)
	{
		Shown.Set(i, now, 3);
		Shown.Set(i, normal, 4);
		SetOverride(entity, Mode, normal);
	}

	// The game looks at these before the one of Rome. Without them the others see the first, which is the same model
	for(int mode = 1; mode < 3 && Mode == 3; mode++)
	{
		int other = GetOverride(entity, mode);
		if(FileOf(other) != -1)
		{
			Shown.Set(i, other, 4 + mode);
			SetOverride(entity, mode, 0);
		}
	}
}

static Action LeaveOut(int entity)
{
	// With this the game doesn't ask at all
	SetEdictFlags(entity, GetEdictFlags(entity) & ~FL_EDICT_ALWAYS);
	return Plugin_Handled;
}

static Action StandIns_Entity(int entity, int client)
{
	if(!Active || client < 1 || client > MaxClients || !Late[client])
		return Plugin_Continue;

	int i = Shown.FindValue(EntIndexToEntRef(entity));
	if(i == -1 || !Waits(client, Shown.Get(i, 1)))
		return Plugin_Continue;

	return Shown.Get(i, 2) || !IsSafe(client) ? LeaveOut(entity) : Plugin_Continue;
}

static Action StandIns_Ragdoll(int entity, int client)
{
	if(client < 1 || client > MaxClients || !Late[client])
		return Plugin_Continue;

	int owner = GetEntPropEnt(entity, Prop_Send, "m_hPlayer");
	if(owner < 1 || owner > MaxClients || ModelFile[owner] == -1 || !Waits(client, ModelFile[owner]))
		return Plugin_Continue;

	return LeaveOut(entity);
}

// A sound that isn't there yet isn't played, so the player's game doesn't remember it as missing
static Action StandIns_Sound(int clients[MAXPLAYERS], int &numClients, char sample[PLATFORM_MAX_PATH], int &entity, int &channel, float &volume, int &level, int &pitch, int &flags, char soundEntry[PLATFORM_MAX_PATH], int &seed)
{
	if(!FileCount)
		return Plugin_Continue;

	int at;
	while(sample[at] && FindCharInString("*#@><^)}!?", sample[at]) != -1)
		at++;

	char path[PLATFORM_MAX_PATH];
	FormatEx(path, sizeof(path), "sound/%s", sample[at]);
	int file = Files_Find(path);
	if(file == -1)
		return Plugin_Continue;

	int count;
	for(int i; i < numClients; i++)
	{
		if(IsFakeClient(clients[i]) || Players_HasFile(clients[i], file))
			clients[count++] = clients[i];
	}

	if(count == numClients)
		return Plugin_Continue;

	numClients = count;
	return count ? Plugin_Changed : Plugin_Stop;
}

any Native_GetVision(Handle plugin, int params)
{
	int client = GetNativeCell(1);
	if(client < 0 || client > MaxClients)
		return ThrowNativeError(SP_ERROR_NATIVE, "Client %d is invalid", client);

	return StandIns_Vision(client);
}

#if defined LAB
static Action StandIns_LabHoliday(int args)
{
	LabHoliday = GetCmdArgInt(1);
	Reset();
	return Plugin_Handled;
}

static Action StandIns_Lab(int args)
{
	int client = GetClientOfUserId(GetCmdArgInt(1));
	if(client)
		LabLate[client] = view_as<bool>(GetCmdArgInt(2));
	StandIns_Changed();
	return Plugin_Handled;
}
#endif
