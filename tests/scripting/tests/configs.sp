/*
	Reading, changing and copying the config of a boss, from tests/configs/ff2_test_values.cfg
*/

#pragma semicolon 1
#pragma newdecls required

#define FILE_VALUES	"configs/ff2_test_values.cfg"

void Configs_Run()
{
	Test_Run("configs: values", Configs_Values);
	Test_Run("configs: a long text", Configs_LongText);
	Test_Run("configs: true and false", Configs_Bools);
	Test_Run("configs: sections", Configs_Sections);
	Test_Run("configs: counted keys", Configs_Counted);
	Test_Run("configs: changing values", Configs_Changes);
	Test_Run("configs: a copy is independent", Configs_Copy);
	Test_Run("configs: files that can't be read", Configs_Missing);
	Test_Run("configs: moved abilities", Configs_Moved);
	Test_Run("configs: names of moved plugins", Configs_MovedNames);
	Test_Run("configs: what a section is for", Configs_SectionTypes);
	Test_Run("configs: maps with the gamemode", Configs_Maps);
	Test_Run("configs: sorted keys", Configs_Sorted);
}

// The file with every value. The caller deletes it
static ConfigMap Load(ConfigMap &character)
{
	ConfigMap cfg = new ConfigMap(FILE_VALUES);
	character = cfg ? cfg.GetSection("character") : null;
	if(!character)
		ThrowError("Could not read \"%s\"", FILE_VALUES);
	
	return cfg;
}

static void Configs_Values()
{
	ConfigMap character;
	ConfigMap cfg = Load(character);
	
	char buffer[64];
	int number;
	float decimal;
	
	CheckInt(character.Get("name", buffer, sizeof(buffer)), 11, "length of \"name\"");
	CheckString(buffer, "Config Test", "\"name\"");
	CheckInt(character.GetSize("name"), 12, "size of \"name\" with its end");
	
	character.Get("text", buffer, sizeof(buffer));
	CheckString(buffer, "first\\nsecond", "a new line in \"text\", which stays a \\ and an n");
	
	Check(character.GetInt("number", number) > 0, "\"number\" was not found");
	CheckInt(number, 42, "\"number\"");
	
	character.GetInt("negative", number);
	CheckInt(number, -7, "\"negative\"");
	
	character.GetInt("hex", number, 16);
	CheckInt(number, 255, "\"hex\"");
	
	character.GetInt("flags", number);
	CheckInt(number, 19, "\"flags\", which starts with 0x");
	
	character.GetInt("padded", number);
	CheckInt(number, 10, "\"padded\", which starts with a 0 but not with 0x");
	
	character.GetFloat("decimal", decimal);
	CheckFloat(decimal, 2.5, "\"decimal\"");
	
	// What isn't in the config leaves the default alone
	number = 99;
	CheckInt(character.GetInt("missing", number), 0, "result of a missing number");
	CheckInt(number, 99, "a missing number");
	
	decimal = 9.5;
	CheckInt(character.GetFloat("missing", decimal), 0, "result of a missing decimal");
	CheckFloat(decimal, 9.5, "a missing decimal");
	
	CheckInt(character.Get("empty", buffer, sizeof(buffer)), 0, "length of \"empty\"");
	Check(character.GetKeyValType("empty") == KeyValType_Value, "\"empty\" is not a value");
	Check(character.GetKeyValType("missing") == KeyValType_Null, "a missing key has a type");
	
	// The functions that ability plugins use
	ConfigData data = view_as<ConfigData>(character);
	CheckInt(data.GetInt("missing", 5), 5, "default of GetInt");
	CheckFloat(data.GetFloat("missing", 5.5), 5.5, "default of GetFloat");
	Check(data.GetBool("missing", true), "default of GetBool");
	data.GetString("missing", buffer, sizeof(buffer), "default");
	CheckString(buffer, "default", "default of GetString");
	
	DeleteCfg(cfg);
}

