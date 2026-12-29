/*
	"special_danmaku_waves": players have to survive timed waves, and can come back after each

	Goes in a plugin that has formula_parser.sp and player_count.sp

	void DanmakuWaves_PluginStart()
	void DanmakuWaves_PluginEnd()
	void DanmakuWaves_BossCreated(int client, BossData boss, bool setup)
	void DanmakuWaves_BossRemoved(int client)
	void DanmakuWaves_Disconnect(int client)
	void DanmakuWaves_RunCmdPost(int client, int buttons, const float vel[3])
	void DanmakuWaves_ConditionRemoved(int client, TFCond cond)

	"special_danmaku_soul" is in another plugin and hears of the waves in two ways:
	- the setting "__wave" of "special_danmaku_waves" is the number of the wave
	- the forward void FF2R_OnDanmakuResupply(int client) means that a boss gets its weapons again
*/

#pragma semicolon 1
#pragma newdecls required

#define WAVE_RESUPPLY		(1 << 0)
#define WAVE_REVIVEWAVE		(1 << 1)
#define WAVE_REVIVEMARKER	(1 << 2)
#define WAVE_REVIVEMEDIC	(1 << 3)

static GlobalForward ResupplyForward;
static ConVar CvarTeutons;
static Handle SyncHudWave;

static char WaveTime[64];
static int CurrentWave;
static int WaveMax;
static int WaveFlags;
static int WaveRevives;
static int WaveTeam;
static int WaveSoundTarget;
static int PlayerRevives[MAXTF2PLAYERS];
static bool RespawnIdle[MAXTF2PLAYERS];
static int WaveTimerRef = -1;
static Handle WaveTimer;

void DanmakuWaves_PluginStart()
{
	ResupplyForward = new GlobalForward("FF2R_OnDanmakuResupply", ET_Ignore, Param_Cell);
	CvarTeutons = FindConVar("ff2_game_teutons");
	SyncHudWave = CreateHudSynchronizer();

	HookEvent("player_death", OnWaveDeath, EventHookMode_Pre);
	HookEvent("revive_player_complete", OnRevivePlayer, EventHookMode_Post);
	HookEvent("teamplay_round_start", OnWaveRoundSetup, EventHookMode_Post);
	HookEvent("teamplay_round_win", OnWaveRoundEnd, EventHookMode_Post);

	AddCommandListener(OnWaveSuicide, "explode");
	AddCommandListener(OnWaveSuicide, "kill");
	AddCommandListener(OnWaveSuicide, "spectate");
	AddCommandListener(OnWaveSuicide, "jointeam");
	AddCommandListener(OnWaveSuicide, "autoteam");
}

void DanmakuWaves_PluginEnd()
{
	if(WaveTimerRef != -1 && IsValidEntity(WaveTimerRef))
		AcceptEntityInput(WaveTimerRef, "Kill");
}

void DanmakuWaves_BossCreated(int client, BossData boss, bool setup)
{
	if(!setup && WaveTimerRef == -1 && !WaveRevives)
	{
		AbilityData ability = boss.GetAbility("special_danmaku_waves");
		if(ability.IsMyPlugin())
		{
			WaveFlags = 0;
			WaveSoundTarget = client;
			WaveTeam = GetClientTeam(client) == TFTeam_Red ? TFTeam_Blue : TFTeam_Red;

			ability.GetString("time", WaveTime, sizeof(WaveTime));
			if(WaveTime[0])
			{
				WaveMax = RoundFloat(GetWaveFormula(ability, "maxwaves", 10.0, client));
				SetWave(0);

				delete WaveTimer;
				WaveTimer = CreateTimer(1.0, ShowWaveCount, _, TIMER_REPEAT);
				TriggerTimer(WaveTimer);

				float time = ParseExpr(WaveTime, Formula_Wave);

				int entity = -1;
				while((entity = FindEntityByClassname(entity, "team_round_timer")) != -1)
				{
					SetVariantInt(0);
					AcceptEntityInput(entity, "ShowInHUD");
				}

				while((entity = FindEntityByClassname(entity, "game_round_win")) != -1)
				{
					RemoveEntity(entity);
				}

				CreateRoundTimer(time);
			}

			if(ability.GetBool("resupply", true))
				WaveFlags |= WAVE_RESUPPLY;

			if(ability.GetBool("revivewave", true))
				WaveFlags |= WAVE_REVIVEWAVE;

			if(ability.GetBool("revivemarkers", true))
				WaveFlags |= WAVE_REVIVEMARKER;

			if(ability.GetBool("revivemedic", false))
				WaveFlags |= WAVE_REVIVEMEDIC;
			
			WaveRevives = RoundToFloor(GetWaveFormula(ability, "reviveshared", 0.0, client));
			int player = RoundFloat(GetWaveFormula(ability, "revivepersonal", 0.0, client));

			for(int target = 1; target <= MaxClients; target++)
			{
				if(client != target && IsClientInGame(target) && IsPlayerAlive(target) && !FF2R_GetBossData(target))
					PlayerRevives[target] = player;
			}
		}
	}
}

