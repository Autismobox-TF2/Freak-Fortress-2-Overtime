/*
	What is kept between rounds and maps:
	"special_danmaku_killtrack": counts the boss's kills on its weapons
	The difficulty of "special_danmaku_soul"

	void DanmakuRecords_PluginStart()
	void DanmakuRecords_MapEnd()
	void DanmakuRecords_BossPrecached(BossData boss)
	void DanmakuRecords_BossCreated(int client, BossData boss)
	void DanmakuRecords_BossRemoved(int client)
	void DanmakuRecords_EntityCreated(int entity, const char[] classname)
	void DanmakuRecords_CacheRank(const char[] filename, int type, DBPriority priority)
	bool DanmakuRecords_GetRank(const char[] filename, int &rank)
	bool DanmakuRecords_ChangeRank(const char[] filename, int type, int change)
*/

#pragma semicolon 1
#pragma newdecls required

static Database DataBase;
static StringMap BossRank;
static StringMap BossKills;
static bool KillTrack[MAXTF2PLAYERS];

void DanmakuRecords_PluginStart()
{
	HookEvent("player_death", OnTrackedDeath, EventHookMode_Pre);
	
	if(SQL_CheckConfig("ff2"))
	{
		Database.Connect(Database_Connected, "ff2");
	}
	else
	{
		char error[512];
		Database db = SQLite_UseDatabase("ff2", error, sizeof(error));
		Database_Connected(db, error, 0);
	}
}

void DanmakuRecords_MapEnd()
{
	delete BossRank;
}

void DanmakuRecords_BossPrecached(BossData boss)
{
	AbilityData ability = boss.GetAbility("special_danmaku_killtrack");
	if(ability.IsMyPlugin())
	{
		char buffer[PLATFORM_MAX_PATH];
		boss.GetString("filename", buffer, sizeof(buffer));
		CacheBossKills(buffer);
	}
}

void DanmakuRecords_BossCreated(int client, BossData boss)
{
	if(!KillTrack[client])
	{
		AbilityData ability = boss.GetAbility("special_danmaku_killtrack");
		if(ability.IsMyPlugin())
		{
			char buffer[PLATFORM_MAX_PATH];
			boss.GetString("filename", buffer, sizeof(buffer));
			if(buffer[0])
				CacheBossKills(buffer, DBPrio_High);
			
			KillTrack[client] = true;
		}
	}
}

void DanmakuRecords_BossRemoved(int client)
{
	if(KillTrack[client])
	{
		KillTrack[client] = false;

		char buffer[PLATFORM_MAX_PATH];
		FF2R_GetBossData(client).GetString("filename", buffer, sizeof(buffer));
		if(buffer[0])
			SyncBossKills(buffer);
	}
}

void DanmakuRecords_EntityCreated(int entity, const char[] classname)
{
	if(!StrContains(classname, "tf_wea") || !StrContains(classname, "tf2c_wea") || !StrContains(classname, "tf_powerup_bottle"))
		SDKHook(entity, SDKHook_SpawnPost, WeaponSpawn);
}

bool DanmakuRecords_GetRank(const char[] filename, int &rank)
{
	return BossRank && BossRank.GetValue(filename, rank);
}

static Action OnTrackedDeath(Event event, const char[] name, bool dontBroadcast)
{
	int victim = GetClientOfUserId(event.GetInt("userid"));
	int attacker = GetClientOfUserId(event.GetInt("attacker"));
	if(!attacker || victim == attacker || !KillTrack[attacker] || !BossKills || !FF2R_GetBossData(attacker))
		return Plugin_Continue;
	
	char buffer[PLATFORM_MAX_PATH];
	FF2R_GetBossData(attacker).GetString("filename", buffer, sizeof(buffer));
	if(buffer[0])
	{
		int kills;
		if(BossKills.GetValue(buffer, kills))
		{
			kills++;
			BossKills.SetValue(buffer, kills);

			int entity, i;
			while(TF2_GetItem(attacker, entity, i))
			{
				ApplyKillStrange(entity, kills);
			}
			
			i = 0;
			while(TF2U_GetWearable(attacker, entity, i))
			{
				ApplyKillStrange(entity, kills);
			}
		}
	}
	
	return Plugin_Continue;
}

void DanmakuRecords_CacheRank(const char[] filename, int type, DBPriority priority = DBPrio_Normal)
{
	if(DataBase)
	{
		if(!BossRank || !BossRank.ContainsKey(filename))
		{
			char map[64];
			if(type > 1)
			{
				strcopy(map, sizeof(map), "_any");
			}
			else
			{
				GetCurrentMap(map, sizeof(map));
			}

			Transaction tr = new Transaction();
			
			char buffer[512];
			DataBase.Format(buffer, sizeof(buffer), "SELECT rank FROM ff2_danmaku_v1 WHERE boss = '%s' AND map = '%s';", filename, map);
			tr.AddQuery(buffer);
			
			DataPack pack = new DataPack();
			pack.WriteString(map);
			pack.WriteString(filename);
			DataBase.Execute(tr, Database_CacheBossRank, Database_FailHandle, pack, priority);
		}
	}
}

bool DanmakuRecords_ChangeRank(const char[] filename, int type, int change)
{
	if(DataBase && change && BossRank && BossRank.ContainsKey(filename))
	{
		int value;
		BossRank.GetValue(filename, value);
		value += change;
		if(value > -5)
		{
			BossRank.SetValue(filename, value);
			
			char map[64];
			if(type > 1)
			{
				strcopy(map, sizeof(map), "_any");
			}
			else
			{
				GetCurrentMap(map, sizeof(map));
			}

			Transaction tr = new Transaction();
			
			char buffer[512];
			DataBase.Format(buffer, sizeof(buffer), "UPDATE ff2_danmaku_v1 SET rank = '%d' WHERE boss = '%s' AND map = '%s';", value, filename, map);
			tr.AddQuery(buffer);
			
			DataBase.Execute(tr, Database_Success, Database_Fail);
			return true;
		}
	}

	return false;
}

