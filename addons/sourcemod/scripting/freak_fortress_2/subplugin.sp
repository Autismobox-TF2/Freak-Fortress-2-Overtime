/*
	If Freak Fortress loads late, give it time in the frame to actually load
*/

#pragma semicolon 1
#pragma newdecls required

static bool FF2REnabled;
static bool HasLoaded;

void Subplugin_PluginStart()
{
	FF2REnabled = LibraryExists("ff2r");
	HasLoaded = FF2REnabled;
	if(FF2REnabled)
		FF2R_PluginLoaded();
}

void Subplugin_LibraryAdded(const char[] name)
{
	if(!FF2REnabled && StrEqual(name, "ff2r"))
	{
		FF2REnabled = true;
		
		if(!HasLoaded)
		{
			HasLoaded = true;
			FF2R_PluginLoaded();
		}
	}
}

void Subplugin_LibraryRemoved(const char[] name)
{
	if(FF2REnabled && StrEqual(name, "ff2r"))
	{
		FF2REnabled = false;
	}
}

stock bool Subplugin_Enabled()
{
	return FF2REnabled;
}

// Also for when the plugin ends. Freak Fortress can be gone by then, and has removed its bosses
stock BossData Subplugin_GetBossData(int client)
{
	if(GetFeatureStatus(FeatureType_Native, "FF2R_GetBossData") != FeatureStatus_Available)
		return view_as<BossData>(null);
	
	return FF2R_GetBossData(client);
}

// For FF2R_PluginLoaded: sets up the bosses that were there before this plugin
stock void Subplugin_CreateBosses()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
		{
			BossData cfg = FF2R_GetBossData(client);
			if(cfg)
				FF2R_OnBossCreated(client, cfg, false);
		}
	}
}
