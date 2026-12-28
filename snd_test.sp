#include <sourcemod>
#include <sdktools>
#pragma newdecls required
bool On; int As;
public void OnPluginStart() { RegServerCmd("st_play", C_Play); AddNormalSoundHook(Heard); }
Action C_Play(int args)
{
	int c = GetCmdArgInt(1); char s[128]; GetCmdArg(2, s, sizeof(s)); PrecacheSound(s); As = args > 2 ? GetCmdArgInt(3) : c; int ch = args > 3 ? GetCmdArgInt(4) : SNDCHAN_VOICE;
	PrintToServer("[TEST] sound %s from %d, in game %d", s, As, IsClientInGame(As));
	On = true; EmitSoundToAll(s, c, ch); On = false; return Plugin_Handled;
}
Action Heard(int clients[MAXPLAYERS], int &numClients, char sample[PLATFORM_MAX_PATH], int &entity, int &channel, float &volume, int &level, int &pitch, int &flags, char soundEntry[PLATFORM_MAX_PATH], int &seed)
{
	if(On) entity = As;	// This hook is first, so the ones of FF2 get this number, as with a sound of the game itself
	return Plugin_Continue;
}
