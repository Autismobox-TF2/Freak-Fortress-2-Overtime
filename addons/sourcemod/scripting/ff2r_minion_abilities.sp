/*
	Parts for minions, and for bringing players back.
	The other parts are in the other ff2r_..._abilities plugins. Together they build an ability, whichever plugin they are from.
	
	The "rage_target_..." abilities pick the boss's target, and other parts work on it.
	Abilities in the same slot activate in no particular order. Use different slots when the order matters.
	
	Parts that affect players have a setting for each group: "boss", "target", "enemies" and "allies".
	Most of these also have "aimed enemy", "nearest enemy" and "random enemy": groups of one enemy, within "distance".
	Groups that are left out are not affected. The boss is not one of the allies.
	"distance" is how close to the boss enemies and allies have to be. If left blank, there is no limit.
	"angle" is how far from the boss's crosshair enemies and allies can be, in degrees. Needs line of sight. No max angle if left blank.
	"targets" chooses players and places in more detail, such as the 2 enemies closest to where the boss looks. See docs/targets.md.
	
	"rage_target_boss"	// Turns the target into a boss on the same team as this boss
	{
		"slot"			"0"		// Ability slot
		"minion"		"false"	// If the new boss doesn't need to die for the round to end
		"allow bosses"	"false"	// If it works on targets who are already a boss
		
		"character"	// Boss config of the new boss
		{
			// Boss Config
		}
		"target"		"true"	// If to change the target
		"enemies"		"false"	// If to change a random one of the enemies in range
		"allies"		"false"	// If to change a random ally in range
		"aimed enemy"	"false"	// If to change the enemy under the crosshair
		"nearest enemy"	"false"	// If to change the nearest enemy
		"random enemy"	"false"	// If to change a random enemy
		"distance"		""		// Max distance of enemies and allies
		"targets"		""		// Section that chooses the players instead of these settings, see docs/targets.md
		
		"plugin_name"	"ff2r_minion_abilities"
	}
	
	"rage_target_player"	// Turns bosses into normal players who fight this boss. The last boss of a team never turns
	{
		"slot"			"0"		// Ability slot
		"boss"			"false"	// If this boss turns into a player
		"target"		"true"	// If the target turns into a player
		"enemies"		"false"	// If enemy bosses turn into players
		"allies"		"false"	// If allied bosses turn into players
		"aimed enemy"	"false"	// If the enemy boss under the crosshair turns into a player
		"nearest enemy"	"false"	// If the nearest enemy turns into a player. Does nothing if that isn't a boss
		"random enemy"	"false"	// If a random enemy turns into a player. Does nothing if that isn't a boss
		"distance"		""		// Max distance of enemies and allies. No max range if left blank
		"targets"		""		// Section that chooses the players instead of these settings, see docs/targets.md
		
		"plugin_name"	"ff2r_minion_abilities"
	}
	
	"special_respawn"	// Enemies respawn a limited number of times
	{
		"lives"			"2"			// Respawns per enemy
		"needs teammate"	"false"	// If a teammate has to be alive to respawn. The round goes on without one if false. Uses "true" if left blank
		"delay"			"10.0"		// Respawn time
		"place"			"2"			// Respawn location (0=Where they died, 1=At a random teammate, 2=At their spawn)
		"uber"			"5.0"		// Invulnerability duration after respawning
		"model"			""			// Model left where they died until they respawn, such as "models/props_mvm/mvm_revive_tombstone.mdl". No model if left blank
		"text"			"You will be back in %d seconds. Lives left: %d"	// Text shown to the dead player
		
		"plugin_name"	"ff2r_minion_abilities"
	}

	"sound_respawn"
	{
		"mvm/mvm_revive.wav"	""
	}
	
	"special_revive_markers"	// Dead enemies leave a revive marker that Medics can heal
	{
		"duration"		"30.0"		// Marker duration. 0 means no limit
		"enemies"		"true"		// If enemies leave a marker
		"allies"		"false"		// If the boss's minions leave a marker
		"limit"			"0"			// Max markers per player each round (0=No limit)
		
		"plugin_name"	"ff2r_minion_abilities"
	}
	
	"rage_revive_boss"	// Revives dead teammate bosses
	{
		"slot"			"0"			// Ability slot
		"amount"		"1"			// Amount of bosses to revive
		"health"		"0.2"		// Fraction of their max health
		
		"plugin_name"	"ff2r_minion_abilities"
	}
	
	"rage_switch_team"	// Makes players fight for the boss for a while. Ends on death. The last enemy never switches
	{
		"slot"			"0"			// Ability slot
		"duration"		"8.0"		// Duration. 0 lasts the rest of the round
		"uber"			"1.0"		// Invulnerability duration after switching
		"target"		"false"		// If the target switches
		"enemies"		"true"		// If enemies switch
		"aimed enemy"	"false"		// If the enemy under the crosshair switches
		"nearest enemy"	"false"		// If the nearest enemy switches
		"random enemy"	"false"		// If a random enemy switches
		"distance"		"800.0"		// Max distance of enemies
		"targets"		""			// Section that chooses the players instead of these settings, see docs/targets.md
		"back"			"false"		// If to return everyone who switched instead
		
		"plugin_name"	"ff2r_minion_abilities"
	}

	"sound_switch_team"
	{
		"ambient/halloween/mysterious_perc_01.wav"	""
	}
	
	"special_rolling"	// Constantly rolls forward and hurts enemies on contact, such as a boulder minion. Steered with A and D or the mouse
	{
		"minimum speed"	"440.0"		// Minimum random speed on the ground. Halved in midair
		"maximum speed"	"600.0"		// Maximum random speed on the ground. Capped by "maxspeed"
		"turn"			"120.0"		// Turn speed in degrees per second
		"damage"		"40.0"		// Damage to enemies
		"push"			"3.0"		// Knockback multiplier based on speed
		"interval"		"12.0"		// Time before the same enemy can get hurt again
		"reach"			"70.0"		// Hit radius
		"height"		"103.0"		// Hit height
		"buildings"		"true"		// If it destroys buildings
		"max damage"	"50.0"		// Max damage taken per hit. 0 means no limit
		"particle"		""			// Particle effect on hit
		
		"plugin_name"	"ff2r_minion_abilities"
	}

	"sound_rolling_hit"
	{
		"weapons/fist_hit_world1.wav"	""
	}

	"sound_rolling_land"
	{
		"player/taunt_launcher_hit.wav"	""
	}
	
	"rage_minions"	// Brings dead players back as minions
	{
		"slot"				"0"			// Ability slot
		"amount"			"n/3 + 1"	// Amount of minions (Can be a formula)
		"limit"				"0"			// Spawns nobody while this many minions are alive on the boss's team. 0 means no limit (Can be a formula)
		"killed"			"false"		// If to only revive the player the boss just killed, where they died. For a kill slot
		"killed within"		"0.0"		// Max time since the last kill with "killed" in other slots. Each kill works once. 0 means no limit
		"sentry"			"false"		// If a dead player spawns at each of the boss's upgraded sentry guns. Uses up the sentry gun and ignores the slot
		"die on boss death"	"true"		// If they die when the boss dies
		"allow bosses"		"false"		// If dead bosses can become minions too
		"rival"				"false"		// If they join the other team
		"move to spawn"		"false"		// If they start in the spawn room. Start at the boss if false
		"low prio"			"false"		// If they can turn into another kind of minion later, even while alive
		"high prio"			"false"		// If they count as real players instead of minions
		"weapons only"		"false"		// If the character is only used for weapons and looks. They don't count as bosses
		"where"				"boss"		// Where they start. Doesn't count with "killed" and "sentry". "look" is where the boss looks. Also "boss", "target", "enemies", "allies", "aimed enemy", "nearest enemy" and "random enemy"
		"where distance"	""			// Max distance of the players from "where". No max range if left blank
		"targets"			""			// Section that chooses the places instead of these settings, see docs/targets.md. With several places, each next one gets the next minion
		
		"character"	// Boss config of the minions
		{
			// Boss Config
		}
		
		// More kinds of minions, one is picked at random for each: "character 2", "character 3"...
		
		"plugin_name"		"ff2r_minion_abilities"
	}

	"special_robot"	// Gives the boss robot sounds
	{
		"giant"	"0"	// If to use giant sound variants (2 for Sentry Buster)
		"vip"	"0"	// Announce their arrival (1 is Engineer, 2 is Spy, 3 is Sentry Buster, 4 is Boss Bot)

		"plugin_name"	"ff2r_minion_abilities"
	}


	"sound_mega_spawn"
	{
	}


	"special_announcer"	// Plays the Mann vs. Machine announcer's lines
	{
		"plugin_name"	"ff2r_minion_abilities"
	}


	"special_bomb_point"	// A bomb that can be carried to the control point
	{
		"minions"	"true"	// If only minions can pick up the bomb

		"plugin_name"	"ff2r_minion_abilities"
	}


	"sound_bomb_spawn"
	{
	}


	"special_minion_master"	// Stuns minions when the boss dies
	{
		"stun on death"	"20.0"	// Time to stun team's minions on death
		"boss refund"	"40.0"	// RAGE refund for killing a boss minion
		"refund by health"	"false"	// If a hurt boss minion gives less refund, by the health and lives it has left

		"plugin_name"	"ff2r_minion_abilities"
	}


	"special_mvm_teleporter"	// Minions spawn at the Engineer minion's teleporter
	{
		"plugin_name"	"ff2r_minion_abilities"
	}

	"special_danmaku_waves"	// Players have to survive timed waves
	{
		"time"				"(15*w)+60"	// Time between waves, w being current wave ("Wave 1/5" = 0)
		"maxwaves"			"5"			// Max number of waves, if over, boss loses
		"resupply"			"true"		// Resupply bosses with danmaku souls on wave end
		"revivewave"		"true"		// If to revive players on wave end
		"revivemarkers"		"true"		// If to spawn revive markers
		"reviveshared"		"n"			// Shared number of revives for all players
		"revivepersonal"	"1"			// Max number of revives per player
		"revivemedic"		"false"		// If revives by a Medic count for these two as well
		
		"plugin_name"	"ff2r_minion_abilities"
	}


	"sound_danmaku_wave"
	{
		"misc/halloween/clock_tick.wav"			"tick"
		"misc/halloween/strongman_bell_01.wav"	"end"
	}


	"sound_danmaku_killed"
	{
		"mvm/mvm_player_died.wav"	"revive"
		"#music/mvm_lost_wave.wav"	"dead"
	}
*/

