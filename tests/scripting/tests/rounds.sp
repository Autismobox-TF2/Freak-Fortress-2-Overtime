/*
	Whole rounds with bots, one for each boss

	A round goes through a list of steps. A step is called every frame until it returns true, and then the next one begins.
	A step that takes too long fails, and the round after it begins.
*/

#pragma semicolon 1
#pragma newdecls required

#define BOTS			10
#define STEP_TIMEOUT	40.0
#define TEST_BOSS		"ff2_test_boss"

typedef StepFunc = function bool ();

static ArrayList Steps;		// DataPack for each function, because an ArrayList can't hold one
static int Special = -1;	// Boss of this round
static int Step;
static float StepSince;
static float WaitUntil;
static int Boss;			// Client
static int Winner;
static int EnemiesBefore;

void Rounds_Start()
{
	HookEvent("teamplay_round_win", OnRoundWin);
	
	ServerCommand("mp_waitingforplayers_cancel 1");
	for(int i; i < BOTS; i++)
	{
		// These bots stand still, so that every run is the same
		ServerCommand("bot -team %s -class %s", i % 2 ? "red" : "blue", i % 3 ? "soldier" : "medic");
	}
	
	Steps = new ArrayList();
	NextRound();
}

// False when every boss had its round
bool Rounds_Frame()
{
	if(Special >= Bosses_GetConfigLength())
		return false;
	
	float time = GetGameTime();
	if(time < WaitUntil)
		return true;
	
	if(Step >= Steps.Length)
	{
		Test_End();
		NextRound();
		return true;
	}
	
	DataPack pack = Steps.Get(Step);
	pack.Reset();
	
	bool done;
	Call_StartFunction(null, pack.ReadFunction());
	if(Call_Finish(done) != SP_ERROR_NONE)
	{
		Check(false, "step %d stopped with an error, see the error log", Step + 1);
		StopRound();
	}
	else if(done)
	{
		Step++;
		StepSince = GetEngineTime();
	}
	else if(GetEngineTime() > StepSince + STEP_TIMEOUT)
	{
		Check(false, "step %d took too long, the round is at %d", Step + 1, RoundStatus);
		
		// When not a single round begins, the other bosses would only wait as long
		if(Step == 1)
		{
			Check(false, "the round didn't begin, so the %d bosses after this one aren't tested", Bosses_GetConfigLength() - Special - 1);
			Test_End();
			Special = Bosses_GetConfigLength();
			return false;
		}
		StopRound();
	}
	return true;
}

// So that the next boss gets its round, whatever went wrong in this one
static void StopRound()
{
	Step = Steps.Length;
	KillBosses();
}

static void KillBosses()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && Client(client).IsBoss && IsPlayerAlive(client))
			ForcePlayerSuicide(client);
	}
}

static void OnRoundWin(Event event, const char[] name, bool dontBroadcast)
{
	Winner = event.GetInt("team");
}

static void AddStep(StepFunc func)
{
	DataPack pack = new DataPack();
	pack.WriteFunction(func);
	Steps.Push(pack);
}

static void Wait(float seconds)
{
	WaitUntil = GetGameTime() + seconds;
}

static void NextRound()
{
	int length = Steps.Length;
	for(int i; i < length; i++)
	{
		CloseHandle(Steps.Get(i));
	}
	Steps.Clear();
	
	Special++;
	Step = 0;
	StepSince = GetEngineTime();
	
	ConfigMap cfg = Bosses_GetConfig(Special);
	if(!cfg)
		return;
	
	char filename[64];
	cfg.Get("filename", filename, sizeof(filename));
	
	char name[96];
	FormatEx(name, sizeof(name), "round: %s", filename);
	Test_Begin(name);
	
	AddStep(Step_Choose);
	AddStep(Step_Begin);
	AddStep(Step_Started);
	if(StrEqual(filename, TEST_BOSS))
	{
		AddStep(Step_Commands);
		AddStep(Step_RageCharge);
		AddStep(Step_RageUse);
		AddStep(Step_Slots);
		AddStep(Step_Passive);
		AddStep(Step_LoseLife);
		AddStep(Step_LastLifeRage);
	}
	else
	{
		AddStep(Step_Hurt);
		AddStep(Step_Rage);
	}
	AddStep(Step_KillEnemy);
	AddStep(Step_KilledEnemy);
	AddStep(Step_KillBoss);
	AddStep(Step_RoundOver);
}

