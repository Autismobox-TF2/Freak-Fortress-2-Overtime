#include <sourcemod>
#include <sdktools>
#pragma newdecls required
public void OnPluginStart() { RegServerCmd("el_look", C_Look); }
Action C_Look(int args)
{
	int c = GetCmdArgInt(1), r, g, b, a; GetEntityRenderColor(c, r, g, b, a);
	PrintToServer("[TEST] boss gravity %.2f scale %.2f color %d %d %d, timescale %.2f", GetEntityGravity(c), GetEntPropFloat(c, Prop_Send, "m_flModelScale"), r, g, b, FindConVar("host_timescale").FloatValue); return Plugin_Handled;
}