#include <sourcemod>
#include <sdkhooks>
#include <sdktools>
#include <tf2_stocks>
#include <dhooks>
#include <morecolors>
#include <cfgmap>
#undef REQUIRE_EXTENSIONS
#undef REQUIRE_PLUGIN
#include <ff2r>

#pragma semicolon 1
#pragma newdecls required

#define PLUGIN_VERSION	"Custom"

#define MAXTF2PLAYERS	MAXPLAYERS+1

#include "freak_fortress_2/tf2tools.sp"
#include "freak_fortress_2/boss_config.sp"
#include "freak_fortress_2/formula_parser.sp"
#include "freak_fortress_2/free_spot.sp"
#include "freak_fortress_2/item_tools.sp"
#include "freak_fortress_2/parts.sp"
#include "freak_fortress_2/player_count.sp"
#include "freak_fortress_2/subplugin.sp"
#include "freak_fortress_2/te_particle.sp"
#include "freak_fortress_2/tf2attributes.sp"
#include "freak_fortress_2/tf2utils.sp"
#include "freak_fortress_2/vscript.sp"

native void FF2_SetClientGlow(int client, float add, float set=-1.0);

#include "freak_fortress_2/abilities/danmaku_waves.sp"
#include "freak_fortress_2/abilities/robots.sp"

bool PlayerSuicide[MAXTF2PLAYERS];

int LastKilled[MAXTF2PLAYERS];	// For "rage_minions" with "killed"
float LastKilledPos[MAXTF2PLAYERS][3];
float LastKilledAt[MAXTF2PLAYERS];

int CloneOwner[MAXTF2PLAYERS];
int CloneLastTeam[MAXTF2PLAYERS];
bool CloneIdle[MAXTF2PLAYERS];
bool CloneLowPrio[MAXTF2PLAYERS];
bool CloneRemoveCfg[MAXTF2PLAYERS];
Handle CloneTimer[MAXTF2PLAYERS];

int BossLife[MAXTF2PLAYERS];	// Changes whenever a boss is removed, so old timers can tell

int MarkersLeft[MAXTF2PLAYERS];	// Revive markers this round
bool DiedAsMinion[MAXTF2PLAYERS];	// FF2R forgets that a player is a minion before OnPlayerDeath
int LivesUsed[MAXTF2PLAYERS];
int RespawnBoss[MAXTF2PLAYERS];	// The boss that brings them back, while the round waits for it

DynamicHook SetWinningTeam;

int SwitchedBy[MAXTF2PLAYERS];
int SwitchedFrom[MAXTF2PLAYERS];
Handle SwitchTimer[MAXTF2PLAYERS];

bool Rolls[MAXTF2PLAYERS];
bool RollGround[MAXTF2PLAYERS];

float RollSpeed[MAXTF2PLAYERS];
float RollYaw[MAXTF2PLAYERS];
float RollLook[MAXTF2PLAYERS];
float RollHitAt[MAXTF2PLAYERS][MAXTF2PLAYERS];

public Plugin myinfo =
{
	name		=	"Freak Fortress 2: Overtime - Minion Abilities",
	author		=	"Batfoxkid, Autismobox",
	description	=	"Parts for minions, and for bringing players back",
	version		=	PLUGIN_VERSION,
	url			=	"https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime"
};

public APLRes AskPluginLoad2(Handle myself, bool late, char[] error, int err_max)
{
	TF2U_PluginLoad();
	MarkNativeAsOptional("FF2_SetClientGlow");
	return APLRes_Success;
}

