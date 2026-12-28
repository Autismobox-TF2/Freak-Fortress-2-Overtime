#include <sourcemod>
#include <sdktools>
#pragma newdecls required
bool On;
public void OnPluginStart() { RegServerCmd("st_play", C_Play); AddNormalSoundHook(Heard); }
Action C_Play(int args)
{
	int c = GetCmdArgInt(1); char s[128]; GetCmdArg(2, s, sizeof(s)); PrecacheSound(s);
	PrintToServer("[TEST] sound %s from %d, in game %d", s, c, IsClientInGame(c));
	On = true; EmitSoundToAll(s, c, SNDCHAN_VOICE); On = false; return Plugin_Handled;
}
Action Heard(int clients[MAXPLAYERS], int &numClients, char sample[PLATFORM_MAX_PATH], int &entity, int &channel, float &volume, int &level, int &pitch, int &flags, char soundEntry[PLATFORM_MAX_PATH], int &seed)
{
	if(On) PrintToServer("[TEST]   goes on to the players as %s from %d", sample, entity);
	return Plugin_Continue;
}
