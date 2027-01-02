/*
	The other half of the tests, see tests/README.md. Never put this on a server where people play.

	It is an ability plugin like any other. It counts how often each ability of a boss is used, in the config of that boss
	as "test uses" and "test forwards", which the tests in rounds.sp look at. It also tests what ability plugins share in parts.sp, free_spot.sp and projectiles.sp.
*/

#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2>
#include <tf2_stocks>
#include <cfgmap>
#undef REQUIRE_PLUGIN	// For the last test, without the core
#include <ff2r>

#pragma semicolon 1
#pragma newdecls required

#define MAXTF2PLAYERS	MAXPLAYERS+1

#include "tests/harness.sp"
#include "freak_fortress_2/free_spot.sp"
#include "freak_fortress_2/parts.sp"
#include "tests/targets.sp"
#include "freak_fortress_2/projectiles.sp"
#include "tests/projectiles.sp"

public Plugin myinfo =
{
	name		=	"Freak Fortress 2: Overtime - Test Abilities",
	author		=	"Autismobox",
	description	=	"Counts abilities for the tests",
	version		=	"1.0.0"
}

public void OnAllPluginsLoaded()
{
	Test_Run("parts: which players are chosen", Parts_Chosen);
	Test_Run("parts: maximum distance", Parts_Distance);
	Test_Run("parts: curve", Parts_Curve);
	Test_Run("parts: blank slots", Parts_Slots);
	Test_Run("parts: colors", Parts_Colors);
	Test_Run("parts: endless effects", Parts_Endless);
	Test_Run("parts: end of a round", Parts_RoundOver);
	Test_Run("parts: slot of a player who is no boss", Parts_NoBoss);
	Projectiles_Start();
}

// For the tests that wait for a round. The last one writes that this plugin is done
void Tests_Done()
{
	static int done;
	if(++done == 3)
		Test_Write("DONE abilities");
}

// The walls and spawn points of the map aren't there before this
public void OnMapStart()
{
	static bool done;
	if(done)
		return;
	
	done = true;
	Test_Run("free spot: next to a wall", FreeSpot_Wall);
}

// The core is done with its tests and goes first, like it can when a server stops
public void OnLibraryRemoved(const char[] name)
{
	if(StrEqual(name, "ff2r"))
		CreateTimer(0.1, Timer_EndPlugins);
}

// OnPluginEnd of an ability plugin has to work without the core. What goes wrong is in the error log
static Action Timer_EndPlugins(Handle timer)
{
	char file[64];
	ArrayList files = new ArrayList(ByteCountToCells(sizeof(file)));
	Handle iter = GetPluginIterator();
	while(MorePlugins(iter))
	{
		GetPluginFilename(ReadPlugin(iter), file, sizeof(file));
		if(!StrContains(file, "ff2r_"))
			files.PushString(file);
	}
	delete iter;
	
	int length = files.Length;
	for(int i; i < length; i++)
	{
		files.GetString(i, file, sizeof(file));
		ServerCommand("sm plugins unload %s", file);
	}
	delete files;
	
	ServerCommand("quit");
	return Plugin_Continue;
}

static void Count(ConfigData cfg, const char[] key)
{
	cfg.SetInt(key, cfg.GetInt(key) + 1);
}

public Action FF2R_OnAbilityPre(int client, const char[] ability, AbilityData cfg, bool &result)
{
	if(StrEqual(ability, "special_test_blocked"))
	{
		result = false;
		return Plugin_Changed;
	}
	return Plugin_Continue;
}

// Only for the abilities of this plugin
public void FF2R_OnAbility(int client, const char[] ability, AbilityData cfg)
{
	Count(cfg, "test uses");
	
	if(StrEqual(ability, "rage_test_each"))
		Targets_Run(client, true);
	else if(StrEqual(ability, "rage_test_each_aimed"))
		Targets_AimedStart(client);
	else if(StrEqual(ability, "rage_test_each_delay"))
		Targets_DelayStart(client);
	else if(!StrContains(ability, "special_test_each"))
		Targets_EachUsed(client, StrEqual(ability, "special_test_each") ? 0 : 1);
	
	// Dying, so without health but still alive for the game
	int target = GetTarget(client);
	if(target)
		Count(cfg, "test targets");
	
	if(target && GetClientHealth(target) < 1)
		Count(cfg, "test targets killed");
	
	// Not again and again when something is wrong, as that stops FF2
	if(StrEqual(ability, "special_test_kill_chain") && cfg.GetInt("test uses") < 5)
		HurtEnemies(client);
	
	if(StrEqual(ability, "rage_test_targets"))
	{
		Targets_Run(client);
		Targets_SettledStart(client);	// Calls Tests_Done at the end
	}
	
	if(StrEqual(ability, "special_test_replace"))
		FF2R_CreateBoss(client, FF2R_GetBossData(client), GetClientTeam(client));
	
	// The settings are still there for the rest of the ability
	if(StrEqual(ability, "special_test_remove"))
	{
		FF2R_CreateBoss(client, null);
		cfg.GetInt("slot");
	}
}