public void OnPluginStart()
{
	LoadTranslations("ff2_rewrite.phrases");
	
	HookEvent("player_death", OnPlayerKilled, EventHookMode_Pre);
	HookEvent("player_upgradedobject", OnObjectUpgraded);
	HookEvent("teamplay_round_win", OnRoundEnd, EventHookMode_PostNoCopy);
	HookEvent("arena_round_start", OnSetupFinished, EventHookMode_PostNoCopy);
	HookEvent("teamplay_setup_finished", OnSetupFinished, EventHookMode_PostNoCopy);
	
	AddCommandListener(OnSuicide, "explode");
	AddCommandListener(OnSuicide, "kill");
	
	HookEvent("player_death", OnPlayerDeath);
	HookEvent("teamplay_round_start", OnRoundStart, EventHookMode_PostNoCopy);

	TF2Tools_PluginStart();
	ItemTools_PluginStart();
	Attrib_PluginStart();
	TF2U_PluginStart();
	VScript_PluginStart();
	Robots_PluginStart();
	DanmakuWaves_PluginStart();

	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			OnClientPutInServer(client);
	}

	Subplugin_PluginStart();
	
	GameData gamedata = new GameData("ff2");
	SetWinningTeam = DynamicHook.FromConf(gamedata, "CTeamplayRules::SetWinningTeam");
	if(!SetWinningTeam)
		LogError("[Gamedata] Could not find CTeamplayRules::SetWinningTeam");
	
	delete gamedata;
}

void FF2R_PluginLoaded()
{
	Subplugin_CreateBosses();
}

public void OnPluginEnd()
{
	DanmakuWaves_PluginEnd();
	
	for(int client = 1; client <= MaxClients; client++)
	{
		if(CloneOwner[client] > 0 && IsClientInGame(client))
			ForcePlayerSuicide(client);
	}
	
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			SwitchBack(client);
	}
}

public void OnMapStart()
{
	Robots_MapStart();
	
	if(SetWinningTeam)
		SetWinningTeam.HookGamerules(Hook_Pre, SetWinningTeamPre);
}

public void OnMapEnd()
{
	Robots_MapEnd();
	
	for(int client = 1; client <= MaxClients; client++)
	{
		SwitchedBy[client] = 0;
		delete SwitchTimer[client];
	}
}

public void OnClientPutInServer(int client)
{
	SDKHook(client, SDKHook_OnTakeDamage, PlayerTakeDamage);
}

public void OnClientDisconnect(int client)
{
	DanmakuWaves_Disconnect(client);
	ForgetClone(client);
	LivesUsed[client] = 0;
	RespawnBoss[client] = 0;
	MarkersLeft[client] = 0;
	SwitchedBy[client] = 0;
	delete SwitchTimer[client];
}

void OnRoundStart(Event event, const char[] name, bool dontBroadcast)
{
	for(int client = 1; client <= MaxClients; client++)
	{
		LivesUsed[client] = 0;
		RespawnBoss[client] = 0;
		MarkersLeft[client] = 0;
	}
}

public void FF2R_OnBossCreated(int client, BossData cfg, bool setup)
{
	DanmakuWaves_BossCreated(client, cfg, setup);
	Robots_BossCreated(client, cfg);
	
	AbilityData ability;

	ability = cfg.GetAbility("special_rolling");
	Rolls[client] = false;
	if(ability.IsMyPlugin())
		StartRolling(client, ability);
}

public void FF2R_OnBossRemoved(int client)
{
	DanmakuWaves_BossRemoved(client);
	Robots_BossRemoved(client);
	
	CloneRemoveCfg[client] = false;
	KillClones(client);
	
	BossLife[client]++;

	for(int target = 1; target <= MaxClients; target++)
	{
		if(RespawnBoss[target] == client)
			RespawnBoss[target] = 0;
		
		if(!IsClientInGame(target))
			continue;

		if(SwitchedBy[target] == client)
			SwitchBack(target);
	}

	Rolls[client] = false;
}

public void FF2R_OnAbility(int client, const char[] ability, AbilityData cfg)
{
	if(!StrContains(ability, "rage_minions", false))
	{
		if(!cfg.GetBool("sentry", false))
			Rage_Minions(client, ability, cfg);
		
		return;
	}
	
	if(!StrContains(ability, "rage_target_boss", false))
	{
		int target = GetOnePlayer(client, cfg);
		if(target)
			Rage_TargetBoss(client, target, ability, cfg);
	}
	else if(!StrContains(ability, "rage_target_player", false))
		Rage_TargetPlayer(client, cfg);
	else if(!StrContains(ability, "rage_switch_team", false))
		Rage_SwitchTeam(client, cfg);
	else if(!StrContains(ability, "rage_revive_boss", false))
		Rage_ReviveBoss(client, cfg);
}

public void OnLibraryAdded(const char[] name)
{
	Subplugin_LibraryAdded(name);
	TF2Tools_LibraryAdded(name);
	Attrib_LibraryAdded(name);
	TF2U_LibraryAdded(name);
	VScript_LibraryAdded(name);
}

public void OnLibraryRemoved(const char[] name)
{
	Subplugin_LibraryRemoved(name);
	TF2Tools_LibraryRemoved(name);
	Attrib_LibraryRemoved(name);
	TF2U_LibraryRemoved(name);
	VScript_LibraryRemoved(name);
}

void OnPlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
	int victim = GetClientOfUserId(event.GetInt("userid"));
	if(victim && !(event.GetInt("death_flags") & TF_DEATHFLAG_DEADRINGER))
	{
		KillClones(victim);
		
		delete CloneTimer[victim];
		CloneTimer[victim] = CreateTimer(0.5, Timer_RemoveCloneStatus, victim);
	}
	
	int client = GetClientOfUserId(event.GetInt("userid"));
	if(client && !(event.GetInt("death_flags") & TF_DEATHFLAG_DEADRINGER))
	{
		SwitchBack(client);
		
		DropReviveMarker(client);
		StartRespawn(client);
	}
}

// Crouching first avoids getting stuck where the other player was crouching
void MoveDucked(int client, const float pos[3])
{
	SetEntProp(client, Prop_Send, "m_bDucked", true);
	SetEntityFlags(client, GetEntityFlags(client) | FL_DUCKING);
	TeleportEntity(client, pos, NULL_VECTOR, view_as<float>({0.0, 0.0, 0.0}));
}

void Rage_TargetBoss(int client, int target, const char[] ability, ConfigData cfg)
{
	if(!cfg.GetBool("allow bosses") && FF2R_GetBossData(target))
		return;
	
	ConfigData character = cfg.GetSection("character");
	if(!character)
	{
		LogError("[Boss] '%s' is missing 'character'", ability);
		return;
	}
	
	FF2R_SetClientMinion(target, cfg.GetBool("minion"));
	FF2R_CreateBoss(target, character, GetClientTeam(client));
}

void Rage_TargetPlayer(int client, ConfigData cfg)
{
	int team = GetClientTeam(client);
	int players[MAXTF2PLAYERS];
	for(int group; group < Group_MAX; group++)
	{
		if(!IsChosen(cfg, group, Group_Target))
			continue;
		
		int count = GetGroup(client, group, cfg, players);
		for(int i; i < count; i++)
		{
			if(!FF2R_GetBossData(players[i]))
				continue;
			
			// One frame later, because this can remove the boss whose abilities are being used
			DataPack pack = new DataPack();
			pack.WriteCell(GetClientUserId(players[i]));
			pack.WriteCell(team);
			RequestFrame(Frame_BecomePlayer, pack);
		}
	}
}

