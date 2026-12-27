#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>
#include <tf2attributes>
#include <tf2utils>
#pragma semicolon 1
#pragma newdecls required
public Plugin myinfo = { name = "FF2R Code Check Tests", author = "FF2 test", description = "", version = "1" };


int Vo, Sounds; char Watch[64]; bool PrintSounds, ShowText, ShowPages = true;
public void OnPluginStart()
{
	RegServerCmd("cc_call", C_Call); RegServerCmd("cc_menu", C_Menu); RegServerCmd("cc_as", C_As);
	RegServerCmd("cc_who", C_Who); RegServerCmd("cc_bosses", C_Bosses); RegServerCmd("cc_attrs", C_Attrs);
	RegServerCmd("cc_diff", C_Diff); RegServerCmd("cc_hurt", C_Hurt); RegServerCmd("cc_watch", C_Watch);
	RegServerCmd("cc_build", C_Build); RegServerCmd("cc_builds", C_Builds); RegServerCmd("cc_multi", C_Multi);
	RegServerCmd("cc_key", C_Key); RegServerCmd("cc_set", C_Set); RegServerCmd("cc_spy", C_Spy); RegServerCmd("cc_voice", C_Voice);
	RegServerCmd("cc_text", C_Text); RegServerCmd("cc_lang", C_Lang); RegServerCmd("cc_bar", C_Bar); RegServerCmd("cc_slot", C_Slot);
	RegServerCmd("cc_weapons", C_Weapons); RegServerCmd("cc_pages", C_Pages); RegServerCmd("cc_fire", C_Fire); RegServerCmd("cc_kill", C_Kill);
	RegServerCmd("cc_class", C_Class); RegServerCmd("cc_near", C_Near);
	RegServerCmd("cc_menup", C_MenuP); RegServerCmd("cc_used", C_Used); RegServerCmd("cc_wear", C_Wear); RegServerCmd("cc_hat", C_Hat);
	RegServerCmd("cc_minion", C_Minion); RegServerCmd("cc_hp", C_Hp); RegServerCmd("cc_flag", C_Flag); RegServerCmd("cc_sounds", C_Sounds);
	RegServerCmd("cc_medic", C_Medic); RegServerCmd("cc_state", C_State); RegServerCmd("cc_markers", C_Markers); RegServerCmd("cc_zap", C_Zap);
	RegServerCmd("cc_move", C_Move); RegServerCmd("cc_look", C_Look); RegServerCmd("cc_club", C_Club); RegServerCmd("cc_swing", C_Swing); RegServerCmd("cc_point", C_Point); RegServerCmd("cc_scr", C_Scr); RegServerCmd("cc_tgt", C_Tgt); RegServerCmd("cc_give", C_Give); RegServerCmd("cc_wet", C_Wet); RegServerCmd("cc_snd", C_Snd); RegServerCmd("cc_nest", C_Nest); RegServerCmd("cc_hit", C_HitV); RegServerCmd("cc_stand", C_Stand); HookEvent("teamplay_point_startcapture", E_Cap); HookEvent("teamplay_point_captured", E_Capped); HookEntityOutput("tf_logic_arena", "OnCapEnabled", O_Cap); RegServerCmd("cc_win", C_Win); RegServerCmd("cc_active", C_Active);
	HookUserMessage(GetUserMessageId("HudNotifyCustom"), Msg_Hud);
	HookUserMessage(GetUserMessageId("SayText2"), Msg_Say);
	AddNormalSoundHook(Hook_Sound);
}
Handle Core(const char[] f = "freak_fortress_2.smx") { return FindPluginByFile(f); }
// cc_call <plugin file> <function> <args: iN, fN, sTEXT, o (text out), O size of it>
Action C_Call(int args)
{
	char file[64], fn[96], a[16][128], out[256]; GetCmdArg(1, file, sizeof(file)); GetCmdArg(2, fn, sizeof(fn));
	Handle p = Core(file); Function f = p ? GetFunctionByName(p, fn) : INVALID_FUNCTION;
	if(f == INVALID_FUNCTION) { PrintToServer("[TEST] no function %s", fn); return Plugin_Handled; }
	int ref[16]; float fref[16]; Call_StartFunction(p, f);
	for(int i = 3; i <= args && i < 19; i++)
	{
		int n = i - 3; GetCmdArg(i, a[n], sizeof(a[]));
		switch(a[n][0])
		{
			case 'i': Call_PushCell(StringToInt(a[n][1]));
			case 'f': Call_PushFloat(StringToFloat(a[n][1]));
			case 's': Call_PushString(a[n][1]);
			case 'o': Call_PushStringEx(out, sizeof(out), 0, SM_PARAM_COPYBACK);
			case 'O': Call_PushCell(sizeof(out));
			case 'b': Call_PushCell(FF2R_GetBossData(StringToInt(a[n][1])));
			case 'r': { ref[n] = StringToInt(a[n][1]); Call_PushCellRef(ref[n]); }
			case 'A': { char q[16][16]; int k[16], c = ExplodeString(a[n][1], ",", q, sizeof(q), sizeof(q[])); for(int j; j < c; j++) k[j] = StringToInt(q[j]); Call_PushArray(k, sizeof(k)); }
			case 'R': { fref[n] = StringToFloat(a[n][1]); Call_PushFloatRef(fref[n]); }
		}
	}
	int r, e = Call_Finish(r);
	PrintToServer("[TEST] %s = %d '%s' error %d", fn, r, out, e); return Plugin_Handled;
}
int DummyH(Menu m, MenuAction a, int b, int c) { return 0; }
// cc_menu <handler> <client> <choice> <info>...
Action C_Menu(int args)
{
	char fn[96], k[64]; GetCmdArg(1, fn, sizeof(fn)); int c = GetCmdArgInt(2), ch = GetCmdArgInt(3);
	Function f = GetFunctionByName(Core(), fn); if(f == INVALID_FUNCTION) { PrintToServer("[TEST] no function %s", fn); return Plugin_Handled; }
	Menu m = new Menu(DummyH);
	for(int i = 4; i <= args; i++) { GetCmdArg(i, k, sizeof(k)); if(k[0] == 'u' && k[1] >= '0' && k[1] <= '9') IntToString(GetClientUserId(StringToInt(k[1])), k, sizeof(k)); m.AddItem(k, k); }
	Call_StartFunction(Core(), f); Call_PushCell(m); Call_PushCell(MenuAction_Select); Call_PushCell(c); Call_PushCell(ch); int r, e = Call_Finish(r);
	if(e) PrintToServer("[TEST] menu error %d", e);
	delete m; return Plugin_Handled;
}
Action C_As(int args) { char s[256]; int c = GetCmdArgInt(1); GetCmdArg(2, s, sizeof(s)); FakeClientCommand(c, "%s", s); return Plugin_Handled; }
Action C_Pages(int args) { ShowPages = GetCmdArgInt(1) != 0; return Plugin_Handled; }
public void FF2R_OnMenuOpenPost(int client, const char[] name, Menu menu)
{
	if(!ShowPages) return;
	char t[512], i[64], d[128], line[900]; menu.GetTitle(t, sizeof(t)); ReplaceString(t, sizeof(t), "\n", " / ");
	for(int n; n < menu.ItemCount && n < 9; n++) { int st; menu.GetItem(n, i, sizeof(i), st, d, sizeof(d)); ReplaceString(d, sizeof(d), "\n", ""); Format(line, sizeof(line), "%s | %s", line, d); }
	PrintToServer("[TEST] page %s for %N: '%s'%s", name, client, t, line);
}
public Action FF2R_OnMusicStart(int client, FF2RMusicInfo info) { if(client <= 12) PrintToServer("[TEST] music for %d: %s", client, info.path); return Plugin_Continue; }
Action C_Who(int args)
{
	int b; char n[64]; for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && FF2R_GetBossData(c)) b = c;
	PrintToServer("[TEST] round=%d boss=%d", GameRules_GetRoundState(), b);
	for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c)) { BossData d = FF2R_GetBossData(c); n = "-"; if(d) d.GetString("filename", n, sizeof(n)); PrintToServer("[TEST] %d %N class %d team %d alive %d hp %d cfg %s", c, c, TF2_GetPlayerClass(c), GetClientTeam(c), IsPlayerAlive(c), GetClientHealth(c), n); }
	return Plugin_Handled;
}
Action C_Bosses(int args) { char n[64]; for(int i; i < FF2R_GetSpecialCount(); i++) { BossData d = FF2R_GetSpecialData(i); n = "?"; if(d) d.GetString("filename", n, sizeof(n)); PrintToServer("[TEST] index %d %s", i, n); } return Plugin_Handled; }
Action C_Attrs(int args)
{
	int c = GetCmdArgInt(1);
	for(int s; s < 48; s++)
	{
		int w = GetEntPropEnt(c, Prop_Send, "m_hMyWeapons", s); if(w == -1) continue;
		char cl[64], l[900]; GetEntityClassname(w, cl, sizeof(cl)); int n;
		for(int a = 1; a < 900; a++) { Address x = TF2Attrib_GetByDefIndex(w, a); if(x != Address_Null) { n++; Format(l, sizeof(l), "%s %d=%.2f", l, a, TF2Attrib_GetValue(x)); } }
		PrintToServer("[TEST] %s index %d: %d attributes:%s", cl, GetEntProp(w, Prop_Send, "m_iItemDefinitionIndex"), n, l);
	}
	return Plugin_Handled;
}
int Mods; public void FF2R_OnBossModifier(int client, ConfigData cfg) { Mods++; }
Action C_Diff(int args)
{
	int c = GetCmdArgInt(1), t = GetCmdArgInt(2), n; char fn[96]; GetCmdArg(3, fn, sizeof(fn)); Function f = GetFunctionByName(Core(), fn);
	for(int i; i < t; i++)
	{
		BossData b = FF2R_GetBossData(c); b.SetString("name", "X"); b.SetInt("maxhealth", 1000); SetEntityHealth(c, 1000); int len = Mods;
		for(int k = 1; k >= 0; k--) { Call_StartFunction(Core(), f); Call_PushCell(c); Call_PushCell(c); Call_PushCell(k); Call_Finish(); }
		char nm[64]; b.GetString("name", nm, sizeof(nm)); if(Mods != len || !StrEqual(nm, "X")) n++;
	}
	PrintToServer("[TEST] %d of %d rounds had a modifier", n, t); return Plugin_Handled;
}
Action C_Club(int args) { int v = GetCmdArgInt(1), a = GetCmdArgInt(2); SDKHooks_TakeDamage(v, a, a, GetCmdArgFloat(3), DMG_CLUB, GetEntPropEnt(a, Prop_Send, "m_hActiveWeapon"), _, _, false); return Plugin_Handled; }
Action C_Hurt(int args) { int v = GetCmdArgInt(1), a = GetCmdArgInt(2); SDKHooks_TakeDamage(v, a, a, GetCmdArgFloat(3), DMG_CLUB|DMG_PREVENT_PHYSICS_FORCE); PrintToServer("[TEST] %N has %d health", v, GetClientHealth(v)); return Plugin_Handled; }
Action C_Watch(int args) { if(args) { GetCmdArg(1, Watch, sizeof(Watch)); Sounds = 0; } PrintToServer("[TEST] '%s' heard %d times", Watch, Sounds); return Plugin_Handled; }
Action Hook_Sound(int clients[MAXPLAYERS], int &n, char s[PLATFORM_MAX_PATH], int &e, int &ch, float &v, int &l, int &p, int &f, char se[PLATFORM_MAX_PATH], int &seed) { if(Watch[0] && StrContains(s, Watch) != -1) { if(PrintSounds && Sounds < 8) PrintToServer("[TEST] sound %s", s); Sounds++; } Vo++; return Plugin_Continue; }
Action C_Build(int args)
{
	int b = GetCmdArgInt(1), t = GetCmdArgInt(2), n = GetCmdArgInt(3); float p[3]; GetClientAbsOrigin(b, p);
	for(int i; i < n; i++) { int e = CreateEntityByName("obj_dispenser"); if(e == -1) break; float q[3]; q = p; q[0] += float(i % 8) * 20.0 - 80.0; q[1] += float(i / 8) * 20.0 - 80.0; DispatchKeyValueInt(e, "teamnum", t); DispatchKeyValueVector(e, "origin", q); DispatchSpawn(e); SetEntProp(e, Prop_Send, "m_iTeamNum", t); }
	return C_Builds(0);
}
Action C_Builds(int args) { int e = -1, n, o; char hp[256]; while((e = FindEntityByClassname(e, "obj_*")) != -1) { n++; if(GetEntProp(e, Prop_Send, "m_bDisabled")) o++; if(n < 9) Format(hp, sizeof(hp), "%s %d", hp, GetEntProp(e, Prop_Send, "m_iHealth")); } PrintToServer("[TEST] %d buildings, %d stunned, health:%s", n, o, hp); return Plugin_Handled; }
Action C_Multi(int args)
{
	int a = GetCmdArgInt(1), v = GetCmdArgInt(2), t = GetCmdArgInt(3); char out[600]; int seen[64], cnt[64], u;
	for(int i; i < t; i++)
	{
		Event e = CreateEvent("player_death", true); e.SetInt("userid", GetClientUserId(v)); e.SetInt("attacker", GetClientUserId(a)); e.SetInt("death_flags", 32); e.Fire();
		int w = GetEntPropEnt(a, Prop_Send, "m_hActiveWeapon"), x = w == -1 ? -1 : GetEntProp(w, Prop_Send, "m_iItemDefinitionIndex"), k; for(; k < u; k++) if(seen[k] == x) break; if(k == u) seen[u++] = x; cnt[k]++;
	}
	for(int k; k < u; k++) Format(out, sizeof(out), "%s item %d %dx,", out, seen[k], cnt[k]);
	PrintToServer("[TEST] after %d kills:%s", t, out); return Plugin_Handled;
}
Action C_Key(int args) { char k[64], v[128]; GetCmdArg(2, k, sizeof(k)); BossData b = FF2R_GetBossData(GetCmdArgInt(1)); if(b) b.GetString(k, v, sizeof(v), "(missing)"); PrintToServer("[TEST] key %s = %s", k, v); return Plugin_Handled; }
Action C_Set(int args) { char k[64], v[128]; GetCmdArg(2, k, sizeof(k)); GetCmdArg(3, v, sizeof(v)); FF2R_GetBossData(GetCmdArgInt(1)).SetString(k, v); return Plugin_Handled; }
Action C_Class(int args) { int c = GetCmdArgInt(1); TF2_SetPlayerClass(c, view_as<TFClassType>(GetCmdArgInt(2))); TF2_RespawnPlayer(c); TF2_RegeneratePlayer(c); return Plugin_Handled; }
Action C_Near(int args) { float p[3]; GetClientAbsOrigin(GetCmdArgInt(2), p); p[2] += 90.0; TeleportEntity(GetCmdArgInt(1), p); return Plugin_Handled; }
Action C_Spy(int args) { int s = GetCmdArgInt(1), b = GetCmdArgInt(2); TF2_DisguisePlayer(s, view_as<TFTeam>(GetClientTeam(b)), TF2_GetPlayerClass(b), b); return Plugin_Handled; }
Action C_Voice(int args)
{
	int s = GetCmdArgInt(1); PrintToServer("[TEST] spy disguised %d target %d class %d", TF2_IsPlayerInCondition(s, TFCond_Disguised), GetEntPropEnt(s, Prop_Send, "m_hDisguiseTarget"), GetEntProp(s, Prop_Send, "m_nDisguiseClass"));
	PrecacheSound("vo/spy_battlecry01.mp3"); int c[MAXPLAYERS], n; for(int i = 1; i <= MaxClients; i++) if(IsClientInGame(i)) c[n++] = i;
	Vo = 0; EmitSound(c, n, "vo/spy_battlecry01.mp3", s, SNDCHAN_VOICE); PrintToServer("[TEST] one voice line became %d sounds", Vo); return Plugin_Handled;
}
Action C_Text(int args) { ShowText = GetCmdArgInt(1) != 0;  return Plugin_Handled; }
Action Msg_Hud(UserMsg id, BfRead m, const int[] pl, int n, bool r, bool i) { if(ShowText) { char s[256]; m.ReadString(s, sizeof(s)); DataPack p; CreateDataTimer(0.0, T_Print, p); p.WriteCell(n ? pl[0] : 0); p.WriteString(s); } return Plugin_Continue; }
Action Msg_Say(UserMsg id, BfRead m, const int[] pl, int n, bool r, bool i) { if(ShowText) { char s[256]; m.ReadByte(); m.ReadByte(); m.ReadString(s, sizeof(s)); DataPack p; CreateDataTimer(0.0, T_Print, p); p.WriteCell(n ? pl[0] : 0); p.WriteString(s); } return Plugin_Continue; }
Action T_Print(Handle t, DataPack p) { p.Reset(); char s[256]; int c = p.ReadCell(); p.ReadString(s, sizeof(s)); PrintToServer("[TEST] text for %d: %s", c, s); return Plugin_Continue; }
Action C_Lang(int args) { char s[8]; GetCmdArg(2, s, sizeof(s)); int l = GetLanguageByCode(s); SetClientLanguage(GetCmdArgInt(1), l); PrintToServer("[TEST] client %d has language %d, server %d", GetCmdArgInt(1), GetClientLanguage(GetCmdArgInt(1)), GetServerLanguage()); return Plugin_Handled; }
Action C_Bar(int args) { int e = FindEntityByClassname(-1, "monster_resource"); PrintToServer("[TEST] health bar %d of 255", e == -1 ? -1 : GetEntProp(e, Prop_Send, "m_iBossHealthPercentageByte", 2)); return Plugin_Handled; }
Action C_Slot(int args) { FF2R_DoBossSlot(GetCmdArgInt(1), GetCmdArgInt(2)); return Plugin_Handled; }
Action C_Weapons(int args) { int c = GetCmdArgInt(1); char l[512], cl[64]; for(int s; s < 48; s++) { int w = GetEntPropEnt(c, Prop_Send, "m_hMyWeapons", s); if(w == -1) continue; GetEntityClassname(w, cl, sizeof(cl)); Format(l, sizeof(l), "%s [%d] %s %d", l, s, cl, GetEntProp(w, Prop_Send, "m_iItemDefinitionIndex")); } PrintToServer("[TEST] weapons:%s, active %d", l, GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon")); return Plugin_Handled; }
Action C_Fire(int args) { int e = CreateEntityByName("tf_projectile_rocket"); int c = GetCmdArgInt(1); float p[3]; GetClientEyePosition(c, p); SetEntPropEnt(e, Prop_Send, "m_hOwnerEntity", c); SetEntProp(e, Prop_Send, "m_iTeamNum", GetClientTeam(c)); DispatchSpawn(e); TeleportEntity(e, p); char m[128]; GetEntPropString(e, Prop_Data, "m_ModelName", m, sizeof(m)); PrintToServer("[TEST] rocket has model %s", m); return Plugin_Handled; }
Action C_Kill(int args) { int v = GetCmdArgInt(1), a = GetCmdArgInt(2); SDKHooks_TakeDamage(v, a, a, 5000.0, DMG_CLUB); PrintToServer("[TEST] %N alive %d", v, IsPlayerAlive(v)); return Plugin_Handled; }

StringMap Used; int MedicOf, MedicWho;
public void FF2R_OnAbility(int client, const char[] ability, AbilityData cfg) { if(!Used) Used = new StringMap(); int n; Used.GetValue(ability, n); Used.SetValue(ability, n + 1); }
Action C_Used(int args) { char s[64]; GetCmdArg(1, s, sizeof(s)); int n; if(Used) { Used.GetValue(s, n); if(args > 1) Used.SetValue(s, 0); } PrintToServer("[TEST] %s was used %d times", s, n); return Plugin_Handled; }
Action C_MenuP(int args)
{
	char f1[64], fn[96], k[64]; GetCmdArg(1, f1, sizeof(f1)); GetCmdArg(2, fn, sizeof(fn)); GetCmdArg(4, k, sizeof(k)); int c = GetCmdArgInt(3); Handle p = Core(f1); Function f = p ? GetFunctionByName(p, fn) : INVALID_FUNCTION;
	if(f == INVALID_FUNCTION) { PrintToServer("[TEST] no function %s", fn); return Plugin_Handled; }
	Menu m = new Menu(DummyH); m.AddItem(k, k); Call_StartFunction(p, f); Call_PushCell(m); Call_PushCell(MenuAction_Select); Call_PushCell(c); Call_PushCell(0); int r, e = Call_Finish(r); if(e) PrintToServer("[TEST] menu error %d", e); delete m; return Plugin_Handled;
}
Action C_Wear(int args)
{
	int c = GetCmdArgInt(1), n; char l[512], m[128], cl[64];
	for(int i; i < TF2Util_GetPlayerWearableCount(c); i++) { int e = TF2Util_GetPlayerWearable(c, i); if(e == -1) continue; n++; GetEntityClassname(e, cl, sizeof(cl)); ModelIndexToString(GetEntProp(e, Prop_Send, "m_nModelIndex"), m, sizeof(m)); Format(l, sizeof(l), "%s [%s %d %s]", l, cl, GetEntProp(e, Prop_Send, "m_iItemDefinitionIndex"), m); }
	PrintToServer("[TEST] %N class %d wears %d things:%s", c, TF2_GetPlayerClass(c), n, l); return Plugin_Handled;
}
void ModelIndexToString(int i, char[] m, int s) { if(i < 0) { strcopy(m, s, "(own model)"); return; } int t = FindStringTable("modelprecache"); ReadStringTable(t, i, m, s); }
Action C_Hat(int args) { int c = GetCmdArgInt(1), e = CreateEntityByName("tf_wearable"); SetEntProp(e, Prop_Send, "m_iItemDefinitionIndex", 940); SetEntProp(e, Prop_Send, "m_bInitialized", 1); DispatchSpawn(e); SetEntProp(e, Prop_Send, "m_bValidatedAttachedEntity", true); TF2Util_EquipPlayerWearable(c, e); return Plugin_Handled; }
Action C_Minion(int args) { int c = GetCmdArgInt(1); FF2R_CreateBoss(c, FF2R_GetSpecialData(GetCmdArgInt(2)), GetCmdArgInt(3)); FF2R_SetClientMinion(c, 1); TF2_RespawnPlayer(c); return Plugin_Handled; }
Action C_Hp(int args) { int c = GetCmdArgInt(1); SetEntityHealth(c, GetCmdArgInt(2)); PrintToServer("[TEST] %N has %d of %d health", c, GetClientHealth(c), FF2R_GetBossData(c) ? FF2R_GetBossData(c).MaxHealth : -1); return Plugin_Handled; }
Action C_Flag(int args)
{
	char s[16]; GetCmdArg(1, s, sizeof(s)); int c = GetCmdArgInt(2), e;
	if(StrEqual(s, "enable")) { e = FindEntityByClassname(-1, "tf_logic_arena"); if(e != -1) FireEntityOutput(e, "OnCapEnabled", e, 0.0); }
	e = FindEntityByClassname(-1, "item_teamflag"); if(e == -1) { PrintToServer("[TEST] no bomb"); return Plugin_Handled; }
	float p[3]; GetEntPropVector(e, Prop_Send, "m_vecOrigin", p);
	if(StrEqual(s, "touch")) TeleportEntity(c, p);
	if(StrEqual(s, "reset")) AcceptEntityInput(e, "ForceReset");
	if(StrEqual(s, "drop")) AcceptEntityInput(e, "ForceDrop");
	PrintToServer("[TEST] bomb of team %d type %d, status %d, carried by %d", GetEntProp(e, Prop_Send, "m_iTeamNum"), GetEntProp(e, Prop_Send, "m_nType"), GetEntProp(e, Prop_Send, "m_nFlagStatus"), GetEntPropEnt(e, Prop_Send, "moveparent")); return Plugin_Handled;
}
Action C_Sounds(int args) { PrintSounds = GetCmdArgInt(1) != 0; return Plugin_Handled; }
int Marker(int p) { int e = -1; while((e = FindEntityByClassname(e, "entity_revive_marker")) != -1) if(GetEntPropEnt(e, Prop_Send, "m_hOwner") == p) return e; return -1; }
Action C_Medic(int args) { MedicOf = GetCmdArgInt(1); MedicWho = GetCmdArgInt(2); int w = MedicOf ? GetPlayerWeaponSlot(MedicOf, 1) : -1; if(w != -1) TF2Util_SetPlayerActiveWeapon(MedicOf, w); PrintToServer("[TEST] medic %d, marker %d", MedicOf, MedicWho ? Marker(MedicWho) : -1); return Plugin_Handled; }
void O_Cap(const char[] o, int c, int a, float d) { PrintToServer("[TEST] tf_logic_arena fires %s at %.1f, state %d", o, GetGameTime(), GameRules_GetRoundState()); }
void E_Cap(Event e, const char[] n, bool b) { PrintToServer("[TEST] a capture starts at %.1f", GetGameTime()); }
void E_Capped(Event e, const char[] n, bool b) { PrintToServer("[TEST] the point is captured at %.1f by team %d", GetGameTime(), e.GetInt("team")); }
Action C_Point(int args)
{
	int e = -1; char n[64]; float t = GameRules_GetPropFloat("m_flCapturePointEnableTime");
	while((e = FindEntityByClassname(e, "team_control_point")) != -1) { GetEntPropString(e, Prop_Data, "m_iName", n, sizeof(n)); PrintToServer("[TEST] point '%s' locked %d, hidden %d", n, GetEntProp(e, Prop_Data, "m_bLocked"), (GetEntProp(e, Prop_Send, "m_fEffects") & 32) != 0); }
	e = -1; while((e = FindEntityByClassname(e, "prop_dynamic")) != -1) { char d[64]; GetEntPropString(e, Prop_Data, "m_ModelName", d, sizeof(d)); if(StrContains(d, "brsphere") != -1) PrintToServer("[TEST] the dome is there"); }
	PrintToServer("[TEST] time %.1f, point opens at %.1f, state %d, arena logic %d", GetGameTime(), t, GameRules_GetRoundState(), FindEntityByClassname(-1, "tf_logic_arena")); return Plugin_Handled;
}
Action C_Stand(int args)
{
	int e = FindEntityByClassname(-1, "trigger_capture_area"); if(e == -1) { PrintToServer("[TEST] no capture area"); return Plugin_Handled; }
	float p[3], a[3], b[3]; GetEntPropVector(e, Prop_Data, "m_vecAbsOrigin", p); GetEntPropVector(e, Prop_Send, "m_vecMins", a); GetEntPropVector(e, Prop_Send, "m_vecMaxs", b);
	for(int i; i < 2; i++) p[i] += (a[i] + b[i]) / 2.0; p[2] += a[2] + 20.0;
	TeleportEntity(GetCmdArgInt(1), p, _, {0.0, 0.0, 0.0}); PrintToServer("[TEST] capture area disabled %d", GetEntProp(e, Prop_Data, "m_bDisabled")); return Plugin_Handled;
}
int SwingWho, SwingAt; float SwingEnd;
Action C_Swing(int args)
{
	SwingWho = GetCmdArgInt(1); SwingAt = GetCmdArgInt(2); SwingEnd = GetGameTime() + 0.6;
	float p[3], q[3]; GetClientAbsOrigin(SwingAt, p); q = p; q[0] += 60.0; TeleportEntity(SwingWho, q, {0.0, 180.0, 0.0}, {0.0, 0.0, 0.0});
	SDKHook(SwingAt, SDKHook_OnTakeDamage, SwingHit); return Plugin_Handled;
}
Action SwingHit(int v, int &a, int &inf, float &d, int &t) { PrintToServer("[TEST] a real hit: damagetype %d", t); SDKUnhook(v, SDKHook_OnTakeDamage, SwingHit); return Plugin_Continue; }
public Action OnPlayerRunCmd(int c, int &b, int &imp, float v[3], float a[3])
{
	if(c == SwingWho && GetGameTime() < SwingEnd) { b |= IN_ATTACK; a = view_as<float>({10.0, 180.0, 0.0}); return Plugin_Changed; }
	if(c != MedicOf || !MedicWho) return Plugin_Continue;
	int e = Marker(MedicWho); if(e == -1) return Plugin_Continue;
	float p[3], q[3], d[3]; GetEntPropVector(e, Prop_Data, "m_vecAbsOrigin", p); q = p; q[0] += 90.0; GetClientEyePosition(c, d); SubtractVectors(p, d, d); d[2] += 30.0; GetVectorAngles(d, a);
	GetClientAbsOrigin(c, d); if(GetVectorDistance(d, q) > 60.0) TeleportEntity(c, q, a, {0.0, 0.0, 0.0}); else TeleportEntity(c, _, a, {0.0, 0.0, 0.0});
	v[0] = v[1] = 0.0; b = IN_ATTACK; return Plugin_Changed;
}
Action C_State(int args) { int c = GetCmdArgInt(1); float p[3]; GetClientAbsOrigin(c, p); PrintToServer("[TEST] %N alive %d class %d at %.0f %.0f %.0f, just revived %d, weapon %d, health %d", c, IsPlayerAlive(c), TF2_GetPlayerClass(c), p[0], p[1], p[2], TF2_IsPlayerInCondition(c, TFCond_DisguisedAsDispenser), GetEntPropEnt(c, Prop_Send, "m_hActiveWeapon"), GetClientHealth(c)); return Plugin_Handled; }
Action C_Markers(int args) { int e = -1, n; char l[256]; while((e = FindEntityByClassname(e, "entity_revive_marker")) != -1) { n++; Format(l, sizeof(l), "%s %d", l, GetEntPropEnt(e, Prop_Send, "m_hOwner")); } PrintToServer("[TEST] %d revive markers, of%s", n, l); return Plugin_Handled; }
Action C_Zap(int args) { int c = GetCmdArgInt(1), e = CreateEntityByName("trigger_hurt"); SDKHooks_TakeDamage(c, e, e, 50.0, DMG_GENERIC, -1, NULL_VECTOR, NULL_VECTOR, false); RemoveEntity(e); return Plugin_Handled; }
Action C_Move(int args) { float p[3]; GetClientAbsOrigin(GetCmdArgInt(1), p); p[2] += GetCmdArgFloat(2); TeleportEntity(GetCmdArgInt(1), p, _, {0.0, 0.0, 0.0}); return Plugin_Handled; }
Action C_Win(int args) { Event e = CreateEvent("teamplay_round_win", true); e.SetInt("team", GetCmdArgInt(1)); e.SetInt("winreason", 2); e.Fire(); return Plugin_Handled; }
Action C_Active(int args) { int c = GetCmdArgInt(1), w = GetPlayerWeaponSlot(c, GetCmdArgInt(2)); if(w != -1) TF2Util_SetPlayerActiveWeapon(c, w); PrintToServer("[TEST] slot %d has %d", GetCmdArgInt(2), w); return Plugin_Handled; }

// what is on the screen; cc_scr client [file] puts another one there first
Action C_Scr(int args) { char f[PLATFORM_MAX_PATH]; GetCmdArg(2, f, sizeof(f)); Scr(GetCmdArgInt(1), f); return Plugin_Handled; }
void Scr(int c, const char[] file = "")
{
	char s[PLATFORM_MAX_PATH]; if(file[0]) { SetVariantString(StrEqual(file, "none") ? "" : file); AcceptEntityInput(c, "SetScriptOverlayMaterial", c, c); }
	GetEntPropString(c, Prop_Send, "m_szScriptOverlayMaterial", s, sizeof(s)); PrintToServer("[TEST] screen of %d%s: '%s'", c, file[0] ? " gets another picture" : "", s);
}
// cc_wet client function [file]: the boss touches water for a moment
Action C_Wet(int args)
{
	int c = GetCmdArgInt(1); char fn[96], f[PLATFORM_MAX_PATH]; GetCmdArg(2, fn, sizeof(fn)); GetCmdArg(3, f, sizeof(f)); Handle p = Core("ff2r_status_abilities.smx"); Function g = p ? GetFunctionByName(p, fn) : INVALID_FUNCTION;
	if(g == INVALID_FUNCTION) { PrintToServer("[TEST] no function"); return Plugin_Handled; }
	SetEntProp(c, Prop_Send, "m_nWaterLevel", 2); Call_StartFunction(p, g); Call_PushCell(c); Call_Finish(); Scr(c);
	if(f[0]) Scr(c, f);
	SetEntProp(c, Prop_Send, "m_nWaterLevel", 0); Call_StartFunction(p, g); Call_PushCell(c); Call_Finish(); PrintToServer("[TEST] out of the water"); Scr(c); return Plugin_Handled;
}
Action C_Snd(int args) { char k[64]; GetCmdArg(2, k, sizeof(k)); PrintToServer("[TEST] sound %s: %d", k, FF2R_EmitBossSoundToAll(k, GetCmdArgInt(1))); return Plugin_Handled; }
// cc_nest victim condition: something hurts this player again in the middle of every hit and gives the condition. 0 stops it
int NestCond;
Action C_Nest(int args) { int v = GetCmdArgInt(1); SDKUnhook(v, SDKHook_OnTakeDamage, NestHit); NestCond = GetCmdArgInt(2); if(NestCond) SDKHook(v, SDKHook_OnTakeDamage, NestHit); return Plugin_Handled; }
Action NestHit(int v, int &a, int &i, float &d, int &t)
{
	static bool busy; if(busy || a < 1 || a > MaxClients) return Plugin_Continue;
	busy = true; TF2_AddCondition(v, view_as<TFCond>(NestCond), 3.0); SDKHooks_TakeDamage(v, a, a, 5.0, DMG_CLUB|DMG_PREVENT_PHYSICS_FORCE, _, _, _, false); busy = false; return Plugin_Continue;
}
Action C_HitV(int args) { int v = GetCmdArgInt(1), a = GetCmdArgInt(2); SetEntityHealth(v, 200); TF2_RemoveCondition(v, TFCond_Jarated); if(args > 2) TF2_AddCondition(v, TFCond_Jarated, 5.0); SDKHooks_TakeDamage(v, a, a, 10.0, DMG_CLUB|DMG_PREVENT_PHYSICS_FORCE, _, _, _, false); PrintToServer("[TEST] hit, health %d, condition now %d", GetClientHealth(v), TF2_IsPlayerInCondition(v, TFCond_Jarated)); return Plugin_Handled; }
Action C_Tgt(int args) { FF2R_GetBossData(GetCmdArgInt(1)).SetInt("target userid", GetClientUserId(GetCmdArgInt(2))); return Plugin_Handled; }
// cc_give victim boss [1]: this player hurts itself, and the hit is given to the boss
int GiveTo;
Action C_Give(int args)
{
	int v = GetCmdArgInt(1); GiveTo = GetCmdArgInt(2); SetEntityHealth(v, 200); TF2_RemoveCondition(v, TFCond_Jarated); if(args > 2) TF2_AddCondition(v, TFCond_Jarated, 5.0);
	SDKHook(v, SDKHook_OnTakeDamage, GiveHit); SDKHooks_TakeDamage(v, v, v, 10.0, DMG_CLUB|DMG_PREVENT_PHYSICS_FORCE, _, _, _, false); SDKUnhook(v, SDKHook_OnTakeDamage, GiveHit);
	PrintToServer("[TEST] given hit, health %d, condition %d", GetClientHealth(v), TF2_IsPlayerInCondition(v, TFCond_Jarated)); return Plugin_Handled;
}
Action GiveHit(int v, int &a, int &i, float &d, int &t) { a = GiveTo; return Plugin_Changed; }

Action C_Look(int args)
{
	int c = GetCmdArgInt(1), r, g, b, a; GetEntityRenderColor(c, r, g, b, a);
	PrintToServer("[TEST] %d gravity %.2f scale %.2f color %d %d %d, timescale %.2f", c, GetEntityGravity(c), GetEntPropFloat(c, Prop_Send, "m_flModelScale"), r, g, b, FindConVar("host_timescale").FloatValue); return Plugin_Handled;
}
