/*
	Shows the normal model of the class to players who don't have the files of a model yet, and the real one to
	everyone else, without a second copy of any file.

	TF2 can show another model of the same entity to players with a "vision", such as Romevision for the robots of Mann
	vs. Machine. Players without the files get that vision, and the other model for it is the normal one. FF2 already
	uses it for the models of disguised Spies.

	The player's game must not even look at the real model before it has the files, because then it shows an ERROR
	until the next map. It looks at a custom model that has a name, so the name is left out for as long as someone waits.
	And it learns about its vision one frame later than about the model, so the vision has to be there first.
*/
#define VISION_NONE	0
#define VISION_ROME	3
#define VISION_FLAG	4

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

static char Model[MAXPLAYERS + 1][PLATFORM_MAX_PATH];
static int ModelSet[MAXPLAYERS + 1];
static bool Hidden[MAXPLAYERS + 1];			// Someone waits, so the name is left out
static int NamePointer[MAXPLAYERS + 1];
static bool Late[MAXPLAYERS + 1];			// Sees stand-ins now
static ArrayList Entities;					// Reference, set, model index of the stand-in
static int NameOffset = -1;
static float SafeAt[MAXPLAYERS + 1];		// From then on the player's game surely has the vision
static bool Delayed[MAXPLAYERS + 1];		// Gets the model once the player's own game has the vision
static bool Changed;

native bool TF2Attrib_SetByDefIndex(int entity, int index, float value);
native bool TF2Attrib_RemoveByDefIndex(int entity, int index);
#define VISION_ATTRIBUTE	406

#if defined LAB
static bool LabLate[MAXPLAYERS + 1];
#endif

void StandIns_PluginStart()
{
	Entities = new ArrayList(3);
	NameOffset = FindSendPropInfo("CTFPlayer", "m_iszCustomModel");
	HookEvent("player_death", StandIns_Death, EventHookMode_Pre);
	CreateTimer(0.1, StandIns_Timer, _, TIMER_REPEAT);
	AddNormalSoundHook(StandIns_Sound);
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			StandIns_PutInServer(client);
	}

	#if defined LAB
	RegServerCmd("filestream_lab_late", StandIns_Lab, "<userid> <0/1>: pretend that a bot doesn't have any files");
	RegServerCmd("filestream_lab_model", StandIns_LabModel, "<userid> <set> <model>");
	#endif
}

void StandIns_MapStart()
{
	for(int i; i < sizeof(ClassModels); i++)
	{
		PrecacheModel(ClassModels[i], true);
	}
}

void StandIns_MapEnd()
{
	Entities.Clear();
	for(int client; client <= MAXPLAYERS; client++)
	{
		Model[client][0] = 0;
		Hidden[client] = Late[client] = Delayed[client] = false;
	}
}

void StandIns_PluginEnd()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsClientInGame(client))
			continue;

		if(Late[client])
			SetVision(client, false);
		if(Model[client][0] && Hidden[client])
			ShowPlain(client);
	}
}

// Looked at in the next frame, once for everything that changes together
void StandIns_Changed()
{
	if(!Changed)
	{
		Changed = true;
		RequestFrame(StandIns_Update);
	}
}

static bool Waits(int client, int set)
{
	#if defined LAB
	if(IsFakeClient(client))
		return LabLate[client];
	#endif
	return !IsFakeClient(client) && !Players_HasSet(client, set, false);
}

static void StandIns_Update()
{
	Changed = false;
	bool late[MAXPLAYERS + 1], show[MAXPLAYERS + 1];

	// Before anyone gets the model, so the vision is there in time
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && (Players_LacksUrgent(client)
			#if defined LAB
			|| LabLate[client]
			#endif
			))
			late[client] = true;
	}

	for(int owner = 1; owner <= MaxClients; owner++)
	{
		if(!Model[owner][0] || !IsClientInGame(owner))
			continue;

		bool any;
		for(int client = 1; client <= MaxClients; client++)
		{
			if(IsClientInGame(client) && Waits(client, ModelSet[owner]))
				any = late[client] = true;
		}

		if(any && !Hidden[owner])
			show[owner] = true;
		else if(!any && Hidden[owner] && IsPlayerAlive(owner))
			ShowPlain(owner);
	}

	for(int i = Entities.Length - 1; i >= 0; i--)
	{
		int entity = EntRefToEntIndex(Entities.Get(i, 0));
		if(entity == INVALID_ENT_REFERENCE)
		{
			Entities.Erase(i);
			continue;
		}

		bool any;
		for(int client = 1; client <= MaxClients; client++)
		{
			if(IsClientInGame(client) && Waits(client, Entities.Get(i, 1)))
				any = late[client] = true;
		}
		SetOverride(entity, VISION_ROME, any ? Entities.Get(i, 2) : 0);
	}

	for(int client = 1; client <= MaxClients; client++)
	{
		if(late[client] != Late[client] && IsClientInGame(client))
		{
			Late[client] = late[client];
			if(Late[client])
				SafeAt[client] = GetGameTime() + 0.25 + (IsFakeClient(client) ? 0.0 : GetClientLatency(client, NetFlow_Both) * 2.0);
			SetVision(client, late[client]);
			Log(2, "%N %s", client, late[client] ? "sees stand-ins" : "sees the real models");
		}
	}

	for(int owner = 1; owner <= MaxClients; owner++)
	{
		if(show[owner])
			ShowHidden(owner);
	}
}