static int FindEnemy()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && !Client(client).IsBoss && !Client(client).MinionType && IsPlayerAlive(client) && GetClientTeam(client) == Gamemode_MercTeam())
			return client;
	}
	return 0;
}

static void Hurt(int victim, int attacker, float damage)
{
	// Not as a number of the config, but through every hook that a real hit goes through
	SDKHooks_TakeDamage(victim, attacker, attacker, damage, DMG_CLUB, -1, NULL_VECTOR, NULL_VECTOR, false);
}

static int Uses(const char[] ability, const char[] key = "test uses")
{
	char buffer[128];
	FormatEx(buffer, sizeof(buffer), "%s.%s", ability, key);
	
	int uses;
	Client(Boss).Cfg.GetInt(buffer, uses);
	return uses;
}

static void CallMedic()
{
	FakeClientCommandEx(Boss, "voicemenu 0 0");
	Wait(0.3);
}

// ---- Every boss

static bool Step_Choose()
{
	ServerCommand("ff2_override #%d", Special);
	Winner = 0;
	return true;
}

// The round begins by itself, like it does for players
static bool Step_Begin()
{
	if(RoundStatus != 1)
		return false;
	
	Boss = FindClientOfBossIndex(0);
	if(Boss == -1)
		return false;
	
	// Still the round of the boss before, or the game began one before this boss was chosen
	int special = -1;
	Client(Boss).Cfg.GetInt("special", special);
	if(special != Special)
	{
		KillBosses();
		Wait(1.0);
		return false;
	}
	
	Wait(0.5);
	return true;
}

static bool Step_Started()
{
	ConfigMap cfg = Client(Boss).Cfg;
	
	Check(IsPlayerAlive(Boss), "the boss is dead");
	CheckInt(GetClientTeam(Boss), TFTeam_Blue, "team of the boss");
	
	// A boss can have a companion, which can have one too
	int bosses = 1;
	int companion = Special;
	while(bosses < BOTS && Bosses_GetConfig(companion).GetInt("companion", companion))
	{
		bosses++;
	}
	
	int enemies, found = 1;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsClientInGame(client) || IsClientSourceTV(client) || client == Boss)
			continue;
		
		if(Client(client).IsBoss)
			found++;
		
		if(GetClientTeam(client) == TFTeam_Red && IsPlayerAlive(client))
			enemies++;
	}
	CheckInt(found, bosses, "bosses");
	CheckInt(enemies, BOTS - bosses, "living enemies");
	CheckInt(PlayersAlive[TFTeam_Red], BOTS - bosses, "enemies that FF2 counted");
	CheckInt(PlayersAlive[TFTeam_Blue], bosses, "players on the team of the boss that FF2 counted");
	
	// The formula counts the enemies and the boss itself
	char formula[1024];
	if(cfg.Get("health_formula", formula, sizeof(formula)))
	{
		int health = RoundFloat(ParseExpr(formula, Formula_BasicValue, float(BOTS - bosses + 1)));
		CheckInt(Client(Boss).MaxHealth, health, "maximum health from \"%s\"", formula);
		CheckInt(GetClientHealth(Boss), health, "health at the start");
	}
	
	int weapon, pos, weapons;
	while(TF2_GetItem(Boss, weapon, pos))
	{
		weapons++;
	}
	Check(weapons > 0, "the boss has no weapon");
	Check(GetEntPropEnt(Boss, Prop_Send, "m_hActiveWeapon") != -1, "the boss holds no weapon");
	
	// This ability changes the class and model of the boss
	if(cfg.GetSection("special_danmaku_soul"))
		return true;
	
	char class[32];
	cfg.Get("class", class, sizeof(class));
	CheckInt(view_as<int>(TF2_GetPlayerClass(Boss)), StringToInt(class), "class of the boss");
	
	char model[PLATFORM_MAX_PATH], current[PLATFORM_MAX_PATH];
	if(cfg.Get("model", model, sizeof(model)))
	{
		GetEntPropString(Boss, Prop_Send, "m_iszCustomModel", current, sizeof(current));
		if(!WearsModel(model))
			CheckString(current, model, "model of the boss");
	}
	return true;
}