void Frame_BecomePlayer(DataPack pack)
{
	pack.Reset();
	int client = GetClientOfUserId(pack.ReadCell());
	int bossTeam = pack.ReadCell();
	delete pack;
	
	if(!client || !IsClientInGame(client) || !IsPlayerAlive(client) || !FF2R_GetBossData(client) || !HasOtherBoss(client))
		return;
	
	FF2R_CreateBoss(client, null);
	FF2R_SetClientMinion(client, false);
	
	// In boss against boss, an enemy boss is on the right team already
	if(GetClientTeam(client) == bossTeam)
		SetTeamAlive(client, bossTeam == view_as<int>(TFTeam_Red) ? view_as<int>(TFTeam_Blue) : view_as<int>(TFTeam_Red));
	
	// The class the player picked, instead of the boss's
	TFClassType class = view_as<TFClassType>(GetEntProp(client, Prop_Send, "m_iDesiredPlayerClass"));
	if(class != TFClass_Unknown)
		TF2_SetPlayerClass(client, class, _, false);
	
	SetEntityHealth(client, 1);
	TF2Tools_RegeneratePlayer(client);
}

// If the team still has a boss without this one. Otherwise the round would end
bool HasOtherBoss(int client)
{
	int team = GetClientTeam(client);
	for(int target = 1; target <= MaxClients; target++)
	{
		if(target != client && IsClientInGame(target) && IsPlayerAlive(target) && GetClientTeam(target) == team && FF2R_GetBossData(target) && !FF2R_GetClientMinion(target))
			return true;
	}
	return false;
}

// If a boss lets its enemies come back, starts the wait for a player who died
void StartRespawn(int client)
{
	RoundState state = GameRules_GetRoundState();
	if(FF2R_GetBossData(client) || (state != RoundState_RoundRunning && state != RoundState_Stalemate))
		return;
	
	AbilityData cfg;
	int lives, by;
	int team = GetClientTeam(client);
	for(int target = 1; target <= MaxClients; target++)
	{
		if(!IsClientInGame(target) || !IsPlayerAlive(target) || GetClientTeam(target) == team)
			continue;
		
		BossData boss = FF2R_GetBossData(target);
		if(!boss)
			continue;
		
		AbilityData ability = boss.GetAbility("special_respawn");
		if(ability.IsMyPlugin() && ability.GetInt("lives", 2) > lives)
		{
			cfg = ability;
			lives = ability.GetInt("lives", 2);
			by = target;
		}
	}
	
	if(!by || LivesUsed[client] >= lives)
		return;
	
	LivesUsed[client]++;
	RespawnBoss[client] = cfg.GetBool("needs teammate", true) ? 0 : by;
	float delay = cfg.GetFloat("delay", 10.0);
	
	char buffer[PLATFORM_MAX_PATH];
	cfg.GetString("text", buffer, sizeof(buffer), "You will be back in %d seconds. Lives left: %d");
	if(buffer[0])
	{
		ReplaceStringEx(buffer, sizeof(buffer), "%d", "{1}");
		ReplaceStringEx(buffer, sizeof(buffer), "%d", "{2}");
		
		char number[12];
		IntToString(RoundToCeil(delay), number, sizeof(number));
		ReplaceString(buffer, sizeof(buffer), "{1}", number);
		IntToString(lives - LivesUsed[client], number, sizeof(number));
		ReplaceString(buffer, sizeof(buffer), "{2}", number);
		PrintHintText(client, "%s", buffer);
	}
	
	float pos[3];
	GetClientAbsOrigin(client, pos);
	if(cfg.GetString("model", buffer, sizeof(buffer)) && PrecacheModel(buffer))
	{
		int entity = CreateEntityByName("prop_dynamic_override");
		if(entity != -1)
		{
			DispatchKeyValue(entity, "model", buffer);
			DispatchKeyValue(entity, "solid", "0");
			DispatchSpawn(entity);
			TeleportEntity(entity, pos);
			
			FormatEx(buffer, sizeof(buffer), "OnUser1 !self:Kill::%.1f:1", delay);
			SetVariantString(buffer);
			AcceptEntityInput(entity, "AddOutput");
			AcceptEntityInput(entity, "FireUser1");
		}
	}
	
	DataPack pack;
	CreateDataTimer(delay, Timer_Respawn, pack, TIMER_FLAG_NO_MAPCHANGE);
	pack.WriteCell(GetClientUserId(client));
	pack.WriteCell(GetClientUserId(by));
	pack.WriteCell(BossLife[by]);
	pack.WriteCell(team);
	pack.WriteFloatArray(pos, sizeof(pos));
}

Action Timer_Respawn(Handle timer, DataPack pack)
{
	pack.Reset();
	int client = GetClientOfUserId(pack.ReadCell());
	int by = GetClientOfUserId(pack.ReadCell());
	if(client)
		RespawnBoss[client] = 0;
	
	RoundState state = GameRules_GetRoundState();
	if(!client || !by || pack.ReadCell() != BossLife[by] || !IsPlayerAlive(by) || (state != RoundState_RoundRunning && state != RoundState_Stalemate))
		return Plugin_Continue;
	
	// Something else can have brought them back already
	int team = pack.ReadCell();
	if(IsPlayerAlive(client) || GetClientTeam(client) != team || FF2R_GetBossData(client))
		return Plugin_Continue;
	
	AbilityData cfg;
	BossData boss = FF2R_GetBossData(by);
	if(boss)
		cfg = boss.GetAbility("special_respawn");
	
	if(!cfg)
		return Plugin_Continue;
	
	TF2_RespawnPlayer(client);
	if(!IsPlayerAlive(client))
		return Plugin_Continue;
	
	float pos[3];
	switch(cfg.GetInt("place", 2))
	{
		case 0:
		{
			pack.ReadFloatArray(pos, sizeof(pos));
			TeleportEntity(client, pos);
		}
		case 1:
		{
			int players[MAXTF2PLAYERS], count;
			for(int target = 1; target <= MaxClients; target++)
			{
				if(target != client && IsClientInGame(target) && IsPlayerAlive(target) && GetClientTeam(target) == team)
					players[count++] = target;
			}
			
			if(count)
			{
				int target = players[GetURandomInt() % count];
				GetClientAbsOrigin(target, pos);
				if(GetEntityFlags(target) & FL_DUCKING)
					MoveDucked(client, pos);
				else
					TeleportEntity(client, pos);
			}
		}
	}
	
	float uber = cfg.GetFloat("uber", 5.0);
	if(uber > 0.0)
		TF2_AddCondition(client, TFCond_UberchargedCanteen, uber);
	
	FF2R_EmitBossSoundToAll("sound_respawn", by, _, client, _, SNDLEVEL_TRAFFIC);
	return Plugin_Continue;
}

// Keeps the round going while a dead player still comes back
MRESReturn SetWinningTeamPre(DHookParam param)
{
	if(param.Get(2) != WINREASON_OPPONENTS_DEAD)
		return MRES_Ignored;
	
	int winner = param.Get(1);
	for(int client = 1; client <= MaxClients; client++)
	{
		int boss = RespawnBoss[client];
		if(boss && IsClientInGame(client) && GetClientTeam(client) != winner && IsClientInGame(boss) && IsPlayerAlive(boss) && GetClientTeam(boss) == winner)
			return MRES_Supercede;
	}
	
	return MRES_Ignored;
}

