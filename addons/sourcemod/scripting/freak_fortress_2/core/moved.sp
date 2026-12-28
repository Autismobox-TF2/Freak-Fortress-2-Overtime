/*
	Abilities that moved to another plugin

	Boss configs and modifiers that name the old plugin keep working. The names are changed when a
	config is loaded, the files stay as they are.

	void Moved_UpdateConfig(ConfigMap cfg, const char[] character = "")
	bool Moved_IsOldPlugin(const char[] filename)
	void Moved_UnloadOldPlugins(const char[] folder)
	int Moved_GetPlugins(const char[] plugin, ArrayList list)
*/

#pragma semicolon 1
#pragma newdecls required

enum struct MovedAbility
{
	char Old[32];
	char Ability[32];	// Also with something behind it, such as "rage_random_slot_2"
	char New[32];
}

static const MovedAbility Moved[] =
{
	{ "ff2r_danmaku_abilities", "rage_danmaku_condition", "ff2r_status_abilities" },
	{ "ff2r_danmaku_abilities", "rage_danmaku_resupply", "ff2r_weapon_abilities" },
	{ "ff2r_danmaku_abilities", "rage_danmaku_teleport", "ff2r_movement_abilities" },
	{ "ff2r_danmaku_abilities", "special_danmaku_changes", "ff2r_weapon_abilities" },
	{ "ff2r_danmaku_abilities", "special_danmaku_killtrack", "ff2r_weapon_abilities" },
	{ "ff2r_danmaku_abilities", "special_danmaku_soul", "ff2r_weapon_abilities" },
	{ "ff2r_danmaku_abilities", "special_danmaku_waves", "ff2r_minion_abilities" },
	{ "ff2r_epic_abilities", "rage_ability_management", "ff2r_spellmenu_abilities" },
	{ "ff2r_epic_abilities", "rage_dodge_hitscan", "ff2r_effect_abilities" },
	{ "ff2r_epic_abilities", "rage_random_slot", "ff2r_trigger_abilities" },
	{ "ff2r_epic_abilities", "rage_weapon_steal", "ff2r_weapon_abilities" },
	{ "ff2r_epic_abilities", "special_damage_multi", "ff2r_attack_abilities" },
	{ "ff2r_epic_abilities", "special_razorback_shield", "ff2r_weapon_abilities" },
	{ "ff2r_epic_abilities", "special_wall_jump", "ff2r_movement_abilities" },
	{ "ff2r_gray_abilities", "rage_random_slot", "ff2r_trigger_abilities" },
	{ "ff2r_gray_abilities", "rage_sentry_buster", "ff2r_attack_abilities" },
	{ "ff2r_gray_abilities", "special_announcer", "ff2r_minion_abilities" },
	{ "ff2r_gray_abilities", "special_bomb_point", "ff2r_minion_abilities" },
	{ "ff2r_gray_abilities", "special_interval", "ff2r_trigger_abilities" },
	{ "ff2r_gray_abilities", "special_minion_master", "ff2r_minion_abilities" },
	{ "ff2r_gray_abilities", "special_mvm_teleporter", "ff2r_minion_abilities" },
	{ "ff2r_gray_abilities", "special_robot", "ff2r_minion_abilities" }
};

// Goes through every section, because the bosses that minions become are inside other abilities
void Moved_UpdateConfig(ConfigMap cfg, const char[] character = "")
{
	StringMapSnapshot snap = cfg.Snapshot();
	
	PackVal val;
	int entries = snap.Length;
	for(int i; i < entries; i++)
	{
		int length = snap.KeyBufferSize(i) + 1;
		char[] key = new char[length];
		snap.GetKey(i, key, length);
		
		cfg.GetArray(key, val, sizeof(val));
		if(val.tag != KeyValType_Section || !val.cfg)
			continue;
		
		ConfigMap section = val.cfg;
		UpdateAbility(section, key, character);
		Moved_UpdateConfig(section, character);
	}
	
	delete snap;
}

static void UpdateAbility(ConfigMap cfg, const char[] key, const char[] character)
{
	char plugin[64];
	if(!cfg.Get("plugin_name", plugin, sizeof(plugin)))
		return;
	
	char ability[64];
	if(StrContains(key, "ability") || !cfg.Get("name", ability, sizeof(ability)))
		strcopy(ability, sizeof(ability), key);
	
	for(int i; i < sizeof(Moved); i++)
	{
		if(StrEqual(plugin, Moved[i].Old, false) && !StrContains(ability, Moved[i].Ability, false))
		{
			cfg.Set("plugin_name", Moved[i].New);
			return;
		}
	}
	
	// Somebody's own version of an old plugin can have more abilities
	if(character[0] && Moved_IsOldPlugin(plugin))
		LogError("[Boss] '%s' uses '%s' of '%s', a plugin that is not loaded anymore", character, ability, plugin);
}

// An update leaves the files of the old plugins on the server. Loaded next to the new ones, some things would happen twice
bool Moved_IsOldPlugin(const char[] filename)
{
	char name[PLATFORM_MAX_PATH];
	int pos = strcopy(name, sizeof(name), filename) - 4;
	if(pos > 0 && name[pos] == '.')
		name[pos] = '\0';
	
	for(int i; i < sizeof(Moved); i++)
	{
		if(StrEqual(name, Moved[i].Old, false))
			return true;
	}
	
	return false;
}

// The packages of Batfoxkid's version have them in the plugins folder itself, where SourceMod loads them on every map
// EnableSubplugins takes care of the ones in the subplugin folder
void Moved_UnloadOldPlugins(const char[] folder)
{
	char filename[PLATFORM_MAX_PATH];
	int length = strlen(folder);
	Handle iter = GetPluginIterator();
	while(MorePlugins(iter))
	{
		GetPluginFilename(ReadPlugin(iter), filename, sizeof(filename));
		
		// Windows uses backslashes, Linux uses forward slashes
		int pos = FindCharInString(filename, '/', true);
		int pos2 = FindCharInString(filename, '\\', true);
		if(pos2 > pos)
			pos = pos2;
		
		if(!Moved_IsOldPlugin(filename[pos + 1]))
			continue;
		
		if(length && pos == length && !strncmp(filename, folder, length))
			continue;
		
		InsertServerCommand("sm plugins unload \"%s\"", filename);
		LogMessage("Switched off '%s', its abilities are in other plugins now. You can delete the file", filename);
	}
	
	delete iter;
	ServerExecute();
}

// Fills the list with the plugins that a section of a modifier is for
void Moved_GetPlugins(const char[] plugin, ArrayList list)
{
	for(int i; i < sizeof(Moved); i++)
	{
		if(StrEqual(plugin, Moved[i].Old, false) && list.FindString(Moved[i].New) == -1)
			list.PushString(Moved[i].New);
	}
	
	if(!list.Length)
		list.PushString(plugin);
}
