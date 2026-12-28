// Opens boss pages for a bot and counts how long the menu is as the game gets it (SourceMod's radio menu)
#include <sourcemod>
#pragma newdecls required
char H[3][64]; char Info[10][64]; int Count, Which, Sum, Bytes, Pages, Longest, Bad, Open; bool Print;
public void OnPluginStart() { RegServerCmd("pt_go", C_Go); RegServerCmd("pt_step", C_Step); RegServerCmd("pt_handler", C_Handler); RegServerCmd("pt_press", C_Press); RegServerCmd("pt_press2", C_Press2); RegServerCmd("pt_lang", C_Lang); }
Action C_Handler(int a) { GetCmdArg(1, H[0], sizeof(H[])); GetCmdArg(2, H[1], sizeof(H[])); return Plugin_Handled; }
int Dummy(Menu m, MenuAction a, int b, int c) { return 0; }
void Press(int client, MenuAction act, int choice)
{
	Handle p = FindPluginByFile("freak_fortress_2.smx"); Function f = GetFunctionByName(p, H[Which]);
	if(f == INVALID_FUNCTION) { PrintToServer("[TEST] no handler %s", H[Which]); return; }
	Menu m = new Menu(Dummy); for(int i; i < Count; i++) m.AddItem(Info[i], "x");
	Call_StartFunction(p, f); Call_PushCell(m); Call_PushCell(act); Call_PushCell(client); Call_PushCell(choice); int r, e = Call_Finish(r);
	if(e) PrintToServer("[TEST] handler error %d", e);
	delete m;
}
public void FF2R_OnMenuOpenPost(int client, const char[] name, Menu menu)
{
	Which = StrEqual(name, "party.bossdesc") ? 1 : 0; Open++;
	char t[1024], d[512], all[2300], s[64]; menu.GetTitle(t, sizeof(t)); Count = menu.ItemCount; if(Count > 9) Count = 9;
	Format(all, sizeof(all), "%s\n", t);
	for(int i; i < 7; i++)
	{
		int st; d[0] = 0; if(i < menu.ItemCount) { menu.GetItem(i, Info[i], sizeof(Info[]), st, d, sizeof(d)); if(st & ITEMDRAW_SPACER || st & ITEMDRAW_NOTEXT) d[0] = 0; }
		if(d[0]) Format(all, sizeof(all), "%s->%d. %s\n", all, i + 1, d); else StrCat(all, sizeof(all), " \n");
	}
	FormatEx(s, sizeof(s), " \n->8. %T\n \n->0. %T\n", "Back", client, "Exit", client); StrCat(all, sizeof(all), s);
	int len = strlen(all); if(len > Longest) Longest = len; if(len > 511) Bad++;
	Pages++;
	int start = StrContains(t, "\n \n"); start = start == -1 ? 0 : start + 3;
	for(int i = start; t[i]; i++) if(t[i] != ' ' && t[i] != '\n' && t[i] != '\t' && t[i] != '\r') { Sum = (Sum * 31 + (t[i] & 0xFF)) % 1000003; Bytes++; }
	if(Print) { ReplaceString(all, sizeof(all), "\n", " / "); PrintToServer("[TEST] %s, %d bytes%s", name, len, len > 511 ? ", CUT OFF" : ""); for(int i; i < strlen(all); i += 200) { char part[201]; strcopy(part, sizeof(part), all[i]); PrintToServer("[TEXT] %s", part); } }
}
// pt_go <client> <language> <print> <first boss> <last boss>: every page of the description of every boss, with Next until it is another boss
Action C_Go(int a)
{
	int c = GetCmdArgInt(1); char l[8]; GetCmdArg(2, l, sizeof(l)); SetClientLanguage(c, GetLanguageByCode(l)); Print = GetCmdArgInt(3) != 0;
	for(int b = GetCmdArgInt(4); b <= GetCmdArgInt(5); b++)
	{
		Sum = 0; Bytes = 0; Pages = 0; Longest = 0; Bad = 0; Open = 0; Count = 0;
		FakeClientCommand(c, "say /ff2boss #%d", b);
		if(!Open) { PrintToServer("[TEST] #%d no menu", b); continue; }
		for(int i; i < 9 && Count == 7 && StrEqual(Info[6], "5"); i++) Press(c, MenuAction_Select, 6);
		PrintToServer("[SUM] #%d pages %d longest %d cut %d bytes %d sum %d", b, Pages, Longest, Bad, Bytes, Sum);
	}
	return Plugin_Handled;
}
// pt_step <client> <position or -6 for Back>
Action C_Step(int a) { int c = GetCmdArgInt(1), n = GetCmdArgInt(2); Print = true; Open = 0; Press(c, n < 0 ? MenuAction_Cancel : MenuAction_Select, n); if(!Open) PrintToServer("[TEST] no menu after it"); return Plugin_Handled; }
// pt_press <client> <handler> <info, or u and a client for their user id>
Action C_Press(int a)
{
	int c = GetCmdArgInt(1); GetCmdArg(2, H[2], sizeof(H[])); GetCmdArg(3, Info[0], sizeof(Info[]));
	if(Info[0][0] == 'u') IntToString(GetClientUserId(StringToInt(Info[0][1])), Info[0], sizeof(Info[]));
	Count = 1; Which = 2; Print = true; Open = 0; Press(c, MenuAction_Select, 0); if(!Open) PrintToServer("[TEST] no menu after it"); return Plugin_Handled;
}
Action C_Lang(int a) { char l[8]; GetCmdArg(2, l, sizeof(l)); SetClientLanguage(GetCmdArgInt(1), GetLanguageByCode(l)); Print = true; return Plugin_Handled; }
// pt_press2 <client> <handler> <position> : presses in the menu that was open last
Action C_Press2(int a) { GetCmdArg(2, H[2], sizeof(H[])); Which = 2; Print = true; Open = 0; Press(GetCmdArgInt(1), MenuAction_Select, GetCmdArgInt(3)); if(!Open) PrintToServer("[TEST] no menu after it"); return Plugin_Handled; }