void DropReviveMarker(int client)
{
	RoundState state = GameRules_GetRoundState();
	if(FF2R_GetBossData(client) && !DiedAsMinion[client] || (state != RoundState_RoundRunning && state != RoundState_Stalemate))
		return;
	
	int team = GetClientTeam(client);
	for(int target = 1; target <= MaxClients; target++)
	{
		if(target == client || !IsClientInGame(target) || !IsPlayerAlive(target))
			continue;
		
		BossData boss = FF2R_GetBossData(target);
		if(!boss)
			continue;
		
		AbilityData cfg = boss.GetAbility("special_revive_markers");
		if(!cfg.IsMyPlugin() || !(GetClientTeam(target) == team ? cfg.GetBool("allies", false) : cfg.GetBool("enemies", true)))
			continue;
		
		int limit = cfg.GetInt("limit");
		if(limit > 0 && MarkersLeft[client] >= limit)
			continue;
		
		MarkersLeft[client]++;
		int entity = CreateEntityByName("entity_revive_marker");
		if(entity == -1)
			return;

		float pos[3], ang[3];
		GetClientAbsOrigin(client, pos);
		GetClientAbsAngles(client, ang);
		pos[2] += 50.0;
		TeleportEntity(entity, pos, ang);
		SetEntPropEnt(entity, Prop_Send, "m_hOwner", client);
		SetEntProp(entity, Prop_Send, "m_iTeamNum", team);
		SetEntProp(entity, Prop_Send, "m_nBody", GetEntProp(client, Prop_Send, "m_iClass") - 1);
		DispatchSpawn(entity);
		
		static int offset;
		if(!offset)
			offset = FindSendPropInfo("CTFPlayer", "m_nForcedSkin");
		
		SetEntDataEnt2(client, offset + 4, entity);	// m_hReviveMarker
		
		float duration = cfg.GetFloat("duration", 30.0);
		if(duration > 0.0)
			KillAfter(entity, duration);
		
		return;
	}
}

void KillAfter(int entity, float time)
{
	char buffer[64];
	FormatEx(buffer, sizeof(buffer), "OnUser1 !self:Kill::%.1f:1", time);
	SetVariantString(buffer);
	AcceptEntityInput(entity, "AddOutput");
	AcceptEntityInput(entity, "FireUser1");
}

void Rage_SwitchTeam(int client, ConfigData cfg)
{
	if(cfg.GetBool("back", false))
	{
		for(int target = 1; target <= MaxClients; target++)
		{
			if(SwitchedBy[target] == client)
				SwitchBack(target);
		}
		return;
	}
	
	float duration = cfg.GetFloat("duration", 8.0);
	float uber = cfg.GetFloat("uber", 1.0);
	int team = GetClientTeam(client);
	
	int left;
	for(int target = 1; target <= MaxClients; target++)
	{
		if(IsClientInGame(target) && IsPlayerAlive(target) && GetClientTeam(target) != team)
			left++;
	}
	
	int players[MAXTF2PLAYERS];
	for(int group = Group_Target; group < Group_MAX; group++)
	{
		if(group == Group_Allies || !IsChosen(cfg, group, Group_Enemies))
			continue;
		
		int count = GetGroup(client, group, cfg, players);
		for(int i; i < count && left > 1; i++)
		{
			int target = players[i];
			if(FF2R_GetBossData(target) || GetClientTeam(target) == team || TF2_IsPlayerInCondition(target, TFCond_Ubercharged))
				continue;
			
			if(!SwitchedBy[target])
				SwitchedFrom[target] = GetClientTeam(target);
			
			SwitchedBy[target] = client;
			delete SwitchTimer[target];
			if(duration > 0.0)
				SwitchTimer[target] = CreateTimer(duration, Timer_SwitchBack, target);
			
			SetTeamAlive(target, team);
			left--;
			if(uber > 0.0)
				TF2Tools_AddCondition(target, TFCond_Ubercharged, uber);
			
			FF2R_EmitBossSoundToAll("sound_switch_team", client, _, target, _, SNDLEVEL_TRAFFIC);
		}
	}
}

// The game kills players who change teams, unless they are dead already
void SetTeamAlive(int client, int team)
{
	int state = GetEntProp(client, Prop_Send, "m_lifeState");
	SetEntProp(client, Prop_Send, "m_lifeState", 2);
	ChangeClientTeam(client, team);
	SetEntProp(client, Prop_Send, "m_lifeState", state);
}

Action Timer_SwitchBack(Handle timer, int client)
{
	SwitchTimer[client] = null;
	SwitchBack(client);
	return Plugin_Continue;
}

void SwitchBack(int client)
{
	if(!SwitchedBy[client])
		return;
	
	SwitchedBy[client] = 0;
	delete SwitchTimer[client];
	if(GetClientTeam(client) > TFTeam_Spectator && GetClientTeam(client) != SwitchedFrom[client] && !Subplugin_GetBossData(client))
		SetTeamAlive(client, SwitchedFrom[client]);
}

void Rage_ReviveBoss(int client, ConfigData cfg)
{
	int team = GetClientTeam(client);
	int players[MAXTF2PLAYERS], count;
	for(int target = 1; target <= MaxClients; target++)
	{
		if(target != client && IsClientInGame(target) && !IsPlayerAlive(target) && GetClientTeam(target) == team && FF2R_GetBossData(target) && !FF2R_GetClientMinion(target))
			players[count++] = target;
	}
	
	SortIntegers(players, count, Sort_Random);
	
	float pos[3], ang[3];
	GetClientAbsOrigin(client, pos);
	GetClientEyeAngles(client, ang);
	ang[0] = 0.0;
	
	int amount = cfg.GetInt("amount", 1);
	for(int i; i < count && i < amount; i++)
	{
		TF2Tools_RespawnPlayer(players[i]);
		TeleportEntity(players[i], pos, ang, NULL_VECTOR);
		
		DataPack pack;
		CreateDataTimer(0.3, Timer_RevivedHealth, pack, TIMER_FLAG_NO_MAPCHANGE);	// After the boss got their weapons
		pack.WriteCell(GetClientUserId(players[i]));
		pack.WriteFloat(cfg.GetFloat("health", 0.2));
	}
}

Action Timer_RevivedHealth(Handle timer, DataPack pack)
{
	pack.Reset();
	int client = GetClientOfUserId(pack.ReadCell());
	BossData boss = client ? FF2R_GetBossData(client) : null;
	if(boss && IsPlayerAlive(client))
	{
		int health = RoundFloat(boss.MaxHealth * pack.ReadFloat());
		SetEntityHealth(client, health > 1 ? health : 1);
	}
	return Plugin_Continue;
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3])
{
	if(Rolls[client] && IsPlayerAlive(client) && Roll(client, buttons, vel))
		return Plugin_Changed;
	
	return Plugin_Continue;
}

float NormalAngle(float angle)
{
	while(angle > 180.0)
		angle -= 360.0;
	
	while(angle < -180.0)
		angle += 360.0;
	
	return angle;
}