static void Database_CacheBossRank(Database db, DataPack pack, int numQueries, DBResultSet[] results, any[] queryData)
{
	char map[64], boss[PLATFORM_MAX_PATH], buffer[512];

	pack.Reset();
	pack.ReadString(buffer, sizeof(buffer));
	if(GetCurrentMap(map, sizeof(map)) && StrEqual(map, buffer))
	{
		if(!BossRank)
			BossRank = new StringMap();
		
		pack.ReadString(boss, sizeof(boss));
		if(results[0].FetchRow())
		{
			BossRank.SetValue(boss, results[0].FetchInt(0));
		}
		else
		{
			BossRank.SetValue(boss, 0);

			Transaction tr = new Transaction();

			DataBase.Format(buffer, sizeof(buffer), "INSERT INTO ff2_danmaku_v1 (boss, map) VALUES ('%s', '%s')", boss, map);
			tr.AddQuery(buffer);

			DataBase.Execute(tr, Database_Success, Database_Fail);
		}
	}

	delete pack;
}

static void CacheBossKills(const char[] filename, DBPriority priority = DBPrio_Normal)
{
	if(DataBase)
	{
		if(!BossKills || !BossKills.ContainsKey(filename))
		{
			Transaction tr = new Transaction();
			
			char buffer[512];
			DataBase.Format(buffer, sizeof(buffer), "SELECT kills FROM ff2_killtrack_v1 WHERE boss = '%s';", filename);
			tr.AddQuery(buffer);
			
			DataPack pack = new DataPack();
			pack.WriteString(filename);
			DataBase.Execute(tr, Database_CacheBossKills, Database_FailHandle, pack, priority);
		}
	}
}

static void SyncBossKills(const char[] filename)
{
	if(DataBase && BossKills && BossKills.ContainsKey(filename))
	{
		int value;
		BossKills.GetValue(filename, value);

		Transaction tr = new Transaction();
		
		char buffer[512];
		DataBase.Format(buffer, sizeof(buffer), "UPDATE ff2_killtrack_v1 SET kills = '%d' WHERE boss = '%s';", value, filename);
		tr.AddQuery(buffer);
		
		DataBase.Execute(tr, Database_Success, Database_Fail);
	}
}

static void Database_CacheBossKills(Database db, DataPack pack, int numQueries, DBResultSet[] results, any[] queryData)
{
	char boss[PLATFORM_MAX_PATH], buffer[512];

	pack.Reset();

	if(!BossKills)
		BossKills = new StringMap();
	
	pack.ReadString(boss, sizeof(boss));
	if(results[0].FetchRow())
	{
		BossKills.SetValue(boss, results[0].FetchInt(0));
	}
	else
	{
		BossKills.SetValue(boss, 0);

		Transaction tr = new Transaction();

		DataBase.Format(buffer, sizeof(buffer), "INSERT INTO ff2_killtrack_v1 (boss) VALUES ('%s')", boss);
		tr.AddQuery(buffer);

		DataBase.Execute(tr, Database_Success, Database_Fail);
	}

	delete pack;
}

static void Database_Connected(Database db, const char[] error, any data)
{
	if(db)
	{
		Transaction tr = new Transaction();
		
		tr.AddQuery("CREATE TABLE IF NOT EXISTS ff2_danmaku_v1 ("
		... "boss TEXT NOT NULL, "
		... "map TEXT NOT NULL, "
		... "rank INTEGER NOT NULL DEFAULT 0);");
		
		tr.AddQuery("CREATE TABLE IF NOT EXISTS ff2_killtrack_v1 ("
		... "boss TEXT NOT NULL, "
		... "kills INTEGER NOT NULL DEFAULT 0);");
		
		db.Execute(tr, Database_SetupCallback, Database_FailHandle, db);
	}
	else
	{
		LogError("[Database] %s", error);
	}
}

static void Database_SetupCallback(Database db, any data, int numQueries, DBResultSet[] results, any[] queryData)
{
	DataBase = data;
}

static void Database_Success(Database db, any data, int numQueries, DBResultSet[] results, any[] queryData)
{
}

static void Database_Fail(Database db, any data, int numQueries, const char[] error, int failIndex, any[] queryData)
{
	LogError("[Database] %s", error);
}

static void Database_FailHandle(Database db, any data, int numQueries, const char[] error, int failIndex, any[] queryData)
{
	LogError("[Database] %s", error);
	CloseHandle(data);
}

static void WeaponSpawn(int entity)
{
	RequestFrame(WeaponSpawnFrame, EntIndexToEntRef(entity));
}

static void WeaponSpawnFrame(int ref)
{
	if(BossKills)
	{
		int entity = EntRefToEntIndex(ref);
		if(entity != -1)
		{
			int client = GetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity");
			if(client > 0 && client <= MaxClients && KillTrack[client])
			{
				char buffer[PLATFORM_MAX_PATH];
				FF2R_GetBossData(client).GetString("filename", buffer, sizeof(buffer));
				if(buffer[0])
				{
					int kills;
					BossKills.GetValue(buffer, kills);
					ApplyKillStrange(entity, kills);
				}
			}
		}
	}
}

static void ApplyKillStrange(int weapon, int kills)
{
	Attrib_SetInt(weapon, "kill eater", 214, kills);
	if(HasEntProp(weapon, Prop_Send, "m_bDisguiseWearable"))
		Attrib_SetInt(weapon, "strange restriction type 1", 454, 64);
}