void DanmakuWaves_BossRemoved(int client)
{
	if(WaveSoundTarget == client)
		WaveSoundTarget = 0;
}

void DanmakuWaves_Disconnect(int client)
{
	RespawnIdle[client] = false;

	if(WaveFlags & WAVE_REVIVEMARKER)
		RemoveReviveMarker(client);
}

void DanmakuWaves_RunCmdPost(int client, int buttons, const float vel[3])
{
	if(RespawnIdle[client] && (buttons || vel[0] || vel[1] || vel[2]))
	{
		TF2Tools_RemoveCondition(client, TFCond_DisguisedAsDispenser);
		TF2Tools_RemoveCondition(client, TFCond_UberchargedOnTakeDamage);
		TF2Tools_RemoveCondition(client, TFCond_MegaHeal);
	}
}

void DanmakuWaves_ConditionRemoved(int client, TFCond cond)
{
	if(cond == TFCond_DisguisedAsDispenser)
		RespawnIdle[client] = false;
}

static void SetWave(int wave)
{
	CurrentWave = wave;
	
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsClientInGame(client))
			continue;
		
		BossData boss = FF2R_GetBossData(client);
		AbilityData ability;
		if(boss && (ability = boss.GetAbility("special_danmaku_waves")) && ability.IsMyPlugin())
			ability.SetInt("__wave", wave);
	}
}

// No kill binds during wave revives
static Action OnWaveSuicide(int client, const char[] command, int args)
{
	if(client && IsClientInGame(client) && IsPlayerAlive(client) && GetClientTeam(client) == WaveTeam && WaveRevives > 0)
		return Plugin_Handled;

	return Plugin_Continue;
}

static void OnWaveRoundSetup(Event event, const char[] name, bool dontBroadcast)
{
	WaveTimerRef = -1;
	delete WaveTimer;
	WaveRevives = 0;
	WaveFlags = 0;
	
	for(int client = 1; client <= MaxClients; client++)
	{
		PlayerRevives[client] = 0;
	}
}

static void OnWaveRoundEnd(Event event, const char[] name, bool dontBroadcast)
{
	if(WaveTimerRef != -1 && IsValidEntity(WaveTimerRef))
		AcceptEntityInput(WaveTimerRef, "Pause");

	delete WaveTimer;
}

static Action OnWaveDeath(Event event, const char[] name, bool dontBroadcast)
{
	int victim = GetClientOfUserId(event.GetInt("userid"));
	if(!victim || (event.GetInt("death_flags") & TF_DEATHFLAG_DEADRINGER))
		return Plugin_Continue;
	
	if(WaveFlags & WAVE_REVIVEMARKER)
	{
		if(GetClientTeam(victim) == WaveTeam && !FF2R_GetBossData(victim) && FF2R_GetClientMinion(victim) != 2)
		{
			if(WaveRevives > 0 || PlayerRevives[victim] > 0)
			{
				int entity = CreateEntityByName("entity_revive_marker");
				if(entity != -1)
				{
					float pos[3], ang[3];
					GetClientAbsOrigin(victim, pos);
					GetClientAbsAngles(victim, ang);
					pos[2] += 50.0;
					
					TeleportEntity(entity, pos, ang);
					SetEntPropEnt(entity, Prop_Send, "m_hOwner", victim);
					SetEntProp(entity, Prop_Send, "m_iTeamNum", WaveTeam);
					SetEntProp(entity, Prop_Send, "m_nBody", GetEntProp(victim, Prop_Send, "m_iClass") - 1); 
					DispatchSpawn(entity);

					if(!CvarTeutons || !CvarTeutons.BoolValue)
					{
						static int offset;
						if(!offset)
							offset = FindSendPropInfo("CTFPlayer", "m_nForcedSkin");
						
						SetEntDataEnt2(victim, offset + 4, entity);	// m_hReviveMarker
					}
				}

				if(WaveSoundTarget)
					FF2R_EmitBossSoundToClient(victim, "sound_danmaku_killed", WaveSoundTarget, "revive", .volume = 1.0);
			}
			else if(WaveSoundTarget)
			{
				FF2R_EmitBossSoundToClient(victim, "sound_danmaku_killed", WaveSoundTarget, "dead", .volume = 1.0);
			}
		}
	}
	
	return Plugin_Continue;
}