Action PlayerTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[3], float damagePosition[3], int damagecustom)
{
	Action action = Plugin_Continue;

	if(Rolls[victim] && action != Plugin_Handled)
	{
		BossData boss = FF2R_GetBossData(victim);
		AbilityData cfg;
		if(boss)
			cfg = boss.GetAbility("special_rolling");
		
		float most = cfg ? cfg.GetFloat("max damage", 50.0) : 0.0;
		if(most > 0.0 && damage > most)
		{
			damage = most;
			damagetype &= ~DMG_CRIT;
			action = Plugin_Changed;
		}
	}
	return action;
}

void StartRolling(int client, ConfigData cfg)
{
	Rolls[client] = true;
	RollSpeed[client] = GetRandomFloat(cfg.GetFloat("minimum speed", 440.0), cfg.GetFloat("maximum speed", 600.0));
	RollGround[client] = true;
	
	float ang[3];
	GetClientEyeAngles(client, ang);
	RollYaw[client] = ang[1];
	RollLook[client] = ang[1];
	
	for(int target = 1; target <= MaxClients; target++)
	{
		RollHitAt[client][target] = 0.0;
	}
}

// Turns the keys into a roll. Swimming works as usual
bool Roll(int client, int &buttons, float vel[3])
{
	BossData boss = FF2R_GetBossData(client);
	AbilityData cfg;
	if(boss)
		cfg = boss.GetAbility("special_rolling");
	
	if(!cfg || GetEntProp(client, Prop_Send, "m_nWaterLevel") > 1 || GetEntityMoveType(client) != MOVETYPE_WALK)
		return false;
	
	// The keys turn it, and so does the mouse
	float most = cfg.GetFloat("turn", 120.0) * GetTickInterval();
	float ang[3];
	GetClientEyeAngles(client, ang);
	float turn = NormalAngle(ang[1] - RollLook[client]);
	RollLook[client] = ang[1];
	if(buttons & IN_MOVELEFT)
		turn += most;
	
	if(buttons & IN_MOVERIGHT)
		turn -= most;
	
	if(turn > most)
		turn = most;
	
	if(turn < -most)
		turn = -most;
	
	RollYaw[client] = NormalAngle(RollYaw[client] + turn);
	
	bool ground = (GetEntityFlags(client) & FL_ONGROUND) != 0;
	if(ground && !RollGround[client])
		FF2R_EmitBossSoundToAll("sound_rolling_land", client, _, client, _, SNDLEVEL_TRAFFIC);
	
	RollGround[client] = ground;
	
	float speed = ground ? RollSpeed[client] : RollSpeed[client] * 0.5;
	float push[3], now[3];
	ang[0] = 0.0;
	ang[1] = RollYaw[client];
	ang[2] = 0.0;
	GetAngleVectors(ang, push, NULL_VECTOR, NULL_VECTOR);
	ScaleVector(push, speed);
	GetEntPropVector(client, Prop_Data, "m_vecVelocity", now);
	push[2] = now[2];
	TeleportEntity(client, NULL_VECTOR, NULL_VECTOR, push);
	
	RollOver(client, cfg, speed);
	
	buttons = 0;
	vel[0] = 0.0;
	vel[1] = 0.0;
	return true;
}

void RollOver(int client, ConfigData cfg, float speed)
{
	float pos[3], other[3];
	GetClientAbsOrigin(client, pos);
	float reach = cfg.GetFloat("reach", 70.0);
	float height = cfg.GetFloat("height", 103.0);
	float time = GetGameTime();
	int team = GetClientTeam(client);
	
	for(int target = 1; target <= MaxClients; target++)
	{
		if(!IsClientInGame(target) || !IsPlayerAlive(target) || GetClientTeam(target) == team || time < RollHitAt[client][target])
			continue;
		
		GetClientAbsOrigin(target, other);
		if(!RollReaches(pos, other, reach, height))
			continue;
		
		RollHitAt[client][target] = time + cfg.GetFloat("interval", 12.0);
		
		float vec[3];
		SubtractVectors(other, pos, vec);
		NormalizeVector(vec, vec);
		ScaleVector(vec, speed * cfg.GetFloat("push", 3.0));
		if(vec[2] < 300.0)
			vec[2] = 300.0;
		
		TeleportEntity(target, NULL_VECTOR, NULL_VECTOR, vec);
		
		char particle[64];
		if(cfg.GetString("particle", particle, sizeof(particle)))
			AttachParticle(target, particle, 1.0, 41.5);
		
		FF2R_EmitBossSoundToAll("sound_rolling_hit", client, _, target, _, SNDLEVEL_TRAFFIC);
		SDKHooks_TakeDamage(target, client, client, cfg.GetFloat("damage", 40.0), DMG_GENERIC|DMG_PREVENT_PHYSICS_FORCE);
	}
	
	if(!cfg.GetBool("buildings", true))
		return;
	
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "obj_*")) != -1)
	{
		if(!HasEntProp(entity, Prop_Send, "m_bPlacing") || GetEntProp(entity, Prop_Send, "m_bPlacing") || GetEntProp(entity, Prop_Send, "m_iTeamNum") == team)
			continue;
		
		GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", other);
		if(RollReaches(pos, other, reach, height))
			SDKHooks_TakeDamage(entity, client, client, 9999.0, DMG_GENERIC);
	}
}

// If the feet or the head of something are in the box around who rolls
bool RollReaches(const float pos[3], const float other[3], float reach, float height)
{
	return FloatAbs(pos[0] - other[0]) <= reach && FloatAbs(pos[1] - other[1]) <= reach && other[2] + 63.0 >= pos[2] - 20.0 && other[2] <= pos[2] + height;
}

void ForgetClone(int client)
{
	CloneOwner[client] = 0;
	CloneIdle[client] = false;
	CloneLowPrio[client] = false;
	delete CloneTimer[client];
}

void KillClones(int client)
{
	for(int target = 1; target <= MaxClients; target++)
	{
		if(CloneOwner[target] == client)
			ForcePlayerSuicide(target);
	}
}

void OnSetupFinished(Event event, const char[] name, bool dontBroadcast)
{
	for(int client = 1; client <= MaxClients; client++)
	{
		PlayerSuicide[client] = false;
	}
}

void OnRoundEnd(Event event, const char[] name, bool dontBroadcast)
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client))
			ForgetClone(client);
	}
}

// Who kills themselves is the last to be brought back
Action OnSuicide(int client, const char[] command, int argc)
{
	PlayerSuicide[client] = true;
	return Plugin_Continue;
}

public void FF2R_OnBossEquipped(int client, bool weapons)
{
	Robots_BossEquipped(client, FF2R_GetBossData(client), weapons);
	
	if(weapons && CloneRemoveCfg[client])
		RequestFrame(RemoveCloneCfg, GetClientUserId(client));
}

// Minions are hard to hurt until they move, or for 20 seconds at most
public void OnPlayerRunCmdPost(int client, int buttons, int impulse, const float vel[3], const float angles[3])
{
	DanmakuWaves_RunCmdPost(client, buttons, vel);
	
	if(CloneIdle[client] && (buttons || vel[0] || vel[1] || vel[2]) && !TF2_IsPlayerInCondition(client, TFCond_HalloweenKartNoTurn))
	{
		TF2Tools_RemoveCondition(client, TFCond_DisguisedAsDispenser);
		TF2Tools_RemoveCondition(client, TFCond_UberchargedOnTakeDamage);
		TF2Tools_RemoveCondition(client, TFCond_MegaHeal);
	}
}