// Bosses that take the weapons of other classes can wear their model, to move like the class that a weapon is for
static bool WearsModel(const char[] model)
{
	int index = PrecacheModel(model);
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "tf_wearable")) != -1)
	{
		if(GetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity") == Boss && GetEntProp(entity, Prop_Send, "m_nModelIndex") == index)
			return true;
	}
	return false;
}

static bool Step_Hurt()
{
	int health = GetClientHealth(Boss);
	Client(Boss).SetCharge(0, 0.0);
	Hurt(Boss, FindEnemy(), 100.0);
	
	int damage = health - GetClientHealth(Boss);
	Check(damage > 0, "a hit did no damage");
	
	// Some bosses have no rage, but a menu instead
	float ragedamage = Client(Boss).RageDamage;
	if(ragedamage < 1.0 || ragedamage > 99999.0)
	{
		Step++;
		return true;
	}
	
	CheckFloat(Client(Boss).GetCharge(0), damage * 100.0 / ragedamage, "rage after %d damage", damage);
	
	Client(Boss).SetCharge(0, 100.0);
	CallMedic();
	return true;
}

static bool Step_Rage()
{
	Check(Client(Boss).GetCharge(0) < 100.0, "the rage was not used up");
	
	// Every ability on slot 0 has to be used
	StringMapSnapshot snap = Client(Boss).Cfg.Snapshot();
	int entries = snap.Length;
	for(int i; i < entries; i++)
	{
		int length = snap.KeyBufferSize(i) + 1;
		char[] ability = new char[length];
		snap.GetKey(i, ability, length);
		
		PackVal val;
		Client(Boss).Cfg.GetArray(ability, val, sizeof(val));
		if(val.tag != KeyValType_Section || GetSectionType(ability) != Section_Ability)
			continue;
		
		int slot = -999;
		char life[16];
		if(!val.cfg.GetInt("slot", slot) || slot || val.cfg.Get("life", life, sizeof(life)))
			continue;
		
		int forwards;
		val.cfg.GetInt("test forwards", forwards);
		CheckInt(forwards, 1, "uses of %s", ability);
	}
	delete snap;
	
	// Some rages take a while
	Wait(3.0);
	return true;
}

static bool Step_KillEnemy()
{
	Check(IsPlayerAlive(Boss), "the boss died by itself");
	
	int enemy = FindEnemy();
	Check(enemy != 0, "there are no enemies left");
	if(!enemy)
		return true;
	
	EnemiesBefore = PlayersAlive[TFTeam_Red];
	TF2_RemoveCondition(enemy, TFCond_Ubercharged);
	Hurt(enemy, Boss, 5000.0);
	Check(!IsPlayerAlive(enemy), "an enemy survived 5000 damage");
	Wait(0.2);
	return true;
}

static bool Step_KilledEnemy()
{
	Check(PlayersAlive[TFTeam_Red] < EnemiesBefore, "FF2 still counts %d enemies, there were %d", PlayersAlive[TFTeam_Red], EnemiesBefore);
	if(Uses("special_test_kill", "slot") == 4)
		CheckInt(Uses("special_test_kill"), 1, "uses of the ability for kills");
	
	return true;
}

static bool Step_KillBoss()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && Client(client).IsBoss && IsPlayerAlive(client))
		{
			Hurt(client, FindEnemy(), 1000000.0);
			Wait(0.1);
			return false;
		}
	}
	return true;
}

static bool Step_RoundOver()
{
	if(RoundStatus != 2)
		return false;
	
	CheckInt(Winner, TFTeam_Red, "team that won");
	return true;
}

// ---- Only the test boss, tests/configs/ff2_test_boss.cfg

// A bot never has admin rights, so any flag on a command keeps it out
static bool Step_Commands()
{
	int client = FindEnemy();
	Check(HasCommandAccess(client, "ff2_boss"), "a command without an override");
	
	AddCommandOverride("ff2_boss", Override_Command, ADMFLAG_GENERIC);
	Check(!HasCommandAccess(client, "ff2_boss"), "a locked command");
	Check(HasCommandAccess(client, "ff2_music"), "another command than the locked one");
	UnsetCommandOverride("ff2_boss", Override_Command);
	
	AddCommandOverride("haleparty", Override_Command, ADMFLAG_GENERIC);
	Check(!HasCommandAccess(client, "ff2_boss"), "a command that is locked under another name");
	
	AddCommandOverride("ff2_boss", Override_Command, 0);
	Check(HasCommandAccess(client, "ff2_boss"), "a command that is open under one of its names");
	UnsetCommandOverride("ff2_boss", Override_Command);
	UnsetCommandOverride("haleparty", Override_Command);
	
	Check(HasCommandAccess(client, "ff2_boss"), "a command after its overrides are gone");
	Check(!HasCommandAccess(client, "ff2_setcharge"), "an admin command without an override");
	return true;
}