// A value has room for 511 bytes. "long" fits, but not with every line break as a \ and an n
static void Configs_LongText()
{
	ConfigMap character;
	ConfigMap cfg = Load(character);
	
	char buffer[600];
	character.Get("long", buffer, sizeof(buffer));
	ReplaceString(buffer, sizeof(buffer), "\\n", "\n");
	
	char lines[16][64], expected[64];
	int count = ExplodeString(buffer, "\n", lines, sizeof(lines), sizeof(lines[]));
	CheckInt(count, 12, "lines of \"long\"");
	for(int i; i < count; i++)
	{
		FormatEx(expected, sizeof(expected), "Line %02d of a text that only just fits in.", i + 1);
		CheckString(lines[i], expected, "a line of \"long\"");
	}
	
	DeleteCfg(cfg);
}

static void Configs_Bools()
{
	ConfigMap character;
	ConfigMap cfg = Load(character);
	
	char key[12];
	for(int i = 1; i <= 3; i++)
	{
		IntToString(i, key, sizeof(key));
		
		bool value;
		Check(character.GetSection("yes").GetBool(key, value, false) > 0 && value, "line %d of \"yes\" is not true", i);
		
		value = true;
		Check(character.GetSection("no").GetBool(key, value, false) > 0 && !value, "line %d of \"no\" is not false", i);
	}
	
	DeleteCfg(cfg);
}

static void Configs_Sections()
{
	ConfigMap character;
	ConfigMap cfg = Load(character);
	
	char buffer[64];
	ConfigMap section = character.GetSection("rage_example");
	Check(section != null, "\"rage_example\" was not found");
	Check(character.GetSection("missing") == null, "a missing section was found");
	Check(character.GetSection("name") == null, "a value was found as a section");
	Check(character.GetKeyValType("rage_example") == KeyValType_Section, "\"rage_example\" is not a section");
	
	// Through several sections at once
	character.Get("rage_example.plugin_name", buffer, sizeof(buffer));
	CheckString(buffer, "ff2r_epic_abilities", "a value in a section");
	character.Get("rage_example.minion.ability1.name", buffer, sizeof(buffer));
	CheckString(buffer, "rage_random_slot", "a value three sections deep");
	Check(character.GetSection("rage_example.minion.ability1") != null, "a section two sections deep was not found");
	CheckInt(character.Get("rage_example.missing.name", buffer, sizeof(buffer)), 0, "a value in a missing section");
	
	DeleteCfg(cfg);
}

static void Configs_Counted()
{
	ConfigMap character;
	ConfigMap cfg = Load(character);
	ConfigMap section = character.GetSection("counted");
	
	char buffer[64];
	section.GetIntKey(0, buffer, sizeof(buffer));
	CheckString(buffer, "zero", "the first <enum>");
	section.GetIntKey(1, buffer, sizeof(buffer));
	CheckString(buffer, "one", "the second <enum>");
	CheckInt(section.GetIntKey(-1, buffer, sizeof(buffer)), 0, "a key below 0");
	
	int number = -1;
	section.GetInt("a", number);
	CheckInt(number, 0, "the first <iota>");
	section.GetInt("b", number);
	CheckInt(number, 1, "the second <iota>");
	
	DeleteCfg(cfg);
}

static void Configs_Changes()
{
	ConfigMap character;
	ConfigMap cfg = Load(character);
	
	char buffer[64];
	int number;
	float decimal;
	
	character.SetInt("number", 1337);
	character.GetInt("number", number);
	CheckInt(number, 1337, "a changed number");
	
	character.SetInt("new number", -2147483647);
	character.GetInt("new number", number);
	CheckInt(number, -2147483647, "a new number");
	
	character.SetFloat("decimal", 0.125);
	character.GetFloat("decimal", decimal);
	CheckFloat(decimal, 0.125, "a changed decimal");
	
	character.Set("name", "Another Name");
	character.Get("name", buffer, sizeof(buffer));
	CheckString(buffer, "Another Name", "a changed text");
	
	character.Set("rage_example.plugin_name", "ff2r_menu_abilities");
	character.Get("rage_example.plugin_name", buffer, sizeof(buffer));
	CheckString(buffer, "ff2r_menu_abilities", "a changed text in a section");
	
	ConfigMap section = character.SetSection("new section");
	section.SetInt("value", 3);
	character.GetInt("new section.value", number);
	CheckInt(number, 3, "a value in a new section");
	
	Check(character.DeleteSection("rage_example"), "a section could not be deleted");
	Check(character.GetSection("rage_example") == null, "a deleted section is still there");
	Check(character.DeleteSection("number"), "a value could not be deleted");
	CheckInt(character.GetInt("number", number), 0, "a deleted value");
	Check(!character.DeleteSection("missing"), "something missing was deleted");
	
	DeleteCfg(cfg);
}