public void OnEntityCreated(int entity, const char[] classname)
{
	Robots_EntityCreated(entity, classname);
}

public void TF2_OnConditionRemoved(int client, TFCond cond)
{
	Robots_ConditionRemoved(client, cond);
	DanmakuWaves_ConditionRemoved(client, cond);
	
	if(cond == TFCond_DisguisedAsDispenser)
		CloneIdle[client] = false;
}

// Before the kill slots are used
Action OnPlayerKilled(Event event, const char[] name, bool dontBroadcast)
{
	int victim = GetClientOfUserId(event.GetInt("userid"));
	int attacker = GetClientOfUserId(event.GetInt("attacker"));
	if(victim)
		DiedAsMinion[victim] = FF2R_GetClientMinion(victim) != 0;
	
	if(victim && attacker && !(event.GetInt("death_flags") & TF_DEATHFLAG_DEADRINGER))
	{
		LastKilled[attacker] = event.GetInt("userid");
		GetClientAbsOrigin(victim, LastKilledPos[attacker]);
		LastKilledAt[attacker] = GetGameTime();
	}
	return Plugin_Continue;
}

void RemoveCloneCfg(int userid)
{
	int client = GetClientOfUserId(userid);
	if(CloneRemoveCfg[client])
	{
		FF2R_SetBossData(client, null, true);
		SetEntProp(client, Prop_Send, "m_bForcedSkin", false);
		SetEntProp(client, Prop_Send, "m_nForcedSkin", 0);
		SetEntProp(client, Prop_Send, "m_iPlayerSkinOverride", 0);
		Attrib_Remove(client, "major move speed bonus", 442);
		Attrib_Remove(client, "max health additive bonus", 26);
		Attrib_Remove(client, "healing received penalty", 734);
		Attrib_Remove(client, "reduced_healing_from_medics", 740);
	}
}

Action Timer_RemoveCloneStatus(Handle timer, int client)
{
	// First, because changing teams can kill the player, which deletes the timer that is set here
	CloneTimer[client] = null;
	
	if(CloneOwner[client])
	{
		CloneOwner[client] = 0;
		FF2R_CreateBoss(client, null);
		ChangeClientTeam(client, CloneLastTeam[client]);
	}
	
	CloneIdle[client] = false;
	CloneLowPrio[client] = false;
	return Plugin_Continue;
}

void Rage_Minions(int client, const char[] ability, ConfigData cfg)
{
	int team1 = GetClientTeam(client);
	int amount = RoundToCeil(GetFormula(cfg, "amount", client, 1.0));
	
	int limit = RoundToCeil(GetFormula(cfg, "limit", client));
	if(limit > 0)
	{
		int minions;
		for(int target = 1; target <= MaxClients; target++)
		{
			if(IsClientInGame(target) && IsPlayerAlive(target) && GetClientTeam(target) == team1 && FF2R_GetClientMinion(target))
				minions++;
		}
		
		if(minions >= limit)
			return;
	}
	
	if(amount > 0)
	{
		float pos[3];
		GetEntPropVector(client, Prop_Send, "m_vecOrigin", pos);
		
		int owner = cfg.GetBool("die on boss death", true) ? client : -1;
		bool allowBosses = cfg.GetBool("allow bosses", false);
		bool lowPrio = cfg.GetBool("low prio", false);

		ConfigData minion = cfg.GetSection("character");
		
		if(cfg.GetBool("killed", false))
		{
			int target = GetClientOfUserId(LastKilled[client]);
			if(!target || (FF2R_GetBossData(target) && !CloneLowPrio[target] && !allowBosses))
				return;
			
			float within = cfg.GetFloat("killed within");
			if(within > 0.0)
			{
				if(GetGameTime() > LastKilledAt[client] + within)
					return;
				
				LastKilled[client] = 0;
			}
			
			// The game is still busy with their death
			DataPack pack;
			CreateDataTimer(0.1, Timer_CloneKilled, pack, TIMER_FLAG_NO_MAPCHANGE);
			pack.WriteCell(GetClientUserId(client));
			pack.WriteCell(GetClientUserId(target));
			pack.WriteFloatArray(LastKilledPos[client], sizeof(LastKilledPos[]));
			pack.WriteString(ability);
			return;
		}
		
		int victims;
		int[][] victim = new int[MaxClients - 1][2];
		for(int target = 1; target <= MaxClients; target++)
		{
			if(client == target || !IsClientInGame(target))
				continue;
			
			if(CloneLowPrio[target])
			{
				// Don't resummon low prio
				if(lowPrio)
					continue;
			}

			if(FF2R_GetBossData(target))
			{
				// Don't summon bosses (unless low prio)
				if(!CloneLowPrio[target] && !allowBosses)
					continue;
			}
			
			int team2 = GetClientTeam(target);

			// +4 for the same team
			int points = (team1 == team2) ? 4 : 0;

			if(IsPlayerAlive(target) && FF2R_GetClientMinion(target) != 2)
			{
				// Don't steal alive players
				if(team1 != team2)
					continue;
			}
			else
			{
				// Don't summon dead spectators
				if(team2 <= TFTeam_Spectator)
					continue;
				
				// +2 for being dead already
				points += 2;
			}

			if(!PlayerSuicide[target])
			{
				// +1 for being a good person
				points++;
			}

			victim[victims][0] = target;
			victim[victims][1] = points;
			victims++;
		}
		
		if(victims)
		{
			if(victims > amount)
			{
				SortCustom2D(victim, victims, CloneSorting);
				victims = amount;
			}
			
			ArrayList places = GetPlaces(client, cfg);
			if(!places || places.Length)
				SpawnCloneList(victim, victims, minion, owner, team1, pos, cfg, places);
			
			delete places;
		}
	}
}

int CloneSorting(int[] elem1, int[] elem2, const int[][] array, Handle hndl)
{
	if(elem1[1] > elem2[1])
		return -1;
	
	if(elem1[1] < elem2[1])
		return 1;
	
	return 0;
}

Action Timer_CloneKilled(Handle timer, DataPack pack)
{
	pack.Reset();
	int client = GetClientOfUserId(pack.ReadCell());
	int target = GetClientOfUserId(pack.ReadCell());
	RoundState state = GameRules_GetRoundState();
	if(!client || !target || !IsPlayerAlive(client) || IsPlayerAlive(target) || GetClientTeam(target) <= TFTeam_Spectator || (state != RoundState_RoundRunning && state != RoundState_Stalemate))
		return Plugin_Continue;
	
	float pos[3];
	pack.ReadFloatArray(pos, sizeof(pos));
	char ability[64];
	pack.ReadString(ability, sizeof(ability));
	
	BossData boss = FF2R_GetBossData(client);
	AbilityData cfg;
	if(boss)
		cfg = boss.GetAbility(ability);
	
	if(!cfg)
		return Plugin_Continue;
	
	int victim[1][2];
	victim[0][0] = target;
	SpawnCloneList(victim, 1, cfg.GetSection("character"), cfg.GetBool("die on boss death", true) ? client : -1, GetClientTeam(client), pos, cfg);
	return Plugin_Continue;
}

