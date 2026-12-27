static char LogPath[PLATFORM_MAX_PATH];

void Log_PluginStart()
{
	BuildPath(Path_SM, LogPath, sizeof(LogPath), "logs/filestream.log");
}

// 0: a problem, 1: about a player, 2: about a file
void Log(int level, const char[] format, any ...)
{
	if(level > CvarLog.IntValue)
		return;

	char buffer[512];
	VFormat(buffer, sizeof(buffer), format, 3);
	LogToFileEx(LogPath, "%s%s", level ? "" : "PROBLEM: ", buffer);
	#if defined LAB
	PrintToServer("[FILESTREAM] %s", buffer);
	#endif
}
