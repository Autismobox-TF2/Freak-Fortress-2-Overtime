/*
	Sends files to players while they play. The player's game sees normal TF2 packets.

	sender.sp	Puts files on a connection, faster than the engine does
	database.sp	What stays after a restart
	files.sp	Which files there are, and which sets they belong to
	packer.sp	Makes smaller copies of files beforehand, the way the engine would while sending
	players.sp	Who has what, and what goes next
	standins.sp	Shows a normal model to players who don't have the files yet
	fallback.sp	Goes back to the normal download list when streaming doesn't work
*/
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2_stocks>
#include <dhooks>
#include <profiler>
#undef REQUIRE_PLUGIN
#include <filestream>

#pragma semicolon 1
#pragma newdecls required

#define PLUGIN_VERSION	"0.1.22"

#define MAX_FILES	32768	// More go in the normal download list
#define MAX_SETS	1024	// In one map. The files of more go in the normal download list
#define CACHE		"streamcache"

#if defined LAB
#define LINKS		(MAXPLAYERS + 5)	// Connections without a player, for tests between servers
#else
#define LINKS		(MAXPLAYERS + 1)
#endif

ConVar CvarRate, CvarLater, CvarTotal, CvarPackets, CvarTime, CvarEnding, CvarEnabled, CvarLog;
GlobalForward ForwardReady, ForwardWorks, ForwardVision, ForwardVisionUsed;

#include "filestream/log.sp"
#include "filestream/database.sp"
#include "filestream/files.sp"
#include "filestream/sender.sp"
#include "filestream/packer.sp"
#include "filestream/fallback.sp"
#include "filestream/players.sp"
#include "filestream/standins.sp"

public Plugin myinfo =
{
	name		=	"File Stream",
	author		=	"Autismobox",
	description	=	"Sends files to players while they play",
	version		=	PLUGIN_VERSION,
	url			=	"https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime"
};

public APLRes AskPluginLoad2(Handle self, bool late, char[] error, int err_max)
{
	CreateNative("FileStream_AddFile", Native_AddFile);
	CreateNative("FileStream_SetLevel", Native_SetLevel);
	CreateNative("FileStream_HasSet", Native_HasSet);
	CreateNative("FileStream_HasFile", Native_HasFile);
	CreateNative("FileStream_Works", Native_Works);
	CreateNative("FileStream_GetVision", Native_GetVision);
	MarkNativeAsOptional("TF2Attrib_SetByDefIndex");
	MarkNativeAsOptional("TF2Attrib_RemoveByDefIndex");
	RegPluginLibrary("filestream");
	return APLRes_Success;
}

public void OnPluginStart()
{
	LoadTranslations("common.phrases");
	ForwardReady = new GlobalForward("FileStream_OnSetReady", ET_Ignore, Param_Cell, Param_String, Param_Cell);
	ForwardWorks = new GlobalForward("FileStream_OnWorksChanged", ET_Ignore, Param_Cell);
	ForwardVision = new GlobalForward("FileStream_OnVision", ET_Ignore, Param_Cell, Param_CellByRef);
	ForwardVisionUsed = new GlobalForward("FileStream_OnVisionUsed", ET_Ignore, Param_Cell, Param_Cell);

	CreateConVar("filestream_version", PLUGIN_VERSION, "File Stream version", FCVAR_NOTIFY|FCVAR_DONTRECORD);
	CvarEnabled = CreateConVar("filestream_enabled", "0", "1: send files while people play, 0: use the normal download list. Works from the next map on", _, true, 0.0, true, 1.0);
	CvarRate = CreateConVar("filestream_rate", "1500", "KB per second for one player, for files that are needed now", _, true, 10.0, true, 2500.0);
	CvarLater = CreateConVar("filestream_rate_later", "750", "KB per second for one player, for files that aren't needed yet", _, true, 0.0, true, 2500.0);
	CvarTotal = CreateConVar("filestream_rate_total", "12000", "KB per second for all players together. Keep this below the upload speed of the server", _, true, 10.0);
	CvarPackets = CreateConVar("filestream_packets", "14", "Packets per tick for one player", _, true, 1.0, true, 28.0);
	CvarTime = CreateConVar("filestream_time", "3.0", "Milliseconds per tick that sending may take", _, true, 0.5, true, 10.0);
	CvarEnding = CreateConVar("filestream_ending", "1", "How to keep a walking player from jerking. 1: end our packets with an unknown message number, which writes lines in the player's console. 0: send slowly while the player walks. 2: do nothing about it", _, true, 0.0, true, 2.0);
	CvarLog = CreateConVar("filestream_log", "2", "0: only problems, 1: also every player, 2: also every file", _, true, 0.0, true, 2.0);
	AutoExecConfig(true, "filestream");

	Log_PluginStart();
	Database_PluginStart();
	Files_PluginStart();
	Fallback_PluginStart();
	Sender_PluginStart();
	Packer_PluginStart();
	Players_PluginStart();
	StandIns_PluginStart();
}

public void OnPluginEnd()
{
	StandIns_PluginEnd();
	Sender_PluginEnd();
	Fallback_PluginEnd();
}

public void OnMapStart()
{
	Files_MapStart();
	StandIns_MapStart();
}

public void OnAutoConfigsBuffered()
{
	Fallback_ConfigsBuffered();
}

public void OnConfigsExecuted()
{
	Fallback_Decide();
	Files_Settings();
}

public void OnMapEnd()
{
	Sender_MapEnd();
	Players_MapEnd();
	Files_MapEnd();
	Packer_MapEnd();
	Fallback_MapEnd();
}

public void OnClientConnected(int client)
{
	StandIns_Connecting();
}

public void OnClientPutInServer(int client)
{
	StandIns_PutInServer(client);
	Players_PutInServer(client);
}

public void OnClientDisconnect(int client)
{
	Players_Disconnect(client);
}

public void OnEntityCreated(int entity, const char[] classname)
{
	StandIns_EntityCreated(entity, classname);
}

public void OnGameFrame()
{
	StandIns_Frame();
	Players_Frame();
	Sender_Frame();
	Packer_Frame();
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3], float angles[3], int &weapon, int &subtype, int &cmdnum, int &tickcount, int &seed, int mouse[2])
{
	StandIns_Moves(client);
	return Plugin_Continue;
}