void OnObjectUpgraded(Event event, const char[] name, bool dontBroadcast)
{
	int entity = event.GetInt("index");
	if(entity <= MaxClients || !IsValidEntity(entity))
		return;
	
	char classname[64];
	if(!GetEntityClassname(entity, classname, sizeof(classname)) || !StrEqual(classname, "obj_sentrygun"))
		return;
	
	int client = GetEntPropEnt(entity, Prop_Send, "m_hBuilder");
	if(client < 1 || client > MaxClients)
		return;
	
	BossData boss = FF2R_GetBossData(client);
	if(!boss)
		return;
	
	StringMapSnapshot snap = boss.Snapshot();
	int entries = snap.Length;
	for(int i; i < entries; i++)
	{
		char key[64];
		snap.GetKey(i, key, sizeof(key));
		if(StrContains(key, "rage_minions", false))
			continue;
		
		AbilityData cfg = boss.GetAbility(key);
		if(!cfg.IsMyPlugin() || !cfg.GetBool("sentry", false))
			continue;
		
		// Waits until somebody is dead
		DataPack pack;
		CreateDataTimer(0.2, Timer_CloneSentry, pack, TIMER_FLAG_NO_MAPCHANGE|TIMER_REPEAT);
		pack.WriteCell(GetClientUserId(client));
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteString(key);
		break;
	}
	delete snap;
}

Action Timer_CloneSentry(Handle timer, DataPack pack)
{
	pack.Reset();
	int client = GetClientOfUserId(pack.ReadCell());
	int entity = EntRefToEntIndex(pack.ReadCell());
	RoundState state = GameRules_GetRoundState();
	if(!client || !IsPlayerAlive(client) || entity == INVALID_ENT_REFERENCE || (state != RoundState_RoundRunning && state != RoundState_Stalemate))
		return Plugin_Stop;
	
	char ability[64];
	pack.ReadString(ability, sizeof(ability));
	
	BossData boss = FF2R_GetBossData(client);
	AbilityData cfg;
	if(boss)
		cfg = boss.GetAbility(ability);
	
	if(!cfg || GetEntPropEnt(entity, Prop_Send, "m_hBuilder") != client)
		return Plugin_Stop;
	
	if(GetEntProp(entity, Prop_Send, "m_bCarried") || GetEntProp(entity, Prop_Send, "m_bPlacing"))
		return Plugin_Continue;
	
	bool allowBosses = cfg.GetBool("allow bosses", false);
	int count;
	int[] targets = new int[MaxClients];
	for(int target = 1; target <= MaxClients; target++)
	{
		if(target != client && IsClientInGame(target) && !IsPlayerAlive(target) && GetClientTeam(target) > TFTeam_Spectator && (allowBosses || CloneLowPrio[target] || !FF2R_GetBossData(target)))
			targets[count++] = target;
	}
	
	if(!count)
		return Plugin_Continue;
	
	float pos[3];
	GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", pos);
	RemoveEntity(entity);
	
	int victim[1][2];
	victim[0][0] = targets[GetURandomInt() % count];
	SpawnCloneList(victim, 1, cfg.GetSection("character"), cfg.GetBool("die on boss death", true) ? client : -1, GetClientTeam(client), pos, cfg);
	return Plugin_Stop;
}

void SpawnCloneList(int[][] clients, int amount, ConfigData cfg, int owner, int team, const float pos[3], ConfigData ability, ArrayList places = null)
{
	bool rivalTeam = ability.GetBool("rival", false);
	bool teleToSpawn = ability.GetBool("move to spawn", false);
	bool lowPrio = ability.GetBool("low prio", false);
	bool highPrio = ability.GetBool("high prio", false);
	bool weaponsOnly = (cfg && ability.GetBool("weapons only", false));
	
	int kinds = 1;
	if(cfg)
	{
		char key[24];
		FormatEx(key, sizeof(key), "character %d", kinds + 1);
		while(ability.GetSection(key))
		{
			kinds++;
			FormatEx(key, sizeof(key), "character %d", kinds + 1);
		}
	}
	
	if(rivalTeam)
		team = (team == 2) ? 3 : 2;
	
	float vel[3];
	for(int i; i < amount; i++)
	{
		int client = clients[i][0];
		
		if(!CloneOwner[client])
			CloneLastTeam[client] = GetClientTeam(client);
		
		CloneLowPrio[client] = lowPrio;
		CloneRemoveCfg[client] = weaponsOnly;
		delete CloneTimer[client];
		
		if(cfg)
		{
			int kind = kinds > 1 ? GetRandomInt(1, kinds) : 1;
			if(kind == 1)
			{
				FF2R_CreateBoss(client, cfg, team);
			}
			else
			{
				char key[24];
				FormatEx(key, sizeof(key), "character %d", kind);
				FF2R_CreateBoss(client, ability.GetSection(key), team);
			}
		}
		else
		{
			ChangeClientTeam(client, team);
		}

		FF2R_SetClientMinion(client, highPrio ? 0 : 1);
		
		CloneOwner[client] = owner;
		
		vel[0] = GetRandomFloat(-500.0, 500.0);
		vel[1] = GetRandomFloat(-500.0, 500.0);
		vel[2] = GetRandomFloat(300.0, 500.0);
		
		TF2Tools_RespawnPlayer(client);
		SetEntProp(client, Prop_Send, "m_bDucked", true);
		SetEntityFlags(client, GetEntityFlags(client) | FL_DUCKING);

		if(!teleToSpawn)
		{
			float spot[3];
			if(places)
			{
				Spot place;
				places.GetArray(i % places.Length, place);
				FindFreeSpotOrSame(client, place.Pos, spot);
			}
			else
			{
				FindFreeSpotOrSame(client, pos, spot);
			}
			TeleportEntity(client, spot, _, vel);
		}
		
		// Lessen the strength cap between active and AFK players
		if(TF2Tools_Loaded())
		{
			CloneIdle[client] = true;
			TF2Tools_AddCondition(client, TFCond_HalloweenKartNoTurn, 2.0);
			TF2Tools_AddCondition(client, TFCond_DisguisedAsDispenser, 20.0);
			TF2Tools_AddCondition(client, TFCond_UberchargedOnTakeDamage, 20.0);
			TF2Tools_AddCondition(client, TFCond_MegaHeal, 15.0);
		}
		
		if(owner > 0)
			SDKHook(client, SDKHook_OnTakeDamage, CloneTakeDamage);

		ClientCommand(client, "playgamesound ui/system_message_alert.wav");
	}
}

Action CloneTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[3], float damagePosition[3], int damagecustom)
{
	if(CloneIdle[victim])
	{
		if(attacker > MaxClients && damage > 10.0)
		{
			if(CloneOwner[victim] > 0)
			{
				static const float vel[] = {90.0, 0.0, 0.0};
				
				float pos[3], spot[3];
				GetEntPropVector(CloneOwner[victim], Prop_Send, "m_vecOrigin", pos);
				FindFreeSpotOrSame(victim, pos, spot);
				TeleportEntity(victim, spot, _, vel);
				return Plugin_Handled;
			}
		}
	}
	else
	{
		SDKUnhook(victim, SDKHook_OnTakeDamage, CloneTakeDamage);
	}
	return Plugin_Continue;
}