// Every boss gets a copy, so that a round doesn't change the next one
static void Configs_Copy()
{
	ConfigMap character;
	ConfigMap cfg = Load(character);
	ConfigMap copy = character.Clone(ThisPlugin);
	
	char buffer[64];
	int number;
	
	copy.SetInt("number", 1);
	copy.Set("rage_example.minion.ability1.name", "rage_changed");
	copy.DeleteSection("counted");
	
	character.GetInt("number", number);
	CheckInt(number, 42, "a number of the original");
	character.Get("rage_example.minion.ability1.name", buffer, sizeof(buffer));
	CheckString(buffer, "rage_random_slot", "a text three sections deep in the original");
	Check(character.GetSection("counted") != null, "a section of the original is gone");
	
	// The copy stays when the original is gone
	DeleteCfg(cfg);
	copy.Get("rage_example.minion.ability1.name", buffer, sizeof(buffer));
	CheckString(buffer, "rage_changed", "a text of the copy");
	
	DeleteCfg(copy);
}

static void Configs_Missing()
{
	ConfigMap cfg;
	char buffer[64];
	int number = 7;
	
	Check(cfg.GetSection("anything") == null, "a section in no config");
	CheckInt(cfg.Get("anything", buffer, sizeof(buffer)), 0, "a text in no config");
	CheckInt(cfg.GetInt("anything", number), 0, "a number in no config");
	CheckInt(number, 7, "a default in no config");
	Check(!cfg.SetInt("anything", 1), "a number was set in no config");
	Check(cfg.Clone(ThisPlugin) == null, "a copy of no config");
	DeleteCfg(cfg);
}

static void Configs_Moved()
{
	ConfigMap character;
	ConfigMap cfg = Load(character);
	Moved_UpdateConfig(character);
	
	char buffer[64];
	character.Get("rage_dodge_hitscan.plugin_name", buffer, sizeof(buffer));
	CheckString(buffer, "ff2r_effect_abilities", "the plugin of a moved ability");
	character.Get("special_wall_jump_2.plugin_name", buffer, sizeof(buffer));
	CheckString(buffer, "ff2r_movement_abilities", "the plugin of a moved ability with something behind its name");
	character.Get("rage_example.minion.ability1.plugin_name", buffer, sizeof(buffer));
	CheckString(buffer, "ff2r_trigger_abilities", "the plugin of an old style ability of a minion");
	character.Get("rage_kept.plugin_name", buffer, sizeof(buffer));
	CheckString(buffer, "ff2r_default_abilities", "the plugin of an ability that didn't move");
	character.Get("rage_example.plugin_name", buffer, sizeof(buffer));
	CheckString(buffer, "ff2r_epic_abilities", "the plugin of an unknown ability");
	
	DeleteCfg(cfg);
}

