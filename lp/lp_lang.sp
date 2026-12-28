#include <sourcemod>
#pragma newdecls required
public void OnPluginStart() { RegServerCmd("lp_lang", C_Lang); }
// lp_lang <user id> <language>
Action C_Lang(int a)
{
	char l[8]; GetCmdArg(2, l, sizeof(l)); int c = GetClientOfUserId(GetCmdArgInt(1)), n = GetLanguageByCode(l);
	if(c < 1 || n == -1) { PrintToServer("[LP] no player or language"); return Plugin_Handled; }
	SetClientLanguage(c, n); PrintToServer("[LP] your language is %s", l); return Plugin_Handled;
}
