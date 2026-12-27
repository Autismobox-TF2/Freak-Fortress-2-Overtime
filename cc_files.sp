// Stands in for the File Network plugin: says what is asked, and fails the first times. No player gets a file.
#include <sourcemod>
#include <filenetwork>
int Fail;
public Plugin myinfo = { name = "FF2R Code Check File Network", author = "FF2 test", description = "", version = "1" };
public APLRes AskPluginLoad2(Handle me, bool late, char[] e, int l)
{
	RegPluginLibrary("filenetwork"); CreateNative("FileNet_RequestFile", N_Request); CreateNative("FileNet_SendFile", N_Send);
	CreateNative("FileNet_IsFileInWaitingList", N_No); CreateNative("FileNet_GetNetChanPtr", N_No); return APLRes_Success;
}
public void OnPluginStart() { RegServerCmd("cc_files_fail", C_Fail); }
Action C_Fail(int args) { Fail = GetCmdArgInt(1); return Plugin_Handled; }
any N_No(Handle p, int n) { return 0; }
void Later(Handle p, bool req, bool ok)
{
	char f[PLATFORM_MAX_PATH]; GetNativeString(2, f, sizeof(f)); DataPack d; CreateDataTimer(0.3, T_Done, d, TIMER_FLAG_NO_MAPCHANGE);
	d.WriteCell(p); d.WriteFunction(GetNativeFunction(3)); d.WriteCell(GetNativeCell(1)); d.WriteString(f); d.WriteCell(GetNativeCell(4)); d.WriteCell(req); d.WriteCell(ok);
}
any N_Request(Handle p, int n) { Later(p, true, false); return 0; }
any N_Send(Handle p, int n)
{
	char f[PLATFORM_MAX_PATH]; GetNativeString(2, f, sizeof(f)); bool check = StrContains(f, ".") != -1 && StrContains(f, "_0.txt") != -1;
	bool ok = check || Fail <= 0; if(!ok) Fail--;
	PrintToServer("[TEST] %.0f client %d: %s %s %s", GetGameTime(), GetNativeCell(1), check ? "note" : "file", f, ok ? "sent" : "NOT sent"); if(ok) Later(p, false, true); return ok;
}
Action T_Done(Handle t, DataPack d)
{
	d.Reset(); Handle p = d.ReadCell(); Function f = d.ReadFunction(); int c = d.ReadCell(); char s[PLATFORM_MAX_PATH]; d.ReadString(s, sizeof(s)); any v = d.ReadCell(); bool req = d.ReadCell(), ok = d.ReadCell();
	if(f == INVALID_FUNCTION) return Plugin_Continue;
	Call_StartFunction(p, f); Call_PushCell(c); Call_PushString(s); if(req) Call_PushCell(1); Call_PushCell(ok); Call_PushCell(v); Call_Finish(); return Plugin_Continue;
}