static void OnRevivePlayer(Event event, const char[] name, bool dontBroadcast)
{
	if(!(WaveFlags & WAVE_REVIVEMEDIC))
		return;

	int client = event.GetInt("entindex");
	if(client < 1 || client > MaxClients)
		return;

	int entity = GetPlayerWeaponSlot(client, TFWeaponSlot_Secondary);
	if(entity != -1 && HasEntProp(entity, Prop_Send, "m_hHealingTarget"))
	{
		int target = GetEntPropEnt(entity, Prop_Send, "m_hHealingTarget");
		if(target > MaxClients && HasEntProp(target, Prop_Send, "m_hOwner"))
		{
			target = GetEntPropEnt(target, Prop_Send, "m_hOwner");
			if(target > 0 && target <= MaxClients)
			{
				RevivePlayer(target, false);
			}
		}
	}
}

static void CreateRoundTimer(float time)
{
	if(WaveTimerRef != -1 && IsValidEntity(WaveTimerRef))
		RemoveEntity(WaveTimerRef);
	
	int entity = CreateEntityByName("team_round_timer");
	if(entity != -1)
	{
		DispatchKeyValueFloat(entity, "timer_length", time);
		DispatchKeyValueFloat(entity, "max_length", time);
		DispatchKeyValueInt(entity, "start_paused", false);
		DispatchKeyValueInt(entity, "auto_countdown", false);

		DispatchSpawn(entity);

		SetVariantInt(1);
		AcceptEntityInput(entity, "ShowInHUD");
		AcceptEntityInput(entity, "Resume");

		HookSingleEntityOutput(entity, "On5SecRemain", WaveTimerTick);
		HookSingleEntityOutput(entity, "On4SecRemain", WaveTimerTick);
		HookSingleEntityOutput(entity, "On3SecRemain", WaveTimerTick);
		HookSingleEntityOutput(entity, "On2SecRemain", WaveTimerTick);
		HookSingleEntityOutput(entity, "On1SecRemain", WaveTimerTick);
		HookSingleEntityOutput(entity, "OnFinished", WaveTimerFinish);
		
		WaveTimerRef = EntIndexToEntRef(entity);
	}
}

static void WaveTimerTick(const char[] output, int caller, int activator, float delay)
{
	if(WaveSoundTarget)
		FF2R_EmitBossSoundToAll("sound_danmaku_wave", WaveSoundTarget, "tick", .volume = 1.0);
}