static void Configs_MovedNames()
{
	Check(Moved_IsOldPlugin("ff2r_epic_abilities"), "without an extension");
	Check(Moved_IsOldPlugin("ff2r_gray_abilities.smx"), "with an extension");
	Check(Moved_IsOldPlugin("FF2R_Danmaku_Abilities.smx"), "with capitals");
	Check(!Moved_IsOldPlugin("ff2r_default_abilities.smx"), "a plugin that is still used");
	Check(!Moved_IsOldPlugin("ff2r_epic_abilities_mine.smx"), "a plugin with a longer name");
	Check(!Moved_IsOldPlugin(""), "no name");
	
	ArrayList list = new ArrayList(ByteCountToCells(64));
	Moved_GetPlugins("ff2r_gray_abilities", list);
	CheckInt(list.Length, 3, "plugins that took over from ff2r_gray_abilities");
	Check(list.FindString("ff2r_minion_abilities") != -1, "ff2r_minion_abilities is not one of them");
	
	list.Clear();
	Moved_GetPlugins("ff2r_default_abilities", list);
	CheckInt(list.Length, 1, "plugins for one that didn't move");
	Check(list.FindString("ff2r_default_abilities") == 0, "a plugin that didn't move is not itself");
	delete list;
}

static void Configs_SectionTypes()
{
	Check(GetSectionType("sound_begin") == Section_Sound, "sound_begin");
	Check(GetSectionType("catch_phrase") == Section_Sound, "catch_phrase");
	Check(GetSectionType("mod_precache") == Section_ModCache, "mod_precache");
	Check(GetSectionType("precache") == Section_Precache, "precache");
	Check(GetSectionType("download") == Section_Download, "download");
	Check(GetSectionType("mod_download") == Section_Model, "mod_download");
	Check(GetSectionType("mat_download") == Section_Material, "mat_download");
	Check(GetSectionType("filenetwork") == Section_FileNet, "filenetwork");
	Check(GetSectionType("creator") == Section_Creator, "creator");
	Check(GetSectionType("map_only") == Section_Map, "map_only");
	Check(GetSectionType("weapon1") == Section_Weapon, "weapon1");
	Check(GetSectionType("wearable1") == Section_Weapon, "wearable1");
	Check(GetSectionType("tf_weapon_shovel") == Section_Weapon, "tf_weapon_shovel");
	Check(GetSectionType("saxxy") == Section_Weapon, "saxxy");
	Check(GetSectionType("ability1") == Section_Ability, "ability1");
	Check(GetSectionType("rage_stun") == Section_Ability, "rage_stun");
}

static void Configs_Maps()
{
	Check(Configs_MapIsGamemode("arena_lumberyard"), "arena_lumberyard");
	Check(Configs_MapIsGamemode("vsh_distillery"), "vsh_distillery");
	Check(Configs_MapIsGamemode("ff2_test"), "ff2_test");
	Check(!Configs_MapIsGamemode("ctf_2fort"), "ctf_2fort");
	Check(!Configs_MapIsGamemode("cp_arena_like"), "cp_arena_like");
	
	Configs_MapIsGamemode("arena_lumberyard");
	CheckInt(Configs_TeamCount(), 2, "teams on arena_lumberyard");
}

static void Configs_Sorted()
{
	StringMap map = new StringMap();
	map.SetValue("10", 0);
	map.SetValue("2", 0);
	map.SetValue("1", 0);
	
	char buffer[16];
	SortedSnapshot snap = CreateSortedSnapshot(map);
	CheckInt(snap.Length, 3, "amount of keys");
	snap.GetKey(0, buffer, sizeof(buffer));
	CheckString(buffer, "1", "the first key");
	snap.GetKey(1, buffer, sizeof(buffer));
	CheckString(buffer, "2", "the second key");
	snap.GetKey(2, buffer, sizeof(buffer));
	CheckString(buffer, "10", "the third key");
	delete snap;
	
	map.Clear();
	map.SetValue("b", 0);
	map.SetValue("ab", 0);
	map.SetValue("a", 0);
	
	snap = CreateSortedSnapshot(map);
	snap.GetKey(0, buffer, sizeof(buffer));
	CheckString(buffer, "a", "the first name");
	snap.GetKey(1, buffer, sizeof(buffer));
	CheckString(buffer, "ab", "the second name");
	snap.GetKey(2, buffer, sizeof(buffer));
	CheckString(buffer, "b", "the third name");
	delete snap;
	delete map;
}
