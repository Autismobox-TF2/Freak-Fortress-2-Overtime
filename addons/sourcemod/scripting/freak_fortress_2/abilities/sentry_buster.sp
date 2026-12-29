/*
	"rage_sentry_buster": the boss explodes like a Sentry Buster

	void SentryBuster_MapStart()
	void SentryBuster_BossEquipped(int client, BossData boss)
	void SentryBuster_ConditionRemoved(int client, TFCond condition)
	void SentryBuster_Rage(int client)
*/

#pragma semicolon 1
#pragma newdecls required

void SentryBuster_MapStart()
{
	PrecacheScriptSound("MVM.SentryBusterExplode");
	PrecacheScriptSound("MVM.SentryBusterSpin");
}

void SentryBuster_BossEquipped(int client, BossData boss)
{
	AbilityData ability = boss.GetAbility("rage_sentry_buster");
	if(ability.IsMyPlugin())
	{
		if(ability.GetBool("death", true))
			TF2Tools_AddCondition(client, TFCond_PreventDeath);

		if(ability.GetBool("thirdperson"))
		{
			SetVariantInt(1);
			AcceptEntityInput(client, "SetForcedTauntCam");
		}
	}
}

void SentryBuster_ConditionRemoved(int client, TFCond condition)
{
	if(condition == TFCond_PreventDeath)
	{
		BossData boss = FF2R_GetBossData(client);
		AbilityData ability = boss.GetAbility("rage_sentry_buster");
		if(ability.IsMyPlugin() && ability.GetBool("death", true))
			SentryBuster_Rage(client);
	}
}

void SentryBuster_Rage(int client)
{
	if(!IsInvuln(client))
	{
		TF2Tools_AddCondition(client, TFCond_UberchargedOnTakeDamage, 10.0);
		TF2Tools_AddCondition(client, TFCond_HalloweenKartNoTurn, 15.0);

		SetEntityHealth(client, 1);
		SDKHook(client, SDKHook_PreThink, SentryBusterDelay);
	}
}

static void SentryBusterDelay(int client)
{
	if(GetEntPropEnt(client, Prop_Send, "m_hGroundEntity") == -1)
		return;

	SDKUnhook(client, SDKHook_PreThink, SentryBusterDelay);

	EmitGameSoundToAll("MVM.SentryBusterSpin", client);
	SetEntityMoveType(client, MOVETYPE_NONE);
	FakeClientCommand(client, "taunt");
	CreateTimer(2.1, SentryBusterExplode, GetClientUserId(client), TIMER_FLAG_NO_MAPCHANGE);
}

static Action SentryBusterExplode(Handle timer, int userid)
{
	int client = GetClientOfUserId(userid);
	if(client)
	{
		SetEntityMoveType(client, MOVETYPE_WALK);

		float pos[3];
		GetClientAbsOrigin(client, pos);

		AbilityData ability = FF2R_GetBossData(client).GetAbility("rage_sentry_buster");

		EmitGameSoundToAll("MVM.SentryBusterExplode", SOUND_FROM_WORLD, .origin = pos);
		
		int entity = CreateEntityByName("env_explosion");
		if(entity != -1)
		{
			DispatchKeyValueFloat(entity, "DamageForce", ability.GetFloat("force", 200.0));
			DispatchKeyValueInt(entity, "iMagnitude", ability.GetInt("magnitude", 750));
			DispatchKeyValueInt(entity, "iRadiusOverride", ability.GetInt("radius", 300));
			SetEntPropEnt(entity, Prop_Data, "m_hOwnerEntity", client);
			DispatchSpawn(entity);
			TeleportEntity(entity, pos, NULL_VECTOR, NULL_VECTOR);
			AcceptEntityInput(entity, "Explode");
			AcceptEntityInput(entity, "Kill");

			TE_Particle("fluidSmokeExpl_ring_mvm", pos);
			ForcePlayerSuicide(client);
			RequestFrame(RemoveRagdollFrame, userid);
		}
	}
	return Plugin_Continue;
}

static void RemoveRagdollFrame(int userid)
{
	int client = GetClientOfUserId(userid);
	if(client)
	{
		int ragdoll = GetEntPropEnt(client, Prop_Send, "m_hRagdoll");
		if(ragdoll != -1)
			AcceptEntityInput(ragdoll, "Kill");
	}
}

static bool IsInvuln(int client)
{
	return (TF2_IsPlayerInCondition(client, TFCond_Ubercharged) ||
		TF2_IsPlayerInCondition(client, TFCond_UberchargedCanteen) ||
		TF2_IsPlayerInCondition(client, TFCond_UberchargedHidden) ||
		TF2_IsPlayerInCondition(client, TFCond_UberchargedOnTakeDamage) ||
		TF2_IsPlayerInCondition(client, TFCond_Bonked) ||
		TF2_IsPlayerInCondition(client, TFCond_HalloweenGhostMode) ||
		!GetEntProp(client, Prop_Data, "m_takedamage"));
}