static void WaveTimerFinish(const char[] output, int caller, int activator, float delay)
{
	if(WaveSoundTarget)
		FF2R_EmitBossSoundToAll("sound_danmaku_wave", WaveSoundTarget, "end", .volume = 1.0);
	
	SetWave(CurrentWave + 1);
	if(CurrentWave < WaveMax)
	{
		if(WaveTimer)
			TriggerTimer(WaveTimer, true);
		
		CreateRoundTimer(ParseExpr(WaveTime, Formula_Wave));

		bool revives = WaveRevives > 0;
		
		int count, alive;
		int[][] dead = new int[MaxClients][3];
		for(int client = 1; client <= MaxClients; client++)
		{
			if(IsClientInGame(client))
			{
				BossData boss = FF2R_GetBossData(client);

				if(WaveFlags & WAVE_RESUPPLY)
				{
					if(boss)
					{
						Call_StartForward(ResupplyForward);
						Call_PushCell(client);
						Call_Finish();
					}
					else
					{
						for(int i = 1; i < 4; i++)
						{
							GivePlayerAmmo(client, 999, i, true);
						}

						TF2Tools_AddCondition(client, TFCond_HalloweenQuickHeal, 3.0);
					}
				}
				
				if(WaveFlags & WAVE_REVIVEWAVE)
				{
					int team = GetClientTeam(client);
					if(team == WaveTeam)
					{
						if(IsPlayerAlive(client) && FF2R_GetClientMinion(client) != 2)
						{
							alive = client;
						}
						else if(!boss)
						{
							dead[count][0] = client;
							dead[count][1] = FF2R_GetClientScore(client);
							dead[count][2] = alive;

							if(IsPlayerAlive(client))
							{
								dead[count][2] = client;
							}
							else if(IsClientObserver(client))
							{
								int observing = GetEntPropEnt(client, Prop_Send, "m_hObserverTarget");
								if(observing > 0 && observing <= MaxClients)
								{
									if(IsPlayerAlive(observing) && GetClientTeam(observing) == team && FF2R_GetClientMinion(observing) != 2)
										dead[count][2] = observing;
								}
							}

							count++;
						}
					}
				}
			}
		}

		if(count)
		{
			SortCustom2D(dead, count, Sort_HighRight);

			int entity = -1;
			while((entity = FindEntityByClassname(entity, "entity_revive_marker")) != -1)
			{
				RemoveEntity(entity);
			}

			for(int i; i < count; i++)
			{
				int client = dead[i][0];

				if(WaveRevives > 0 || PlayerRevives[client] > 0)
				{
					if(IsPlayerAlive(client))
						ForcePlayerSuicide(client);
					
					TF2Tools_RespawnPlayer(client);

					RevivePlayer(client, true, !revives);

					int target = dead[i][2];
					if(!target)
						target = alive;
					
					if(target)
					{
						float pos[3];
						GetEntPropVector(target, Prop_Send, "m_vecOrigin", pos);
						TeleportEntity(client, pos, _, {0.0, 0.0, 0.0});
					}

					ClientCommand(client, "playgamesound mvm/mvm_revive.wav");
				}
			}

			if(revives)
				ShowTeamRevives();
		}
	}
	else
	{
		delete WaveTimer;
		
		int entity = FindEntityByClassname(-1, "game_round_win");
		if(entity == -1)
		{
			entity = CreateEntityByName("game_round_win");
			if(entity != -1)
			{
				DispatchKeyValue(entity, "force_map_reset", "1");
				DispatchSpawn(entity);
			}
		}

		if(entity != -1)
		{
			SetVariantInt(WaveTeam);
			AcceptEntityInput(entity, "SetTeam");
			AcceptEntityInput(entity, "RoundWin");
		}

		for(int client = 1; client <= MaxClients; client++)
		{
			if(IsClientInGame(client) && IsPlayerAlive(client) && GetClientTeam(client) != WaveTeam)
				ForcePlayerSuicide(client);
		}
	}
}

static void ShowTeamRevives()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && GetClientTeam(client) == WaveTeam)
			ShowGameText(client, _, 2, "%t", "Danmaku Team Revives", WaveRevives);
	}
}

static void ShowPlayerRevives(int client, bool forceWaves = false)
{
	if(WaveRevives > 0 || forceWaves)
	{
		ShowGameText(client, _, 2, "%t", "Danmaku Team Revives", WaveRevives);
	}
	else
	{
		ShowGameText(client, _, 2, "%t", "Danmaku Player Revives", PlayerRevives[client]);
	}
}

static void RevivePlayer(int client, bool waves, bool msg = true)
{
	SetEntProp(client, Prop_Send, "m_bDucked", true);
	SetEntityFlags(client, GetEntityFlags(client) | FL_DUCKING);

	if(TF2Tools_Loaded())
	{
		RespawnIdle[client] = true;
		TF2Tools_AddCondition(client, TFCond_HalloweenKartNoTurn, waves ? 2.0 : 1.0);
		TF2Tools_AddCondition(client, TFCond_DisguisedAsDispenser, 10.0);
		TF2Tools_AddCondition(client, TFCond_UberchargedOnTakeDamage, 10.0);
		TF2Tools_AddCondition(client, TFCond_MegaHeal, 10.0);
		SDKHook(client, SDKHook_OnTakeDamage, ReviveTakeDamage);
	}
	
	if(WaveRevives > 0)
	{
		WaveRevives--;
		if(msg)
			ShowPlayerRevives(client, true);
	}
	else
	{
		PlayerRevives[client]--;
		if(msg)
			ShowPlayerRevives(client);

		if(PlayerRevives[client] < 1)
			TF2Tools_AddCondition(client, TFCond_MarkedForDeath);
	}
}