static void SetOverride(int entity, int vision, int model)
{
	if(GetEntProp(entity, Prop_Send, "m_nModelIndexOverrides", _, vision) != model)
		SetEntProp(entity, Prop_Send, "m_nModelIndexOverrides", model, _, vision);
}

// The game takes the attributes of a script away at every spawn and death, but not those of TF2Attributes
static bool Stays()
{
	return GetFeatureStatus(FeatureType_Native, "TF2Attrib_SetByDefIndex") == FeatureStatus_Available;
}

static void SetVision(int client, bool on)
{
	if(Stays())
	{
		if(on)
			TF2Attrib_SetByDefIndex(client, VISION_ATTRIBUTE, float(VISION_FLAG));
		else
			TF2Attrib_RemoveByDefIndex(client, VISION_ATTRIBUTE);
		return;
	}

	SetVariantString(on ? "self.AddCustomAttribute(`vision opt in flags`, 4, -1)" : "self.RemoveCustomAttribute(`vision opt in flags`)");
	AcceptEntityInput(client, "RunScriptCode");
}

static void ShowPlain(int client)
{
	Hidden[client] = Delayed[client] = false;
	SDKUnhook(client, SDKHook_SetTransmit, StandIns_Transmit);
	SetVariantString(Model[client]);
	AcceptEntityInput(client, "SetCustomModelWithClassAnimations");
	SetOverride(client, VISION_NONE, 0);
	SetOverride(client, VISION_ROME, 0);
}

static void ShowHidden(int client)
{
	int class = GetEntProp(client, Prop_Send, "m_iClass");
	if(class < 1 || class >= sizeof(ClassModels))
		return;

	if(Late[client] && SafeAt[client] > GetGameTime())
	{
		// A player's own game can't be kept from seeing itself
		Delayed[client] = true;
		return;
	}
	Delayed[client] = false;

	// The server itself keeps the real model, for where shots hit
	SetVariantString(Model[client]);
	AcceptEntityInput(client, "SetCustomModelWithClassAnimations");
	NamePointer[client] = GetEntData(client, NameOffset);
	SetOverride(client, VISION_NONE, PrecacheModel(Model[client]));
	SetOverride(client, VISION_ROME, PrecacheModel(ClassModels[class]));
	SetEntData(client, NameOffset, 0, 4, true);
	if(!Hidden[client])
		SDKHook(client, SDKHook_SetTransmit, StandIns_Transmit);
	Hidden[client] = true;
}

static Action StandIns_Transmit(int entity, int client)
{
	return entity != client && client > 0 && client <= MaxClients && Late[client] && SafeAt[client] > GetGameTime() ? Plugin_Handled : Plugin_Continue;
}

void StandIns_PutInServer(int client)
{
	SDKHook(client, SDKHook_SpawnPost, StandIns_SpawnPost);
}

static void StandIns_SpawnPost(int client)
{
	if(Late[client] && IsClientInGame(client))
		SetVision(client, true);
}

// The ragdoll takes the model by its name
static Action StandIns_Death(Event event, const char[] name, bool dontBroadcast)
{
	int client = GetClientOfUserId(event.GetInt("userid"));
	if(!client || (event.GetInt("death_flags") & TF_DEATHFLAG_DEADRINGER))
		return Plugin_Continue;

	if(Hidden[client])
	{
		SetEntData(client, NameOffset, NamePointer[client], 4, true);
		if(Late[client])
			SetOverride(client, VISION_NONE, GetEntProp(client, Prop_Send, "m_nModelIndexOverrides", _, VISION_ROME));
	}

	if(Late[client] && !Stays())
	{
		// The vision goes away in this tick, so it starts over
		SafeAt[client] = GetGameTime() + 0.5 + (IsFakeClient(client) ? 0.0 : GetClientLatency(client, NetFlow_Both) * 2.0);
		RequestFrame(StandIns_AfterDeath, GetClientUserId(client));
	}

	return Plugin_Continue;
}

