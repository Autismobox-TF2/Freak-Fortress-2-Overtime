/*
	If everything on the server is there and works with the current version of TF2
*/

#pragma semicolon 1
#pragma newdecls required

#define FILE_LIBRARIES	"configs/ff2_test_libraries.txt"

void Server_Run()
{
	Test_Run("server: plugins run", Server_Plugins);
	Test_Run("server: optional plugins and extensions", Server_Libraries);
	Test_Run("server: bosses are loaded", Server_Bosses);
	Test_Run("server: SourceTV can't be the boss", Server_SourceTV);
}

static void Server_Plugins()
{
	char name[PLATFORM_MAX_PATH];
	Handle iter = GetPluginIterator();
	while(MorePlugins(iter))
	{
		Handle plugin = ReadPlugin(iter);
		GetPluginFilename(plugin, name, sizeof(name));
		
		PluginStatus status = GetPluginStatus(plugin);
		Check(status == Plugin_Running, "%s has status %d, see the error log", name, status);
	}
	delete iter;
}

// tests/run.py writes down what it installed. Without this check, a test with them could pass without using them
static void Server_Libraries()
{
	char path[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, path, sizeof(path), FILE_LIBRARIES);
	File file = OpenFile(path, "r");
	Check(file != null, "%s is missing", path);
	if(!file)
		return;
	
	char name[64];
	while(file.ReadLine(name, sizeof(name)))
	{
		TrimString(name);
		if(name[0])
			Check(LibraryExists(name), "%s is installed, but not loaded", name);
	}
	delete file;
}

static void Server_Bosses()
{
	Check(Enabled, "the gamemode is off on this map");
	
	// Every config in the folder is in the boss list of the test server
	char path[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, path, sizeof(path), FOLDER_CONFIGS);
	DirectoryListing listing = OpenDirectory(path);
	
	int files;
	FileType type;
	while(listing.GetNext(path, sizeof(path), type))
	{
		if(type != FileType_File)
			continue;
		
		files++;
		ReplaceString(path, sizeof(path), ".cfg", "");
		Check(Bosses_GetByName(path, true, _, _, "filename") != -1, "%s did not load", path);
	}
	delete listing;
	
	CheckInt(Bosses_GetConfigLength(), files, "amount of bosses");
}

static void Server_SourceTV()
{
	int tv;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && IsClientSourceTV(client))
			tv = client;
	}
	
	Check(tv != 0, "SourceTV isn't on");
	
	int[] players = new int[MaxClients];
	int amount = Preference_GetBossQueue(players, MaxClients, 1);
	for(int i; i < amount; i++)
	{
		Check(players[i] != tv, "SourceTV is number %d in the queue, team %d, alive %d", i + 1, GetClientTeam(tv), IsPlayerAlive(tv));
	}
}
