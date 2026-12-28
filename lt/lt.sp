#include <sourcemod>
#include <cfgmap>
#define FILE_VALUES "configs/ff2_test_values.cfg"
int Bad;
void CheckInt(int a, int b, const char[] t) { if(a != b) { Bad++; PrintToServer("[TEST] FAIL %s: expected %d, found %d", t, b, a); } }
void CheckString(const char[] a, const char[] b, const char[] t) { if(!StrEqual(a, b)) { Bad++; PrintToServer("[TEST] FAIL %s: expected '%s', found '%s'", t, b, a); } }
public void OnPluginStart() { Configs_LongText(); PrintToServer("[TEST] %d checks failed", Bad); }
// The file with every value. The caller deletes it
static ConfigMap Load(ConfigMap &character)
{
	ConfigMap cfg = new ConfigMap(FILE_VALUES);
	character = cfg ? cfg.GetSection("character") : null;
	if(!character)
		ThrowError("Could not read \"%s\"", FILE_VALUES);
	
	return cfg;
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