// Also hurts an enemy who is dying, as the game still sees them as alive
static void HurtEnemies(int client)
{
	for(int target = 1; target <= MaxClients; target++)
	{
		if(IsClientInGame(target) && IsPlayerAlive(target) && GetClientTeam(target) != GetClientTeam(client))
			SDKHooks_TakeDamage(target, client, client, 20.0);
	}
}

// For the abilities of every plugin
public void FF2R_OnAbilityPost(int client, const char[] ability, AbilityData cfg)
{
	Count(cfg, "test forwards");
}

public void FF2R_OnBossCreated(int client, BossData cfg, bool setup)
{
	Count(cfg, setup ? "test setups" : "test starts");
}

// The last music that the boss got to hear
public Action FF2R_OnMusicStart(int client, FF2RMusicInfo info)
{
	BossData cfg = FF2R_GetBossData(client);
	if(cfg)
		cfg.SetString("test music", info.path);
	
	return Plugin_Continue;
}

static ConfigData Empty()
{
	return view_as<ConfigData>(new StringMap());
}

static void Parts_Chosen()
{
	ConfigData cfg = Empty();
	Check(IsChosen(cfg, Group_Enemies, Group_Enemies), "the usual group without a choice");
	Check(!IsChosen(cfg, Group_Boss, Group_Enemies), "another group without a choice");
	
	cfg.SetString("allies", "true");
	Check(IsChosen(cfg, Group_Allies, Group_Enemies), "a chosen group");
	Check(!IsChosen(cfg, Group_Enemies, Group_Enemies), "the usual group when another is chosen");
	
	cfg.SetString("allies", "");
	cfg.SetString("enemies", "false");
	Check(!IsChosen(cfg, Group_Enemies, Group_Enemies), "the usual group when it is turned off");
	DeleteCfg(cfg);
}

static void Parts_Distance()
{
	ConfigData cfg = Empty();
	CheckFloat(GetMaxDistance(cfg), NO_LIMIT, "without \"distance\"");
	cfg.SetString("distance", "");
	CheckFloat(GetMaxDistance(cfg), NO_LIMIT, "with a blank \"distance\"");
	cfg.SetString("distance", "450.5");
	CheckFloat(GetMaxDistance(cfg), 450.5, "with \"distance\"");
	DeleteCfg(cfg);
}

static void Parts_Slots()
{
	ConfigData cfg = Empty();
	CheckInt(GetSlot(cfg, "low"), NO_SLOT, "a slot that is left out");
	CheckInt(GetSlot(cfg, "low", 5), 5, "the usual slot for one that is left out");
	cfg.SetString("low", "");
	CheckInt(GetSlot(cfg, "low"), NO_SLOT, "a blank slot");
	CheckInt(GetSlot(cfg, "low", 5), 5, "the usual slot for a blank one");
	cfg.SetString("low", "0");
	CheckInt(GetSlot(cfg, "low", 5), 0, "slot 0");
	cfg.SetString("low", "-1");
	CheckInt(GetSlot(cfg, "low", 5), -1, "slot -1");
	cfg.SetString("low", "0x0A");
	CheckInt(GetSlot(cfg, "low", 5), 10, "slot 0x0A");
	cfg.SetInt("low", 12);
	CheckInt(GetSlot(cfg, "low"), 12, "a slot that was changed during the round");
	DeleteCfg(cfg);
}

static void Parts_Curve()
{
	CheckFloat(CurveDistance(0.3, 0.0), 0.3, "no curve");
	CheckFloat(CurveDistance(0.3, 1.0), 0.3, "a straight curve");
	CheckFloat(CurveDistance(0.0, 2.0), 0.0, "the start of a curve");
	CheckFloat(CurveDistance(1.0, 2.0), 1.0, "the end of a curve");
	CheckFloat(CurveDistance(0.5, 2.0), 0.866025, "halfway a curve");
}