static Action ReviveTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[3], float damagePosition[3], int damagecustom)
{
	if(RespawnIdle[victim])
	{
		if(attacker > MaxClients && damage > 10.0)
		{
			int team = GetClientTeam(victim);
			
			for(int target = MaxClients; target > 0; target--)
			{
				if(!RespawnIdle[target] && IsClientInGame(target) && IsPlayerAlive(target) && GetClientTeam(target) == team)
				{
					float pos[3];
					GetEntPropVector(target, Prop_Send, "m_vecOrigin", pos);
					TeleportEntity(victim, pos);
					return Plugin_Handled;
				}
			}
		}
	}
	else
	{
		SDKUnhook(victim, SDKHook_OnTakeDamage, ReviveTakeDamage);
	}
	return Plugin_Continue;
}

static void RemoveReviveMarker(int client)
{
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "entity_revive_marker")) != -1)
	{
		if(GetEntPropEnt(entity, Prop_Send, "m_hOwner") == client)
		{
			RemoveEntity(entity);
			break;
		}
	}
}

static Action ShowWaveCount(Handle timer)
{
	SetHudTextParams(-1.0, 0.06, 1.1, 64, 255, 64, 255);
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsClientInGame(client) && !IsFakeClient(client))
		{
			if(GetClientTeam(client) == WaveTeam)
			{
				SetGlobalTransTarget(client);
				ShowSyncHudText(client, SyncHudWave, "%t                                                 %t", "Danmaku Waves", CurrentWave + 1, WaveMax, "Danmaku Revives", PlayerRevives[client] + WaveRevives);
			}
			else if(!FF2R_GetBossData(client))
			{
				SetGlobalTransTarget(client);
				ShowSyncHudText(client, SyncHudWave, "%t                                                            ", "Danmaku Waves", CurrentWave + 1, WaveMax);
			}
		}
	}
	return Plugin_Continue;
}

static float GetWaveFormula(ConfigData cfg, const char[] key, float defaul = 0.0, int client = 0)
{
	static char buffer[1024];
	if(!cfg.GetString(key, buffer, sizeof(buffer)))
		return defaul;
	
	return ParseExpr(buffer, Formula_Wave, client);
}

static void Formula_Wave(const char[] var_name, int var_name_len, float &f, any data)
{
	if(CharToLower(var_name[0]) == 'n')
	{
		f = float(CountEnemies(data));
	}
	else if(CharToLower(var_name[0]) == 'd')
	{
		if(!WaveSoundTarget)
			return;
		
		BossData boss = FF2R_GetBossData(WaveSoundTarget);
		if(!boss)
			return;
		
		AbilityData ability = boss.GetAbility("special_danmaku_soul");
		if(ability)
			f = float(ability.GetInt("__currentdiff"));
	}
	else if(CharToLower(var_name[0]) == 'w')
	{
		f = float(CurrentWave);
	}
}

static int Sort_HighRight(int[] elem1, int[] elem2, const int[][] array, Handle hndl)
{
	if(elem1[1] > elem2[1])
		return -1;
	
	if(elem1[1] < elem2[1])
		return 1;
	
	return (elem1[0] > elem2[0]) ? 1 : -1;
}

static void ShowGameText(int client, const char[] icon = "leaderboard_streak", int color = 0, const char[] buffer, any ...)
{
	BfWrite bf;
	if(client)
	{
		bf = view_as<BfWrite>(StartMessageOne("HudNotifyCustom", client));
	}
	else
	{
		bf = view_as<BfWrite>(StartMessageAll("HudNotifyCustom"));
	}
	
	if(bf)
	{
		char message[512];
		SetGlobalTransTarget(client);
		VFormat(message, sizeof(message), buffer, 5);
		
		bf.WriteString(message);
		bf.WriteString(icon);
		bf.WriteByte(color);
		EndMessage();
	}
}