static bool Step_RageCharge()
{
	CheckInt(Client(Boss).MaxHealth, 1000 + BOTS * 100, "maximum health");
	CheckInt(Client(Boss).Lives, 2, "lives");
	CheckInt(Client(Boss).Health, (1000 + BOTS * 100) * 2, "health of both lives together");
	
	int starts;
	Client(Boss).Cfg.GetInt("test starts", starts);
	CheckInt(starts, 1, "times that the start was announced");
	
	// 1000 damage is 100% rage
	int health = GetClientHealth(Boss);
	Client(Boss).SetCharge(0, 0.0);
	Hurt(Boss, FindEnemy(), 100.0);
	CheckFloat(Client(Boss).GetCharge(0), (health - GetClientHealth(Boss)) * 0.1, "rage from damage");
	
	Client(Boss).SetCharge(0, 149.0);
	Hurt(Boss, FindEnemy(), 100.0);
	CheckFloat(Client(Boss).GetCharge(0), 150.0, "rage above its maximum");
	
	Client(Boss).SetCharge(0, 90.0);
	CallMedic();
	return true;
}

// It costs 40% each time
static bool Step_RageUse()
{
	int uses = Uses("rage_test_all");
	CheckFloat(Client(Boss).GetCharge(0), 90.0 - uses * 40.0, "rage after %d uses", uses);
	CheckInt(Uses("rage_test_last_life"), 0, "uses of an ability for the last life");
	
	if(uses < 1 || uses > 2)
	{
		Check(false, "the rage was used %d times", uses);
		return true;
	}
	
	if(uses == 1)
	{
		CallMedic();
		return false;
	}
	
	// There is 10% left
	CheckInt(view_as<int>(Bosses_UseRage(Boss)), view_as<int>(Plugin_Continue), "result of a rage without enough charge");
	CheckInt(Uses("rage_test_all"), 2, "uses after a rage without enough charge");
	return true;
}

static bool Step_Slots()
{
	Bosses_UseSlot(Boss, 25, 25);
	CheckInt(Uses("special_test_first"), 1, "uses of slot 25");
	CheckInt(Uses("special_test_second"), 0, "uses of slot 26 when only 25 is used");
	
	Bosses_UseSlot(Boss, 25, 26);
	CheckInt(Uses("special_test_first"), 2, "uses of slot 25 when 25 to 26 are used");
	CheckInt(Uses("special_test_second"), 1, "uses of slot 26 when 25 to 26 are used");
	CheckInt(Uses("special_test_blocked"), 0, "uses of an ability that a plugin blocks");
	CheckInt(Uses("special_test_other"), 0, "uses of an ability of another plugin");
	CheckInt(Uses("special_test_other", "test forwards"), 1, "times that every plugin heard of an ability of another plugin");
	CheckInt(Uses("rage_test_all"), 2, "uses of slot 0 when another is used");
	return true;
}

static bool Step_Passive()
{
	return Uses("special_test_passive") > 3;
}

static bool Step_LoseLife()
{
	Check(GetClientHealth(Boss) > 500, "the boss has too little health left for this");
	Hurt(Boss, FindEnemy(), GetClientHealth(Boss) + 100.0);
	
	Check(IsPlayerAlive(Boss), "the boss died with a life left");
	CheckInt(Client(Boss).Lives, 1, "lives");
	CheckInt(Uses("special_test_life"), 1, "uses of the ability for losing a life");
	
	int health = GetClientHealth(Boss);
	Check(health > 1000 && health <= Client(Boss).MaxHealth, "the new life has %d health", health);
	
	Client(Boss).SetCharge(0, 40.0);
	CallMedic();
	return true;
}

static bool Step_LastLifeRage()
{
	CheckInt(Uses("rage_test_last_life"), 1, "uses of an ability for the last life");
	CheckInt(Uses("rage_test_all"), 3, "uses of an ability for every life");
	return true;
}