static void Parts_Colors()
{
	ConfigData cfg = Empty();
	int color[4];
	Check(!GetColor(cfg, color), "a color was found in an empty config");
	
	cfg.SetString("color", "10 ; 20 ; 30 ; 40");
	Check(GetColor(cfg, color), "a color with four numbers was not found");
	Check(color[0] == 10 && color[1] == 20 && color[2] == 30 && color[3] == 40, "four numbers became %d %d %d %d", color[0], color[1], color[2], color[3]);
	
	cfg.SetString("color", "10 ; 20 ; 30");
	GetColor(cfg, color);
	CheckInt(color[3], 255, "alpha that was left out");
	DeleteCfg(cfg);
}

static void Parts_Endless()
{
	Check(IsEndlessEffect("utaunt_beams_yellow"), "an effect of a taunt");
	Check(IsEndlessEffect("unusual_storm"), "an effect of a hat");
	Check(IsEndlessEffect("spell_lightningball_parent_blue"), "the ball of the lightning spell");
	Check(!IsEndlessEffect("spell_lightningball_hit_blue"), "the hit of the lightning spell");
	Check(!IsEndlessEffect("yikes_fx"), "an effect that ends");
	Check(!IsEndlessEffect(""), "no effect");
}

// FF2R_DoBossSlot itself gives an error here
static void Parts_NoBoss()
{
	Check(!FF2R_GetBossData(1), "the first player is a boss before any round");
	DoSlot(1, 0);
	DoSlot(1, 10, 12);
}

static void Parts_RoundOver()
{
	Check(!IsRoundOver(RoundState_Stalemate, RoundState_Stalemate), "during the same arena round");
	Check(IsRoundOver(RoundState_Stalemate, RoundState_TeamWin), "when a team won");
	Check(IsRoundOver(RoundState_Stalemate, RoundState_Preround), "when the next round is set up");
	Check(IsRoundOver(RoundState_TeamWin, RoundState_Preround), "from the end of one round to the next");
	Check(!IsRoundOver(RoundState_Preround, RoundState_Stalemate), "when a round starts after its setup");
}

static void FreeSpot_Wall()
{
	int spawn = FindEntityByClassname(-1, "info_player_teamspawn");
	if(spawn == -1)
	{
		Check(false, "the map has no spawn point");
		return;
	}
	
	// As far as a normal player can walk to one side, so right against a wall
	float pos[3], far[3], spot[3];
	GetEntPropVector(spawn, Prop_Data, "m_vecOrigin", pos);
	pos[2] += 20.0;
	far = pos;
	far[0] += 4096.0;
	TR_TraceHullFilter(pos, far, {-24.0, -24.0, 0.0}, {24.0, 24.0, 82.0}, MASK_PLAYERSOLID, OnlyWorld);
	Check(TR_DidHit(), "no wall next to the spawn point");
	TR_GetEndPosition(pos);
	
	Check(!IsInWall(pos, 1.0), "a normal player is in the wall before the test");
	Check(IsInWall(pos, 1.5), "a big player fits before the test");
	
	Check(FindFreeSpotForSize(0.5, pos, spot), "no spot for a small player");
	CheckFloat(GetVectorDistance(pos, spot), 0.0, "how far a small player is moved");
	Check(FindFreeSpotForSize(1.0, pos, spot), "no spot for a normal player");
	CheckFloat(GetVectorDistance(pos, spot), 0.0, "how far a normal player is moved");
	
	Check(FindFreeSpotForSize(1.5, pos, spot), "no spot for a big player");
	Check(!IsInWall(spot, 1.5), "a big player is put in the wall");
	Check(GetVectorDistance(pos, spot) < 100.0, "a big player is moved %.0f units", GetVectorDistance(pos, spot));
	
	Check(!FindFreeSpotForSize(200.0, pos, spot), "a spot for a player who fits nowhere");
}

static bool IsInWall(const float pos[3], float size)
{
	float mins[3] = {-24.0, -24.0, 0.0};
	float maxs[3] = {24.0, 24.0, 62.0};
	ScaleVector(mins, size);
	ScaleVector(maxs, size);
	TR_TraceHullFilter(pos, pos, mins, maxs, MASK_PLAYERSOLID, OnlyWorld);
	return TR_DidHit();
}

static bool OnlyWorld(int entity, int mask)
{
	return !entity;
}
