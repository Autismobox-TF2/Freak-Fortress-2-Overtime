/*
	"rage_dodge_hitscan": slows down time while bullets can't hit the boss

	void DodgeHitscan_PluginStart()
	void DodgeHitscan_MapStart()
	void DodgeHitscan_MapEnd()
	void DodgeHitscan_Rage(int client, AbilityData cfg)
	void DodgeHitscan_BossRemoved(int client)
	void DodgeHitscan_PutInServer(int client)
	void DodgeHitscan_Disconnect(int client)
	void DodgeHitscan_RunCmd(int client)
*/

#pragma semicolon 1
#pragma newdecls required

static Handle SDKSetSpeed;
static ConVar CvarTimeScale;
static ConVar CvarCheats;
static Handle TimescaleTimer;
static float DodgeFor[MAXTF2PLAYERS];
static float DodgeSpeed[MAXTF2PLAYERS];

void DodgeHitscan_PluginStart()
{
	CvarCheats = FindConVar("sv_cheats");
	CvarTimeScale = FindConVar("host_timescale");
	
	GameData gamedata = new GameData("ff2");
	
	StartPrepSDKCall(SDKCall_Entity);
	if(PrepSDKCall_SetFromConf(gamedata, SDKConf_Signature, "CTFPlayer::TeamFortress_SetSpeed"))
	{
		SDKSetSpeed = EndPrepSDKCall();
		if(!SDKSetSpeed)
			LogError("[Gamedata] Could not find CTFPlayer::TeamFortress_SetSpeed");
	}
	
	delete gamedata;
}

void DodgeHitscan_MapStart()
{
	PrecacheSound("replay/enterperformancemode.wav");
	PrecacheSound("replay/exitperformancemode.wav");
}

// Also when the plugin ends
void DodgeHitscan_MapEnd()
{
	if(TimescaleTimer)
		TriggerTimer(TimescaleTimer);
}

void DodgeHitscan_Rage(int client, AbilityData cfg)
{
	float timescale = cfg.GetFloat("timescale", 1.0);
	if(timescale <= 0.0)
		timescale = 1.0;
	
	float duration = cfg.GetFloat("duration", 7.5) * timescale;
	
	char particle[48];
	if(GetStringOrBlank(cfg, "particle", particle, sizeof(particle), GetClientTeam(client) % 2 ? "scout_dodge_blue" : "scout_dodge_red"))
	{
		AttachDodgeParticle(client, particle, duration);
		TF2_AddCondition(client, TFCond_Stealthed, duration);
	}
	
	if(!DodgeFor[client])
		SDKHook(client, SDKHook_TraceAttack, DodgeTraceAttack);
	
	DodgeFor[client] = GetGameTime() + duration;
	DodgeSpeed[client] = cfg.GetFloat("speed");
	
	// Another ability can be slowing down time
	if(timescale == 1.0)
		return;
	
	TimescaleSound(client, CvarTimeScale.FloatValue, timescale);
	
	CvarTimeScale.FloatValue = timescale;
	if(!TimescaleTimer)
	{
		HookEvent("teamplay_round_win", OnDodgeRoundEnd, EventHookMode_PostNoCopy);
		for(int target = 1; target <= MaxClients; target++)
		{
			if(IsClientInGame(target) && !IsFakeClient(target))
				CvarCheats.ReplicateToClient(target, "1");
		}
	}
	else
	{
		delete TimescaleTimer;
	}
	
	TimescaleTimer = CreateTimer(duration, Timer_RestoreTime, GetClientUserId(client));
}

void DodgeHitscan_BossRemoved(int client)
{
	if(DodgeFor[client])
		DodgeFor[client] = 1.0;
}

void DodgeHitscan_PutInServer(int client)
{
	if(TimescaleTimer && !IsFakeClient(client))
		CvarCheats.ReplicateToClient(client, "1");
}

void DodgeHitscan_Disconnect(int client)
{
	DodgeFor[client] = 0.0;
}

void DodgeHitscan_RunCmd(int client)
{
	if(DodgeFor[client])
	{
		if(DodgeFor[client] < GetGameTime() || !IsPlayerAlive(client))
		{
			DodgeFor[client] = 0.0;
			SDKUnhook(client, SDKHook_TraceAttack, DodgeTraceAttack);
			if(SDKSetSpeed)
				SDKCall(SDKSetSpeed, client);
		}
		else if(SDKSetSpeed && DodgeSpeed[client])
		{
			SetEntPropFloat(client, Prop_Send, "m_flMaxspeed", DodgeSpeed[client]);
		}
	}
}

static void OnDodgeRoundEnd(Event event, const char[] name, bool dontBroadcast)
{
	TriggerTimer(TimescaleTimer);
}

static Action DodgeTraceAttack(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &ammotype, int hitbox, int hitgroup)
{
	return Plugin_Handled;
}

static Action Timer_RestoreTime(Handle timer, int userid)
{
	TimescaleTimer = null;
	UnhookEvent("teamplay_round_win", OnDodgeRoundEnd, EventHookMode_PostNoCopy);
	
	int client = GetClientOfUserId(userid);
	if(client && !Subplugin_GetBossData(client))
		client = 0;
	
	TimescaleSound(client, CvarTimeScale.FloatValue, 1.0);
	
	CvarTimeScale.FloatValue = 1.0;
	if(!CvarCheats.BoolValue)
	{
		for(int target = 1; target <= MaxClients; target++)
		{
			if(IsClientInGame(target) && !IsFakeClient(target))
				CvarCheats.ReplicateToClient(target, "0");
		}
	}
	return Plugin_Continue;
}

static void TimescaleSound(int client, float current, float newvalue)
{
	if(current > newvalue)
	{
		if(!client || !FF2R_EmitBossSoundToAll("sound_time_speedup", client))
		{
			EmitSoundToAll("replay/enterperformancemode.wav");
			EmitSoundToAll("replay/enterperformancemode.wav");
		}
	}
	else if(current != newvalue)
	{
		if(!client || !FF2R_EmitBossSoundToAll("sound_time_speeddown", client))
		{
			EmitSoundToAll("replay/exitperformancemode.wav");
			EmitSoundToAll("replay/exitperformancemode.wav");
		}	
	}
}

static int AttachDodgeParticle(int entity, const char[] name, float lifetime)
{
	int particle = CreateEntityByName("info_particle_system");
	if(particle != -1)
	{
		float position[3];
		GetEntPropVector(entity, Prop_Send, "m_vecOrigin", position);
		position[2] += 75.0;
		TeleportEntity(particle, position);
		
		DispatchKeyValue(particle, "effect_name", name);
		DispatchSpawn(particle);
		
		SetVariantString("!activator");
		AcceptEntityInput(particle, "SetParent", entity);
		SetEntPropEnt(particle, Prop_Send, "m_hOwnerEntity", entity);
		
		ActivateEntity(particle);
		AcceptEntityInput(particle, "start");
		
		char buffer[64];
		FormatEx(buffer, sizeof(buffer), "OnUser1 !self:Kill::%.1f:1", lifetime);
		SetVariantString(buffer);
		AcceptEntityInput(particle, "AddOutput");
		AcceptEntityInput(particle, "FireUser1");
	}
	return particle;
}