void StandIns_EntityCreated(int entity, const char[] classname)
{
	if(StrEqual(classname, "tf_ragdoll"))
		SDKHook(entity, SDKHook_SetTransmit, StandIns_Ragdoll);
}

static Action StandIns_Ragdoll(int entity, int client)
{
	if(client < 1 || client > MaxClients || !Late[client])
		return Plugin_Continue;

	int owner = GetEntPropEnt(entity, Prop_Send, "m_hPlayer");
	if(owner < 1 || owner > MaxClients || !Hidden[owner])
		return Plugin_Continue;

	SetEdictFlags(entity, GetEdictFlags(entity) & ~FL_EDICT_ALWAYS);
	return Plugin_Handled;
}

static void StandIns_AfterDeath(int user)
{
	int client = GetClientOfUserId(user);
	if(client && IsClientInGame(client) && Late[client])
		SetVision(client, true);
}

static Action StandIns_Timer(Handle timer)
{
	// Other plugins and TF2 itself put a model back now and then
	for(int client = 1; client <= MaxClients; client++)
	{
		if((Delayed[client] || (Hidden[client] && GetEntData(client, NameOffset))) && IsClientInGame(client) && IsPlayerAlive(client))
			ShowHidden(client);
	}
	return Plugin_Continue;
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

any Native_SetPlayerModel(Handle plugin, int params)
{
	int client = GetNativeCell(1);
	if(client < 1 || client > MaxClients || !IsClientInGame(client))
		return ThrowNativeError(SP_ERROR_NATIVE, "Client %d is not in the game", client);

	char name[64], model[PLATFORM_MAX_PATH];
	GetNativeString(2, name, sizeof(name));
	GetNativeString(3, model, sizeof(model));
	StandIns_SetModel(client, name, model);
	return 0;
}

static void StandIns_SetModel(int client, const char[] name, const char[] model)
{
	strcopy(Model[client], sizeof(Model[]), model);
	int set = model[0] ? Files_FindSet(name) : -1;
	if(set == -1)
	{
		// Nothing to wait for
		ShowPlain(client);
		Model[client][0] = 0;
		StandIns_Changed();
		return;
	}

	ModelSet[client] = set;

	// At once, because a single game update with the real model is enough for an ERROR
	bool any;
	for(int other = 1; other <= MaxClients && !any; other++)
	{
		any = IsClientInGame(other) && Waits(other, set);
	}

	Hidden[client] = false;
	StandIns_Update();
	if(any && !Hidden[client])
		ShowHidden(client);
	else if(!any)
		ShowPlain(client);
}

any Native_SetEntityStandIn(Handle plugin, int params)
{
	int entity = GetNativeCell(1);
	if(!IsValidEntity(entity))
		return ThrowNativeError(SP_ERROR_NATIVE, "Entity %d is invalid", entity);

	char name[64], model[PLATFORM_MAX_PATH];
	GetNativeString(2, name, sizeof(name));
	GetNativeString(3, model, sizeof(model));
	int set = Files_FindSet(name);
	if(set == -1)
		return 0;

	int index = Entities.Push(EntIndexToEntRef(entity));
	Entities.Set(index, set, 1);
	Entities.Set(index, PrecacheModel(model), 2);
	SDKHook(entity, SDKHook_SetTransmit, StandIns_Transmit);
	StandIns_Update();
	return 0;
}

any Native_StandInsShown(Handle plugin, int params)
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(Late[client])
			return true;
	}
	return false;
}

void StandIns_Left(int client)
{
	Model[client][0] = 0;
	Hidden[client] = Late[client] = Delayed[client] = false;
	#if defined LAB
	LabLate[client] = false;
	#endif
	StandIns_Changed();
}

#if defined LAB
static Action StandIns_Lab(int args)
{
	int client = GetClientOfUserId(GetCmdArgInt(1));
	if(client)
		LabLate[client] = view_as<bool>(GetCmdArgInt(2));
	StandIns_Changed();
	return Plugin_Handled;
}

static Action StandIns_LabModel(int args)
{
	char name[64], model[PLATFORM_MAX_PATH];
	GetCmdArg(2, name, sizeof(name));
	GetCmdArg(3, model, sizeof(model));
	StandIns_SetModel(GetClientOfUserId(GetCmdArgInt(1)), name, model);
	return Plugin_Handled;
}
#endif
