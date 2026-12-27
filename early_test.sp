#include <sourcemod>
#pragma semicolon 1
#pragma newdecls required
bool On;
public void OnPluginStart() { RegServerCmd("et_on", CmdOn); RegServerCmd("et_as", CmdAs); }
Action CmdOn(int args) { On = GetCmdArgInt(1) != 0; return Plugin_Handled; }
Action CmdAs(int args)
{
	int client = GetCmdArgInt(1); char command[64]; GetCmdArg(2, command, sizeof(command));
	int before = GetClientTeam(client); FakeClientCommand(client, "%s", command);
	PrintToServer("[TEST] %d in game types %s: team %d, then %d", client, command, before, GetClientTeam(client)); return Plugin_Handled;
}
public void OnClientConnected(int client)
{
	if(!On) return;
	static const char List[][] = {"jointeam red", "jointeam blue", "jointeam auto", "jointeam", "autoteam", "spectate", "joinclass scout", "voicemenu 0 0", "eureka_teleport 1", "kill", "explode"};
	for(int i; i < sizeof(List); i++)
	{
		PrintToServer("[TEST] %d joining, in game %d, types %s", client, IsClientInGame(client), List[i]);
		FakeClientCommand(client, "%s", List[i]);
	}
}
