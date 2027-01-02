/*
	Reads which slots an ability activates
*/

#pragma semicolon 1
#pragma newdecls required

#define NO_SLOT	-2147483647

// A blank value is the same as one that is left out. GetInt gives 0 for it, which is the slot of a rage
stock int GetSlot(ConfigData cfg, const char[] key, int usual = NO_SLOT)
{
	char buffer[16];
	return cfg.GetString(key, buffer, sizeof(buffer)) ? cfg.GetInt(key, usual) : usual;
}
