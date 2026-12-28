Database Db;
static StringMap Saved;		// What the state table holds, so nothing is written twice

void Database_PluginStart()
{
	Saved = new StringMap();
	char error[256];
	KeyValues kv = new KeyValues("filestream");
	kv.SetString("driver", "sqlite");
	kv.SetString("database", "filestream");
	Db = SQL_ConnectCustom(kv, error, sizeof(error), true);
	delete kv;
	if(!Db)
	{
		Log(0, "no database, so every visit starts from nothing: %s", error);
		return;
	}

	// Otherwise every write waits for the disk about four times. When any plugin is unloaded, SourceMod makes the
	// whole server wait until all queued writes are done, and FF2 unloads its ability plugins at every map change.
	// After a power cut the last writes can be gone, which only means that a player gets those files again
	SQL_FastQuery(Db, "PRAGMA journal_mode = WAL");
	SQL_FastQuery(Db, "PRAGMA synchronous = NORMAL");

	SQL_FastQuery(Db, "CREATE TABLE IF NOT EXISTS player (account INTEGER PRIMARY KEY, marker TEXT, uploads INTEGER, seen INTEGER)");
	SQL_FastQuery(Db, "CREATE TABLE IF NOT EXISTS file (id INTEGER PRIMARY KEY, path TEXT UNIQUE)");
	SQL_FastQuery(Db, "CREATE TABLE IF NOT EXISTS has (account INTEGER, file INTEGER, PRIMARY KEY (account, file)) WITHOUT ROWID");
	SQL_FastQuery(Db, "CREATE TABLE IF NOT EXISTS state (name TEXT PRIMARY KEY, value INTEGER)");
}

// Only while the plugin starts, because this waits for the disk
int Database_GetState(const char[] name)
{
	if(!Db)
		return 0;

	char query[128];
	FormatEx(query, sizeof(query), "SELECT value FROM state WHERE name = '%s'", name);
	DBResultSet results = SQL_Query(Db, query);
	int value = results && results.FetchRow() ? results.FetchInt(0) : 0;
	delete results;
	Saved.SetValue(name, value);
	return value;
}

void Database_SetState(const char[] name, int value, bool wait = false)
{
	int old;
	if(!Db || (!wait && Saved.GetValue(name, old) && old == value))
		return;

	Saved.SetValue(name, value);
	char query[128];
	FormatEx(query, sizeof(query), "REPLACE INTO state (name, value) VALUES ('%s', %d)", name, value);
	if(wait)
	{
		SQL_FastQuery(Db, query);
		return;
	}

	DataPack pack = new DataPack();
	pack.WriteString(name);
	Db.Query(StateSaved, query, pack);
}

static void StateSaved(Database db, DBResultSet results, const char[] error, DataPack pack)
{
	if(!results)
	{
		// So the next time it's written again
		char name[32];
		pack.Reset();
		pack.ReadString(name, sizeof(name));
		Saved.Remove(name);
		Log(0, "the database gives an error: %s", error);
	}
	delete pack;
}

void Database_Ignore(Database db, DBResultSet results, const char[] error, any data)
{
	if(!results)
		Log(0, "the database gives an error: %s", error);
}
