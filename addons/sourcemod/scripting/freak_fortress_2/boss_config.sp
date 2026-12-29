/*
	Functions that read and change values in the config of a boss
*/

#pragma semicolon 1
#pragma newdecls required

stock float GetBossCharge(ConfigData cfg, const char[] slot, float defaul = 0.0)
{
	int length = strlen(slot)+7;
	char[] buffer = new char[length];
	Format(buffer, length, "charge%s", slot);
	return cfg.GetFloat(buffer, defaul);
}

stock void SetBossCharge(ConfigData cfg, const char[] slot, float amount)
{
	int length = strlen(slot)+7;
	char[] buffer = new char[length];
	Format(buffer, length, "charge%s", slot);
	cfg.SetFloat(buffer, amount);
}

stock bool GetBossNameCfg(ConfigData cfg, char[] buffer, int length, int lang = -1, const char[] string = "name")
{
	if(lang != -1)
	{
		GetLanguageInfo(lang, buffer, length);
		Format(buffer, length, "%s_%s", string, buffer);
		if(!cfg.GetString(buffer, buffer, length))
			cfg.GetString(string, buffer, length);
	}
	else
	{
		cfg.GetString(string, buffer, length);
	}
	
	return view_as<bool>(buffer[0]);
}

// Uses the default if the setting is left out, and nothing if it is left blank. False if there is nothing
stock bool GetStringOrBlank(ConfigData cfg, const char[] key, char[] buffer, int length, const char[] defaul)
{
	if(view_as<ConfigMap>(cfg).GetKeyValType(key) == KeyValType_Value)
	{
		cfg.GetString(key, buffer, length);
	}
	else
	{
		strcopy(buffer, length, defaul);
	}
	
	return view_as<bool>(buffer[0]);
}
