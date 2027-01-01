/*
	"rage_weapon_steal": takes weapons from players and picks up dropped ones
	"special_razorback_shield": a Razorback that absorbs damage

	They are in one file because both change what the boss is seen holding.
	Goes in a plugin that has item_tools.sp, tf2attributes.sp and tf2utils.sp

	void WeaponSteal_PluginStart()
	void WeaponSteal_BossCreated(int client, BossData boss)
	void WeaponSteal_BossEquipped(int client, bool weapons)
	void WeaponSteal_BossRemoved(int client)
	void WeaponSteal_Rage(int client)
	Action WeaponSteal_PickupDroppedWeapon(int client, int weapon)
	bool WeaponSteal_CommandKeyValues(int client, const char[] command)
	void WeaponSteal_PlayerDeath(int client)
	void WeaponSteal_PutInServer(int client)
	void WeaponSteal_Disconnect(int client)
*/

#include <tf_econ_data>

#pragma semicolon 1
#pragma newdecls required

#define SHIELD_HIT	"Wood_Box.BulletImpact"
#define STEAL_REACT	"sound_steal_react"

enum
{
	EF_BONEMERGE			= 0x001,	// Performs bone merge on client side
	EF_BRIGHTLIGHT 			= 0x002,	// DLIGHT centered at entity origin
	EF_DIMLIGHT 			= 0x004,	// player flashlight
	EF_NOINTERP				= 0x008,	// don't interpolate the next frame
	EF_NOSHADOW				= 0x010,	// Don't cast no shadow
	EF_NODRAW				= 0x020,	// don't draw entity
	EF_NORECEIVESHADOW		= 0x040,	// Don't receive no shadow
	EF_BONEMERGE_FASTCULL	= 0x080,	// For use with EF_BONEMERGE. If this is set, then it places this ent's origin at its
										// parent and uses the parent's bbox + the max extents of the aiment.
										// Otherwise, it sets up the parent's bones every frame to figure out where to place
										// the aiment, which is inefficient because it'll setup the parent's bones even if
										// the parent is not in the PVS.
	EF_ITEM_BLINK			= 0x100,	// blink an item so that the user notices it.
	EF_PARENT_ANIMATES		= 0x200,	// always assume that the parent entity is animating
	EF_MAX_BITS = 10
};

static Handle SDKCreate;
static Handle SDKGiveNamedItem;
static Handle SDKInitDroppedWeapon;
static Handle SDKInitPickedUpWeapon;
static ConVar CvarFriendlyFire;

static bool HookedWeaponSwap[MAXTF2PLAYERS];

static int BodyRef[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};
static int WeapRef[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};
static int HandRef[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};
static TFClassType ClassSwap[MAXTF2PLAYERS];
static bool AnimSwap[MAXTF2PLAYERS];
static int HandSwap[MAXTF2PLAYERS];
static bool CanPickup[MAXTF2PLAYERS];
static int StealNext[MAXTF2PLAYERS];
static int SetHealthTo[MAXTF2PLAYERS];

static bool HookedRazorback;
static UserMsg PlayerShieldBlocked;
static int RazorbackDeployed[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};
static int RazorbackRef[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};

void WeaponSteal_PluginStart()
{
	CvarFriendlyFire = FindConVar("mp_friendlyfire");
	PlayerShieldBlocked = GetUserMessageId("PlayerShieldBlocked");
	
	GameData gamedata = new GameData("ff2");
	
	StartPrepSDKCall(SDKCall_Static);
	PrepSDKCall_SetFromConf(gamedata, SDKConf_Signature, "CTFDroppedWeapon::Create");
	PrepSDKCall_AddParameter(SDKType_CBasePlayer, SDKPass_Pointer, VDECODE_FLAG_ALLOWNULL);
	PrepSDKCall_AddParameter(SDKType_Vector, SDKPass_ByRef);
	PrepSDKCall_AddParameter(SDKType_QAngle, SDKPass_ByRef);
	PrepSDKCall_AddParameter(SDKType_String, SDKPass_Pointer);
	#if SOURCEMOD_V_MINOR >= 13
	PrepSDKCall_AddParameter(SDKType_Address, SDKPass_Plain);
	#else
	PrepSDKCall_AddParameter(SDKType_PlainOldData, SDKPass_Plain);
	#endif
	PrepSDKCall_SetReturnInfo(SDKType_CBaseEntity, SDKPass_Pointer);
	SDKCreate = EndPrepSDKCall();
	if(!SDKCreate)
		LogError("[Gamedata] Could not find CTFDroppedWeapon::Create");
	
	StartPrepSDKCall(SDKCall_Entity);
	PrepSDKCall_SetFromConf(gamedata, SDKConf_Signature, "CTFDroppedWeapon::InitDroppedWeapon");
	PrepSDKCall_AddParameter(SDKType_CBasePlayer, SDKPass_Pointer);
	PrepSDKCall_AddParameter(SDKType_CBaseEntity, SDKPass_Pointer);
	PrepSDKCall_AddParameter(SDKType_Bool, SDKPass_Plain);
	PrepSDKCall_AddParameter(SDKType_Bool, SDKPass_Plain);
	SDKInitDroppedWeapon = EndPrepSDKCall();
	if(!SDKInitDroppedWeapon)
		LogError("[Gamedata] Could not find CTFDroppedWeapon::InitDroppedWeapon");
	
	StartPrepSDKCall(SDKCall_Entity);
	PrepSDKCall_SetFromConf(gamedata, SDKConf_Signature, "CTFDroppedWeapon::InitPickedUpWeapon");
	PrepSDKCall_AddParameter(SDKType_CBasePlayer, SDKPass_Pointer);
	PrepSDKCall_AddParameter(SDKType_CBaseEntity, SDKPass_Pointer);
	SDKInitPickedUpWeapon = EndPrepSDKCall();
	if(!SDKInitPickedUpWeapon)
		LogError("[Gamedata] Could not find CTFDroppedWeapon::InitPickedUpWeapon");
	
	StartPrepSDKCall(SDKCall_Player);
	PrepSDKCall_SetFromConf(gamedata, SDKConf_Virtual, "CTFPlayer::GiveNamedItem");
	PrepSDKCall_AddParameter(SDKType_String, SDKPass_Pointer);
	PrepSDKCall_AddParameter(SDKType_PlainOldData, SDKPass_ByValue);
	#if SOURCEMOD_V_MINOR >= 13
	PrepSDKCall_AddParameter(SDKType_Address, SDKPass_Plain);
	#else
	PrepSDKCall_AddParameter(SDKType_PlainOldData, SDKPass_Plain);
	#endif
	PrepSDKCall_AddParameter(SDKType_PlainOldData, SDKPass_ByValue);
	PrepSDKCall_SetReturnInfo(SDKType_CBaseEntity, SDKPass_Pointer);
	SDKGiveNamedItem = EndPrepSDKCall();
	if(!SDKGiveNamedItem)
		LogError("[Gamedata] Could not find CTFPlayer::GiveNamedItem");
	
	delete gamedata;
}

void WeaponSteal_BossCreated(int client, BossData boss)
{
	SetHealthTo[client] = 0;
	
	if(!CanPickup[client] && !ClassSwap[client])
	{
		AbilityData ability = boss.GetAbility("rage_weapon_steal");
		if(ability.IsMyPlugin())
		{
			if(ability.GetBool("classswap", true))
			{
				ClassSwap[client] = TF2_GetPlayerClass(client);
				
				char buffer[PLATFORM_MAX_PATH];
				ability.GetString("hands", buffer, sizeof(buffer));
				HandSwap[client] = buffer[0] ? PrecacheModel(buffer) : 0;
				AnimSwap[client] = ability.GetBool("animswap", false);
				
				if(!HookedWeaponSwap[client])
				{
					HookedWeaponSwap[client] = true;
					SDKHook(client, SDKHook_WeaponSwitchPost, OnWeaponSwitch);
				}
			}
			
			CanPickup[client] = (SDKGiveNamedItem && SDKInitPickedUpWeapon && ability.GetBool("pickups", true));
			if(CanPickup[client])
			{
				PrintCenterText(client, "%t", "Boss Weapon Pickups");
				PrintToChat(client, "%t", "Boss Weapon Pickups");
			}
		}
	}

	if(HookedWeaponSwap[client])
		OnWeaponSwitch(client, GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon"));
}

void WeaponSteal_BossEquipped(int client, bool weapons)
{
	if(ClassSwap[client])
		ClassSwap[client] = TF2_GetPlayerClass(client);
	
	if(weapons)
	{
		AbilityData ability = FF2R_GetBossData(client).GetAbility("special_razorback_shield");
		if(ability.IsMyPlugin())
		{
			int weapon = CreateEntityByName(ability.GetBool("secondary") ? "tf_weapon_pistol" : "tf_weapon_handgun_scout_primary");
			if(weapon != -1)
			{
				SetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex", 200);
				SetEntProp(weapon, Prop_Send, "m_bInitialized", 1);
				
				SetEntProp(weapon, Prop_Send, "m_iEntityQuality", 0);
				SetEntProp(weapon, Prop_Send, "m_iEntityLevel", 1);
				
				DispatchSpawn(weapon);
				SetEntProp(weapon, Prop_Send, "m_bValidatedAttachedEntity", true);
				SetEntProp(weapon, Prop_Send, "m_iAccountID", GetSteamAccountID(client, false));
				
				EquipPlayerWeapon(client, weapon);
				
				Attrib_Set(weapon, "provide on active", 128, 1.0);
				Attrib_Set(weapon, "mod max primary clip override", 303, -1.0);
				Attrib_Set(weapon, "no_attack", 821, 1.0);
				
				RazorbackRef[client] = EntIndexToEntRef(weapon);
				
				int durability = ability.GetInt("durability");
				ability.SetInt("current", durability);
				SetEntProp(weapon, Prop_Send, "m_iClip1", durability / 10);
			}
			
			int active = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
			ability.SetInt("held equips", ability.GetInt("held equips") + (weapon == active ? 1 : 0));
			ability.SetInt("all equips", ability.GetInt("all equips") + 1);
			if(weapon != active)
			{
				weapon = EquipRazorback(client);
				if(weapon != -1)
					ability.SetInt("wearableref", EntIndexToEntRef(weapon));
			}
			
			if(!HookedRazorback)
			{
				HookedRazorback = true;
				HookUserMessage(PlayerShieldBlocked, OnShieldBlocked);
			}
			
			if(!HookedWeaponSwap[client])
			{
				HookedWeaponSwap[client] = true;
				SDKHook(client, SDKHook_WeaponSwitchPost, OnWeaponSwitch);
			}
		}
		
		if(SetHealthTo[client])
		{
			SetEntityHealth(client, SetHealthTo[client]);
			FF2R_UpdateBossAttributes(client);
			SetHealthTo[client] = 0;
		}
	}

	if(HookedWeaponSwap[client])	// Delayed due to wacky conflicts
		CreateTimer(0.2, Timer_WeaponSwitch, GetClientUserId(client), TIMER_FLAG_NO_MAPCHANGE);
}

void WeaponSteal_BossRemoved(int client)
{
	CanPickup[client] = false;
	ClassSwap[client] = TFClass_Unknown;
	StealNext[client] = 0;
	
	RemoveRenderMode(client, false);

	if(RazorbackRef[client] != INVALID_ENT_REFERENCE)
	{
		RazorbackRef[client] = INVALID_ENT_REFERENCE;
		CheckRazorbackHooks();
	}
	
	if(HookedWeaponSwap[client])
		CheckWeaponSwapHooks(client);
}

void WeaponSteal_Rage(int client)
{
	StealNext[client]++;
}

Action WeaponSteal_PickupDroppedWeapon(int client, int weapon)
{
	if(!CanPickup[client])	// Default Logic
		return Plugin_Continue;
	
	if(!ClassSwap[client])	// Always Pickup
		return Plugin_Changed;
	
	if(!PickupWeaponEntity(client, weapon))
	{
		RegenerateSupply(client);
		ClientCommand(client, "playgamesound weapons/ball_buster_hit_02.wav");
	}
	return Plugin_Handled;
}

bool WeaponSteal_CommandKeyValues(int client, const char[] command)
{
	if(!IsPlayerAlive(client))
		return false;
	
	if(CanPickup[client] && ClassSwap[client])
	{
		int pos = StrContains(command, "use_action_slot_item_server");
		if(pos == 0 || (pos == 1 && command[0] == '+'))
		{
			int entity = GetClientAimTarget(client, false);
			if(entity > MaxClients)
			{
				char classname[32];
				if(GetEntityClassname(entity, classname, sizeof(classname)) && !StrContains(classname, "tf_dropped_weapon"))
				{
					float pos1[3], pos2[3];
					GetClientEyePosition(client, pos1);
					GetEntPropVector(entity, Prop_Send, "m_vecOrigin", pos2);
					if(GetVectorDistance(pos1, pos2, true) < 30000.0)
					{
						if(!PickupWeaponEntity(client, entity))
						{
							RegenerateSupply(client);
							ClientCommand(client, "playgamesound weapons/ball_buster_hit_02.wav");
						}

						RemoveEntity(entity);
						return true;
					}
				}
			}
		}
	}
	
	return false;
}

void WeaponSteal_PlayerDeath(int client)
{
	RemoveRenderMode(client, true);
}

void WeaponSteal_PutInServer(int client)
{
	SDKHook(client, SDKHook_OnTakeDamage, StealingTraceAttack);
}

void WeaponSteal_Disconnect(int client)
{
	BodyRef[client] = INVALID_ENT_REFERENCE;
	HandRef[client] = INVALID_ENT_REFERENCE;
	WeapRef[client] = INVALID_ENT_REFERENCE;
	RazorbackDeployed[client] = INVALID_ENT_REFERENCE;
	HookedWeaponSwap[client] = false;
}

static Action OnShieldBlocked(UserMsg msg_id, BfRead bf, const int[] players, int playersNum, bool reliable, bool init)
{
	bf.ReadByte();
	int victim = bf.ReadByte();
	if(RazorbackRef[victim] != INVALID_ENT_REFERENCE)
	{
		int entity = EntRefToEntIndex(RazorbackRef[victim]);
		if(entity != INVALID_ENT_REFERENCE)
		{
			TF2_RemoveItem(victim, entity);
			if(GetEntPropEnt(victim, Prop_Send, "m_hActiveWeapon") == entity)
			{
				entity = GetPlayerWeaponSlot(victim, TFWeaponSlot_Melee);
				if(entity != -1)
					TF2U_SetPlayerActiveWeapon(victim, entity);
			}
		}
		
		BossData boss = FF2R_GetBossData(victim);
		AbilityData ability;
		if(boss && (ability = boss.GetAbility("special_razorback_shield")))
		{
			entity = EntRefToEntIndex(ability.GetInt("wearableref", INVALID_ENT_REFERENCE));
			if(entity != INVALID_ENT_REFERENCE)
				TF2_RemoveWearable(victim, entity);
		}
		
		RazorbackRef[victim] = INVALID_ENT_REFERENCE;
		CheckRazorbackHooks();
		CheckWeaponSwapHooks(victim);
	}
	return Plugin_Continue;
}

static Action Timer_WeaponSwitch(Handle handle, int userid)
{
	int client = GetClientOfUserId(userid);
	if(client && HookedWeaponSwap[client])
		OnWeaponSwitch(client, GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon"));
	
	return Plugin_Continue;
}

static void OnWeaponSwitch(int client, int weapon)
{
	if(RazorbackRef[client] != INVALID_ENT_REFERENCE && EntRefToEntIndex(RazorbackRef[client]) == weapon)
	{
		if(RazorbackDeployed[client] == INVALID_ENT_REFERENCE)
		{
			BossData boss = FF2R_GetBossData(client);
			AbilityData ability;
			if(boss && (ability = boss.GetAbility("special_razorback_shield")))
			{
				int entity = EntRefToEntIndex(ability.GetInt("wearableref", INVALID_ENT_REFERENCE));
				if(entity != INVALID_ENT_REFERENCE)
				{
					int index = GetEntProp(entity, Prop_Send, "m_nModelIndex");
					if(index > 0)
					{
						char buffer[PLATFORM_MAX_PATH];
						ModelIndexToString(index, buffer, sizeof(buffer));
						TF2_RemoveWearable(client, entity);
						
						entity = CreateEntityByName("prop_dynamic");
						
						DispatchKeyValue(entity, "model", buffer);
						DispatchKeyValue(entity, "disablereceiveshadows", "0");
						DispatchKeyValue(entity, "disableshadows", "1");
						
						SetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity", client);
						
						float pos[3], ang[3];
						GetClientAbsOrigin(client, pos);
						GetClientAbsAngles(client, ang);
						
						float offset = ang[1];
						if(offset > 90.0)
						{
							offset = 180.0 - offset;
						}
						else if(offset < -90.0)
						{
							offset = -180.0 - offset;
						}
						
						pos[0] += 15.0 * offset / 90.0;
						pos[1] -= 15.0 * (90.0 - Fabs(ang[1])) / 90.0;
						pos[2] -= 72.5;
						ang[1] += 180.0;
						
						TeleportEntity(entity, pos, ang, NULL_VECTOR);
						DispatchSpawn(entity);
						
						SetVariantString("!activator");
						AcceptEntityInput(entity, "SetParent", GetEntPropEnt(client, Prop_Send, "m_hViewModel"));
						
						SDKHook(entity, SDKHook_SetTransmit, FirstPersonTransmit);
						SDKHook(client, SDKHook_OnTakeDamageAlive, RazorbackTakeDamage);
						
						RazorbackDeployed[client] = EntIndexToEntRef(entity);
						
						entity = GetEntPropEnt(client, Prop_Send, "m_hViewModel");
						if(entity != -1)
							SetEntProp(entity, Prop_Send, "m_fEffects", EF_NODRAW);
						
						entity = CreateEntityByName("tf_wearable");
						if(entity != -1)
						{
							SetEntProp(entity, Prop_Send, "m_nModelIndex", index);
							
							DispatchSpawn(entity);
							SetEntProp(entity, Prop_Send, "m_bValidatedAttachedEntity", true);
							
							ability.SetInt("tpref", EntIndexToEntRef(entity));
							TF2U_EquipPlayerWearable(client, entity);
							
							SetEntProp(entity, Prop_Send, "m_fEffects", 0);
							
							SetVariantString("!activator");
							AcceptEntityInput(entity, "SetParent", weapon);
							
							pos[0] = 5.0;
							pos[1] = -7.5;
							pos[2] = -60.0;
							ang[1] = 180.0;
							TeleportEntity(entity, pos, ang, NULL_VECTOR);
						}
					}
				}
			}
		}
	}
	else if(RazorbackDeployed[client] != INVALID_ENT_REFERENCE)
	{
		SDKUnhook(client, SDKHook_OnTakeDamageAlive, RazorbackTakeDamage);
		
		BossData boss = FF2R_GetBossData(client);
		AbilityData ability;
		if(boss && (ability = boss.GetAbility("special_razorback_shield")))
		{
			if(RazorbackRef[client] != INVALID_ENT_REFERENCE)
			{
				int entity = EquipRazorback(client);
				if(entity != -1)
					entity = EntIndexToEntRef(entity);
				
				ability.SetInt("wearableref", entity);
			}
			
			int entity = EntRefToEntIndex(ability.GetInt("tpref", INVALID_ENT_REFERENCE));
			if(entity != INVALID_ENT_REFERENCE)
				TF2_RemoveWearable(client, entity);
			
			ability.SetInt("tpref", INVALID_ENT_REFERENCE);
		}
		
		int entity = GetEntPropEnt(client, Prop_Send, "m_hViewModel");
		if(entity != -1)
			SetEntProp(entity, Prop_Send, "m_fEffects", 0);
		
		entity = EntRefToEntIndex(RazorbackDeployed[client]);
		if(entity != INVALID_ENT_REFERENCE)
			RemoveEntity(entity);
		
		RazorbackDeployed[client] = INVALID_ENT_REFERENCE;
	}
	
	if(ClassSwap[client] && RazorbackDeployed[client] == INVALID_ENT_REFERENCE && weapon > MaxClients)
	{
		TFClassType class = TF2_GetWeaponClass(weapon, ClassSwap[client]);
		TF2_SetPlayerClass(client, class, _, false);
		FF2R_UpdateBossAttributes(client);
		
		if(AnimSwap[client] && !IsValidEntity(BodyRef[client]))
		{
			int index = GetEntProp(client, Prop_Send, "m_nModelIndex");
			if(index > 0)
			{
				int entity = CreateEntityByName("tf_wearable");
				if(entity != -1)
				{
					SetEntProp(entity, Prop_Send, "m_nModelIndex", index);
					SetEntProp(entity, Prop_Send, "m_fEffects", EF_BONEMERGE|EF_BONEMERGE_FASTCULL);
					SetEntProp(entity, Prop_Send, "m_nSkin", GetClientTeam(client) % 2);
					
					DispatchSpawn(entity);
					SetEntProp(entity, Prop_Send, "m_bValidatedAttachedEntity", true);
					
					BodyRef[client] = EntIndexToEntRef(entity);
					TF2U_EquipPlayerWearable(client, entity);

					SetEntityRenderFx(client, RENDERFX_FADE_FAST);
					SetVariantString(NULL_STRING);
					AcceptEntityInput(client, "SetCustomModelWithClassAnimations");
				}
			}
		}
		
		if(HandSwap[client])
		{
			if(EntRefToEntIndex(HandRef[client]) == INVALID_ENT_REFERENCE)
			{
				int entity = CreateEntityByName("tf_wearable_vm");
				if(entity != -1)
				{
					SetEntProp(entity, Prop_Send, "m_nModelIndex", HandSwap[client]);
					SetEntProp(entity, Prop_Send, "m_fEffects", EF_BONEMERGE|EF_BONEMERGE_FASTCULL);
					SetEntProp(entity, Prop_Send, "m_nSkin", GetClientTeam(client) % 2);
					SetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity", client);
					
					DispatchSpawn(entity);
					SetEntProp(entity, Prop_Send, "m_bValidatedAttachedEntity", true);
					SDKHook(entity, SDKHook_SetTransmit, FirstPersonTransmit);
					
					HandRef[client] = EntIndexToEntRef(entity);
					TF2U_EquipPlayerWearable(client, entity);
				}
			}
			
			int entity = EntRefToEntIndex(WeapRef[client]);
			if(entity != INVALID_ENT_REFERENCE)
				TF2_RemoveWearable(client, entity);
			
			entity = CreateEntityByName("tf_wearable_vm");
			if(entity != -1)
			{
				SetEntProp(entity, Prop_Send, "m_nModelIndex", GetEntProp(weapon, Prop_Send, "m_iWorldModelIndex"));
				SetEntProp(entity, Prop_Send, "m_fEffects", EF_BONEMERGE|EF_BONEMERGE_FASTCULL);
				SetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity", client);
				
				DispatchSpawn(entity);
				SetEntProp(entity, Prop_Send, "m_bValidatedAttachedEntity", true);
				SDKHook(entity, SDKHook_SetTransmit, FirstPersonTransmit);
				
				WeapRef[client] = EntIndexToEntRef(entity);
				TF2U_EquipPlayerWearable(client, entity);
				
				entity = GetEntPropEnt(client, Prop_Send, "m_hViewModel");
				if(entity != -1)
					SetEntProp(entity, Prop_Send, "m_fEffects", EF_NODRAW);
			}
			else
			{
				WeapRef[client] = INVALID_ENT_REFERENCE;
			}
		}
	}
	else if(IsPlayerAlive(client))
	{
		RemoveRenderMode(client, true);
		
		if(WeapRef[client] != INVALID_ENT_REFERENCE || HandRef[client] != INVALID_ENT_REFERENCE)
		{
			int entity = EntRefToEntIndex(WeapRef[client]);
			if(entity != INVALID_ENT_REFERENCE)
				TF2_RemoveWearable(client, entity);
			
			entity = EntRefToEntIndex(HandRef[client]);
			if(entity != INVALID_ENT_REFERENCE)
				TF2_RemoveWearable(client, entity);
			
			if(RazorbackDeployed[client] == INVALID_ENT_REFERENCE)
			{
				entity = GetEntPropEnt(client, Prop_Send, "m_hViewModel");
				if(entity != -1)
					SetEntProp(entity, Prop_Send, "m_fEffects", 0);
			}
			
			WeapRef[client] = INVALID_ENT_REFERENCE;
			HandRef[client] = INVALID_ENT_REFERENCE;
		}
	}
}

static void RemoveRenderMode(int client, bool models)
{
	if(BodyRef[client] != INVALID_ENT_REFERENCE)
	{
		int entity = EntRefToEntIndex(BodyRef[client]);
		if(entity != INVALID_ENT_REFERENCE)
			TF2_RemoveWearable(client, entity);
		
		if(models)
		{
			BossData boss = FF2R_GetBossData(client);
			if(boss)
			{
				char model[PLATFORM_MAX_PATH];
				boss.GetString("model", model, sizeof(model));
				if(model[0])
				{
					SetVariantString(model);
					AcceptEntityInput(client, "SetCustomModelWithClassAnimations");
				}
			}
		}

		SetEntityRenderFx(client, RENDERFX_NONE);
		BodyRef[client] = INVALID_ENT_REFERENCE;
	}
}

static Action FirstPersonTransmit(int entity, int client)
{
	if(client > 0 && client <= MaxClients)
	{
		int owner = GetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity");
		if(owner == client)
		{
			if(TF2_IsPlayerInCondition(client, TFCond_Taunting) || GetEntProp(client, Prop_Send, "m_nForceTauntCam"))
				return Plugin_Stop;
		}
		else if(GetEntPropEnt(client, Prop_Send, "m_hObserverTarget") != owner || GetEntProp(client, Prop_Send, "m_iObserverMode") != 4)
		{
			return Plugin_Stop;
		}
	}
	return Plugin_Continue;
}

static bool PickupWeaponEntity(int client, int weapon)
{
	if(!CanPickup[client] || !ClassSwap[client])
		return false;
	
	int slot = -1;
	int index = GetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex");
	TFClassType class = TF2_GetDropClass(index, ClassSwap[client], slot);
	if(slot != -1 && slot != TFWeaponSlot_Melee)
	{
		TF2_RemoveWeaponSlot(client, slot);
		TF2_SetPlayerClass(client, class, _, false);
		
		char classname[36];
		TF2Econ_GetItemClassName(index, classname, sizeof(classname));
		TF2Econ_TranslateWeaponEntForClass(classname, sizeof(classname), class);
		
		static int offset = -1;
		if(offset == -1)
			offset = FindSendPropInfo("CTFDroppedWeapon", "m_Item");
		
		int entity = SDKCall(SDKGiveNamedItem, client, classname,
		(class == TFClass_Spy && (StrEqual(classname, "tf_weapon_builder") || StrEqual(classname, "tf_weapon_sapper"))) ? view_as<int>(TFObject_Sapper) : 0,
		GetEntityAddress(weapon) + view_as<Address>(offset), true);
		
		if(GetEntProp(entity, Prop_Send, "m_iItemIDHigh") == -1 && GetEntProp(entity, Prop_Send, "m_iItemIDLow") == -1)
		{
			GetEntityNetClass(entity, classname, sizeof(classname));
			int offse = FindSendPropInfo(classname, "m_iItemIDHigh");
			
			SetEntData(entity, offse - 8, 0);	// m_iItemID
			SetEntData(entity, offse - 4, 0);	// m_iItemID
			SetEntData(entity, offse, 0);		// m_iItemIDHigh
			SetEntData(entity, offse + 4, 0);	// m_iItemIDLow
		}
		
		SetEntProp(entity, Prop_Send, "m_bValidatedAttachedEntity", true);
		EquipPlayerWeapon(client, entity);
		SDKCall(SDKInitPickedUpWeapon, weapon, client, entity);

		TF2U_SetPlayerActiveWeapon(client, entity);
		return true;
	}

	return false;
}

static void CheckWeaponSwapHooks(int client)
{
	if(RazorbackRef[client] == INVALID_ENT_REFERENCE && !ClassSwap[client] && BodyRef[client] == INVALID_ENT_REFERENCE)
		RemoveWeaponSwapHooks(client);
}

static void RemoveWeaponSwapHooks(int client)
{
	OnWeaponSwitch(client, -2);
	
	if(RazorbackRef[client] == INVALID_ENT_REFERENCE && !ClassSwap[client] && BodyRef[client] == INVALID_ENT_REFERENCE && WeapRef[client] == INVALID_ENT_REFERENCE)
	{
		SDKUnhook(client, SDKHook_WeaponSwitchPost, OnWeaponSwitch);
		HookedWeaponSwap[client] = false;
	}
}

static Action StealingTraceAttack(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &ammotype, int hitbox, int hitgroup)
{
	if(attacker > 0 && attacker <= MaxClients && StealNext[attacker] && RazorbackDeployed[victim] == INVALID_ENT_REFERENCE &&
	  !IsInvuln(victim) && (GetClientTeam(victim) != GetClientTeam(attacker) || CvarFriendlyFire.BoolValue))
	{
		bool isBoss = view_as<bool>(FF2R_GetBossData(victim));
		
		int weapon = (TF2_IsPlayerInCondition(victim, TFCond_Cloaked) || GetEntProp(victim, Prop_Send, "m_bFeignDeathReady")) ? GetPlayerWeaponSlot(victim, TFWeaponSlot_Building) : GetEntPropEnt(victim, Prop_Send, "m_hActiveWeapon");
		if(weapon != -1)
		{
			int index = GetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex");
			switch(index)
			{
				case 5, 195:	// Fists are immune
				{
					if(isBoss)
					{
						StealFromBoss(victim, attacker);
						return Plugin_Handled;
					}
					
					return Plugin_Continue;
				}
			}
			
			char classname[36];
			if(GetEntityClassname(weapon, classname, sizeof(classname)))
			{
				if(!StrContains(classname, "tf_weapon_robot_arm") ||
				   !StrContains(classname, "tf_weapon_builder") ||
				   !StrContains(classname, "tf_weapon_spellbook") ||
				   !StrContains(classname, "tf_weapon_grapplinghook"))
				{
					if(isBoss)
					{
						StealFromBoss(victim, attacker);
						return Plugin_Handled;
					}
					else
					{
						index = CreateEntityByName("env_explosion");
						if(index != -1)
						{
							StealNext[attacker]--;
							
							DispatchKeyValueFloat(index, "DamageForce", float(GetClientHealth(victim)));
							SetEntPropEnt(index, Prop_Data, "m_hOwnerEntity", attacker);
							
							DispatchSpawn(index);
							
							float pos[3];
							GetClientAbsOrigin(victim, pos);
							pos[2] += 5.0;
							TeleportEntity(index, pos);
							
							AcceptEntityInput(index, "Explode");
							AcceptEntityInput(index, "kill");
						}
						
						damagetype |= DMG_BLAST;
						return Plugin_Changed;
					}
				}
					
				if(!StrContains(classname, "tf_weapon_pda_engineer"))
				{
					if(isBoss)
					{
						StealFromBoss(victim, attacker);
						return Plugin_Handled;
					}
					else
					{
						StealNext[attacker]--;
						TF2_RemoveWeaponSlot(victim, TFWeaponSlot_Grenade);
						TF2_RemoveWeaponSlot(victim, TFWeaponSlot_Building);
						TF2_RemoveWeaponSlot(victim, TFWeaponSlot_PDA);
						TF2_StunPlayer(victim, 0.4, 0.0, TF_STUNFLAG_BONKSTUCK);
						
						index = -1;
						while((index = FindEntityByClassname(index, "obj_*")) != -1)
						{
							if(GetEntPropEnt(index, Prop_Send, "m_hBuilder") == victim)
								SetEntProp(index, Prop_Send, "m_bDisabled", true);
						}
						
						index = GetPlayerWeaponSlot(victim, TFWeaponSlot_Melee);
						if(index != -1)
							TF2U_SetPlayerActiveWeapon(victim, index);
						
						FF2R_EmitBossSoundToAll(STEAL_REACT, attacker, "9", victim, SNDCHAN_VOICE, 90, _, 1.0);
						return Plugin_Handled;
					}
				}
				
				if(!StrContains(classname, "tf_weapon_pda_spy"))
				{
					if(isBoss)
					{
						StealFromBoss(victim, attacker);
						return Plugin_Handled;
					}
					else
					{
						StealNext[attacker]--;
						TF2_RemoveCondition(victim, TFCond_Disguised);
						TF2_RemoveItem(victim, weapon);
						TF2_StunPlayer(victim, 0.4, 0.0, TF_STUNFLAG_BONKSTUCK);
						TF2_AddCondition(attacker, TFCond_DisguisedAsDispenser, 20.0);
						
						index = GetPlayerWeaponSlot(victim, TFWeaponSlot_Melee);
						if(index != -1)
							TF2U_SetPlayerActiveWeapon(victim, index);
						
						FF2R_EmitBossSoundToAll(STEAL_REACT, attacker, "8", victim, SNDCHAN_VOICE, 90, _, 1.0);
						return Plugin_Handled;
					}
				}
				
				if(!StrContains(classname, "tf_weapon_invis"))
				{
					if(isBoss)
					{
						StealFromBoss(victim, attacker);
						return Plugin_Handled;
					}
					else
					{
						StealNext[attacker]--;
						SetEntProp(victim, Prop_Send, "m_bFeignDeathReady", false);
						TF2_RemoveCondition(victim, TFCond_Cloaked);
						TF2_RemoveItem(victim, weapon);
						TF2_StunPlayer(victim, 0.4, 0.0, TF_STUNFLAG_BONKSTUCK);
						TF2_AddCondition(attacker, TFCond_StealthedUserBuffFade, 15.0);
						
						if(index == 59)
						{
							TF2_AddCondition(attacker, TFCond_SpeedBuffAlly, 3.0);
							
							index = CreateEntityByName("tf_ragdoll");
							if(index != -1)
							{
								float pos[3], ang[3];
								GetClientAbsOrigin(attacker, pos);
								GetClientAbsAngles(attacker, ang);
								
								SetEntProp(index, Prop_Send, "m_iPlayerIndex", attacker);
								SetEntProp(index, Prop_Send, "m_iTeam", GetClientTeam(attacker));
								SetEntProp(index, Prop_Send, "m_iClass", TF2_GetPlayerClass(attacker));
								SetEntProp(index, Prop_Send, "m_bOnGround", 1);
								
								SetEntityMoveType(index, MOVETYPE_NONE);
								
								DispatchSpawn(index);
								ActivateEntity(index);
								
								SetVariantString("OnUser1 !self:Kill::15:1,0,1");
								AcceptEntityInput(index, "AddOutput");
								AcceptEntityInput(index, "FireUser1");
							}
						}
						
						FF2R_EmitBossSoundToAll(STEAL_REACT, attacker, "8", victim, SNDCHAN_VOICE, 90, _, 1.0);
						return Plugin_Handled;
					}
				}
				
				if(StrEqual(classname, "tf_weapon_lunchbox"))
				{
					if(isBoss)
					{
						StealFromBoss(victim, attacker);
						return Plugin_Handled;
					}
					else
					{
						StealNext[attacker]--;
						TF2_RemoveItem(victim, weapon);
						TF2_StunPlayer(victim, 0.4, 0.0, TF_STUNFLAG_BONKSTUCK);
						
						index = GetPlayerWeaponSlot(victim, TFWeaponSlot_Melee);
						if(index != -1)
							TF2U_SetPlayerActiveWeapon(victim, index);
						
						FF2R_EmitBossSoundToAll(STEAL_REACT, attacker, "6", victim, SNDCHAN_VOICE, 90, _, 1.0);
						
						ApplyHealEvent(attacker, attacker, 1000);
						SetEntityHealth(attacker, GetClientHealth(attacker) + 1000);
						return Plugin_Handled;
					}
				}
				
				if(isBoss)
				{
					bool found;
					
					if(ClassSwap[attacker])
					{
						int slot = -1;
						TFClassType class = TF2_GetDropClass(index, ClassSwap[attacker], slot);
						if(slot != -1 && slot < TFWeaponSlot_Melee)
						{
							TF2_RemoveWeaponSlot(attacker, slot);
							TF2_SetPlayerClass(attacker, class, _, false);
							found = true;
						}
					}
					else if(TF2_GetClassnameSlot(classname) < TFWeaponSlot_Melee)
					{
						found = true;
					}
					
					if(!found)
					{
						for(int i; i < TFWeaponSlot_Melee; i++)
						{
							weapon = GetPlayerWeaponSlot(victim, i);
							if(weapon != -1 && GetEntityClassname(weapon, classname, sizeof(classname)))
							{
								index = GetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex");
								if(ClassSwap[attacker])
								{
									int slot = -1;
									TFClassType class = TF2_GetDropClass(index, ClassSwap[attacker], slot);
									if(slot != -1 && slot < TFWeaponSlot_Melee)
									{
										TF2_RemoveWeaponSlot(attacker, slot);
										TF2_SetPlayerClass(attacker, class, _, false);
										found = true;
										break;
									}
								}
								else if(TF2_GetClassnameSlot(classname) < TFWeaponSlot_Melee)
								{
									found = true;
									break;
								}
							}
						}
					}
					
					if(!found)
					{
						StealFromBoss(victim, attacker);
						return Plugin_Handled;
					}
					
					weapon = CreateEntityByName(classname);
					if(weapon == -1)
					{
						StealFromBoss(victim, attacker);
						return Plugin_Handled;
					}
					
					StealNext[attacker]--;
					SetEntityHealth(attacker, GetClientHealth(attacker) + 600);
					ApplyHealEvent(attacker, attacker, 600);
					
					SetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex", index);
					SetEntProp(weapon, Prop_Send, "m_bInitialized", 1);
					
					SetEntProp(weapon, Prop_Send, "m_iEntityQuality", 5);
					SetEntProp(weapon, Prop_Send, "m_iEntityLevel", 101);
					
					DispatchSpawn(weapon);
					SetEntProp(weapon, Prop_Send, "m_bValidatedAttachedEntity", true);
					SetEntProp(weapon, Prop_Send, "m_iAccountID", GetSteamAccountID(attacker, false));
					
					EquipPlayerWeapon(attacker, weapon);
					
					if(HasEntProp(weapon, Prop_Send, "m_iPrimaryAmmoType"))
					{
						int type = GetEntProp(weapon, Prop_Send, "m_iPrimaryAmmoType");
						if(type >= 0)
							SetEntProp(attacker, Prop_Data, "m_iAmmo", 0, _, type);
					}
					
					float value = 1.0;
					Attrib_Get(weapon, "damage bonus", 2, value);
					Attrib_Set(weapon, "damage bonus", 2, value * FF2R_GetBossData(attacker).GetFloat("bvbdmgmulti", 1.0));
					Attrib_Set(weapon, "crit mod disabled hidden", 28, 0.1);
					
					int entity = CreateEntityByName("item_ammopack_medium");
					if(entity != -1)
					{
						DispatchKeyValue(entity, "OnPlayerTouch", "!self,Kill,,0,-1");
						DispatchSpawn(entity);
						
						SetVariantString("OnUser1 !self:Kill::1:1,0,1");
						AcceptEntityInput(entity, "AddOutput");
						AcceptEntityInput(entity, "FireUser1");
						
						float pos[3];
						GetClientAbsOrigin(attacker, pos);
						pos[2] += 16.0;
						
						TeleportEntity(entity, pos, NULL_VECTOR, NULL_VECTOR);
					}
					return Plugin_Handled;
				}
				else
				{
					float pos[3], ang[3];
					GetClientEyePosition(victim, pos);
					GetClientEyeAngles(victim, ang);
					int dropped = CreateDroppedWeapon(victim, weapon, pos, ang);
					if(dropped != INVALID_ENT_REFERENCE)
					{
						StealNext[attacker]--;
						TF2_RemoveItem(victim, weapon);
						TF2_StunPlayer(victim, 0.4, 0.0, TF_STUNFLAG_BONKSTUCK);

						int slot = TF2_GetClassnameSlot(classname);
						
						if(!StrContains(classname, "tf_weapon_wrench"))
						{
							index = MaxClients + 1;
							while((index = FindEntityByClassname(index, "obj_sentrygun")) != -1)
							{
								if(GetEntPropEnt(index, Prop_Send, "m_hBuilder") == victim && !GetEntProp(index, Prop_Send, "m_bMiniBuilding"))
								{
									FakeClientCommand(victim, "destroy 2");
									AcceptEntityInput(index, "kill");
								}
							}
							
							index = CreateEntityByName("tf_weapon_robot_arm");
							if(index != -1)
							{
								SetEntProp(index, Prop_Send, "m_iItemDefinitionIndex", 142);
								SetEntProp(index, Prop_Send, "m_bInitialized", 1);
								
								SetEntProp(index, Prop_Send, "m_iEntityQuality", 6);
								SetEntProp(index, Prop_Send, "m_iEntityLevel", 15);
								
								DispatchSpawn(index);
								SetEntProp(index, Prop_Send, "m_bValidatedAttachedEntity", true);
								
								EquipPlayerWeapon(victim, index);

								TF2U_SetPlayerActiveWeapon(victim, index);
							}
						}
						else if(slot == TFWeaponSlot_Melee)
						{
							index = CreateEntityByName(classname);
							if(index != -1)
							{
								SetEntProp(index, Prop_Send, "m_iItemDefinitionIndex", 5);
								SetEntProp(index, Prop_Send, "m_bInitialized", 1);
								
								SetEntProp(index, Prop_Send, "m_iEntityQuality", 0);
								SetEntProp(index, Prop_Send, "m_iEntityLevel", 1);
								
								DispatchSpawn(index);
								SetEntProp(index, Prop_Send, "m_bValidatedAttachedEntity", true);
								
								EquipPlayerWeapon(victim, index);
								
								if(StrContains(classname, "tf_weapon_fists") == -1)
									Attrib_Set(index, "dmg penalty vs players", 138, 0.5);
								
								TF2U_SetPlayerActiveWeapon(victim, index);
							}
						}
						else
						{
							index = GetPlayerWeaponSlot(victim, TFWeaponSlot_Melee);
							if(index != -1)
								TF2U_SetPlayerActiveWeapon(victim, index);
						}
						
						IntToString(view_as<int>(TF2_GetPlayerClass(victim)), classname, sizeof(classname));
						FF2R_EmitBossSoundToAll(STEAL_REACT, attacker, classname, victim, SNDCHAN_VOICE, 90, _, 1.0);
						
						if((damagetype & DMG_CLUB) && (slot == TFWeaponSlot_Primary || slot == TFWeaponSlot_Secondary))
						{
							// Pick it up right away on a melee attack
							if(PickupWeaponEntity(attacker, dropped))
								RemoveEntity(dropped);
						}
						return Plugin_Handled;
					}
				}
			}
			else if(isBoss)
			{
				StealFromBoss(victim, attacker);
				return Plugin_Handled;
			}
		}
	}
	return Plugin_Continue;
}

static void StealFromBoss(int victim, int attacker)
{
	TF2_StunPlayer(victim, 0.4, 0.5, TF_STUNFLAG_SLOWDOWN, attacker);
	
	ApplyHealEvent(attacker, attacker, 1000 * StealNext[attacker]);
	SetHealthTo[attacker] = GetClientHealth(attacker) + (1000 * StealNext[attacker]);
	StealNext[attacker] = 0;
	
	TF2_RegeneratePlayer(attacker);
}

static void RegenerateSupply(int client)
{
	SetHealthTo[client] = GetClientHealth(client);
	TF2_RegeneratePlayer(client);
}

static int CreateDroppedWeapon(int client, int weapon, const float pos1[3], const float ang[3])
{
	if(!SDKInitDroppedWeapon || !SDKCreate)
		return INVALID_ENT_REFERENCE;
	
	char buffer[PLATFORM_MAX_PATH];
	GetEntityNetClass(weapon, buffer, sizeof(buffer));
	int offset = FindSendPropInfo(buffer, "m_Item");
	if(offset < 0)
		return INVALID_ENT_REFERENCE;
	
	int index;
	if(HasEntProp(weapon, Prop_Send, "m_iWorldModelIndex"))
	{
		index = GetEntProp(weapon, Prop_Send, "m_iWorldModelIndex");
	}
	else
	{
		index = GetEntProp(weapon, Prop_Send, "m_nModelIndex");
	}
	
	if(index < 1)
		return INVALID_ENT_REFERENCE;
	
	TR_TraceRayFilter(pos1, view_as<float>({ 90.0, 0.0, 0.0 }), MASK_SOLID, RayType_Infinite, Trace_WorldOnly);
	if(!TR_DidHit())
		return INVALID_ENT_REFERENCE;
	
	float pos2[3];
	TR_GetEndPosition(pos2);
	
	ModelIndexToString(index, buffer, sizeof(buffer));
	
	bool mvm = view_as<bool>(GameRules_GetProp("m_bPlayingMannVsMachine"));
	if(mvm)
		GameRules_SetProp("m_bPlayingMannVsMachine", false);
	
	int entity = SDKCall(SDKCreate, client, pos2, ang, buffer, GetEntityAddress(weapon) + view_as<Address>(offset));
	
	if(mvm)
		GameRules_SetProp("m_bPlayingMannVsMachine", true);
	
	if(entity == INVALID_ENT_REFERENCE)
		return INVALID_ENT_REFERENCE;
	
	DispatchSpawn(entity);
	SDKCall(SDKInitDroppedWeapon, entity, client, weapon, false, true);
	
	TeleportEntity(entity, pos1);
	return entity;
}

static int EquipRazorback(int client)
{
	int wearable = CreateEntityByName("tf_wearable");
	if(wearable != -1)
	{
		SetEntProp(wearable, Prop_Send, "m_iItemDefinitionIndex", 57);
		SetEntProp(wearable, Prop_Send, "m_bInitialized", 1);
		
		SetEntProp(wearable, Prop_Send, "m_iEntityQuality", 6);
		SetEntProp(wearable, Prop_Send, "m_iEntityLevel", 10);
		
		DispatchSpawn(wearable);
		SetEntProp(wearable, Prop_Send, "m_bValidatedAttachedEntity", true);
		SetEntProp(wearable, Prop_Send, "m_iAccountID", GetSteamAccountID(client, false));
		
		TF2U_EquipPlayerWearable(client, wearable);
	}
	return wearable;
}

static Action RazorbackTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[3], float damagePosition[3], int damagecustom)
{
	if(attacker > 0 && attacker <= MaxClients && damagecustom != TF_CUSTOM_BACKSTAB && !IsInvuln(victim) && (GetClientTeam(victim) != GetClientTeam(attacker) || CvarFriendlyFire.BoolValue))
	{
		// Directly from the original rage_front_protection
		float pos1[3], pos2[3], ang[3];
		GetEntPropVector(victim, Prop_Send, "m_vecOrigin", pos1);
		GetEntPropVector(IsValidEntity(inflictor) ? inflictor : attacker, Prop_Send, "m_vecOrigin", pos2);
		GetVectorAnglesTwoPoints(pos1, pos2, ang);
		GetClientEyeAngles(victim, pos2);
		
		float offset = FixAngle(FixAngle(ang[1]) - FixAngle(pos2[1]));
		if(offset > -75.0 && offset < 75.0)
		{
			BossData boss = FF2R_GetBossData(victim);
			AbilityData ability;
			if(RazorbackRef[victim] != INVALID_ENT_REFERENCE && boss && (ability = boss.GetAbility("special_razorback_shield")))
			{
				float hp = ability.GetFloat("current");
				if(hp > damage)
				{
					ability.SetFloat("current", hp - damage);
					EmitGameSoundToAll(SHIELD_HIT, victim, _, victim, pos1);
					
					int entity = EntRefToEntIndex(RazorbackRef[victim]);
					if(entity != INVALID_ENT_REFERENCE)
						SetEntProp(entity, Prop_Send, "m_iClip1", RoundToCeil(hp - damage) / 10);
				}
				else
				{
					ScreenShake(pos1, 25.0, 150.0, 1.0, 50.0);
					EmitGameSoundToAll("Player.Spy_Shield_Break", victim, _, victim, pos1);
					
					int entity = EntRefToEntIndex(RazorbackRef[victim]);
					if(entity != INVALID_ENT_REFERENCE)
					{
						TF2_RemoveItem(victim, entity);
						
						entity = GetPlayerWeaponSlot(victim, TFWeaponSlot_Melee);
						if(entity != -1)
							TF2U_SetPlayerActiveWeapon(victim, entity);
					}
					
					entity = EntRefToEntIndex(ability.GetInt("wearableref", INVALID_ENT_REFERENCE));
					if(entity != INVALID_ENT_REFERENCE)
						TF2_RemoveWearable(victim, entity);
					
					RazorbackRef[victim] = INVALID_ENT_REFERENCE;
					CheckRazorbackHooks();
					CheckWeaponSwapHooks(victim);
				}
			}
			else
			{
				SDKUnhook(victim, SDKHook_OnTakeDamageAlive, RazorbackTakeDamage);
				return Plugin_Continue;
			}
			
			damage = 0.0;
			damagetype |= DMG_PREVENT_PHYSICS_FORCE;
			return Plugin_Changed;
		}
	}
	return Plugin_Continue;
}

static void CheckRazorbackHooks()
{
	for(int i = 1; i <= MaxClients; i++)
	{
		if(RazorbackRef[i] != INVALID_ENT_REFERENCE)
			return;
	}
	
	UnhookUserMessage(PlayerShieldBlocked, OnShieldBlocked);
	HookedRazorback = false;
}

static TFClassType TF2_GetDropClass(int index, TFClassType defaul, int &slot)
{
	slot = -1;
	if(!TFED_Loaded())
		return defaul;
	
	slot = TF2Econ_GetItemLoadoutSlot(index, defaul);
	
	if(slot == -1)
	{
		for(TFClassType class=TFClass_Scout; class<=TFClass_Engineer; class++)
		{
			if(defaul != class)
			{
				slot = TF2Econ_GetItemLoadoutSlot(index, class);
				if(slot != -1)
				{
					if(class == TFClass_Spy)
						FixSpyClass(slot);
					
					return class;
				}
			}
		}
	}
	else if(defaul == TFClass_Spy)
	{
		FixSpyClass(slot);
	}
	
	return defaul;
}

static void FixSpyClass(int &slot)
{
	switch(slot)
	{
		case TFWeaponSlot_Secondary:
			slot = TFWeaponSlot_Primary;
		
		case TFWeaponSlot_Building:
			slot = TFWeaponSlot_Secondary;
	}
}

static TFClassType TF2_GetWeaponClass(int weapon, TFClassType defaul)
{
	if(!TFED_Loaded())
		return defaul;
	
	char classname[36];
	GetEntityClassname(weapon, classname, sizeof(classname));
	int slot = TF2_GetClassnameSlot(classname, true);
	int index = GetEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex");
	
	if(TF2Econ_GetItemLoadoutSlot(index, defaul) != slot)
	{
		for(TFClassType class=TFClass_Scout; class<=TFClass_Engineer; class++)
		{
			if(defaul != class && TF2Econ_GetItemLoadoutSlot(index, class) == slot)
				return class;
		}
	}
	return defaul;
}

static void ApplyHealEvent(int patient, int healer, int amount)
{
	Event event = CreateEvent("player_healed", true);

	event.SetInt("patient", patient);
	event.SetInt("healer", healer);
	event.SetInt("heals", amount);

	event.Fire();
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

static float Fabs(float value)
{
	if(value < 0.0)
		return -value;
	
	return value;
}

static float FixAngle(float angle)
{
	while(angle < -180.0)
	{
		angle = angle + 360.0;
	}
	while(angle > 180.0)
	{
		angle = angle - 360.0;
	}
	return angle;
}

static void GetVectorAnglesTwoPoints(float startPos[3], float endPos[3], float angles[3])
{
	float tmpVec[3];
	tmpVec[0] = endPos[0] - startPos[0];
	tmpVec[1] = endPos[1] - startPos[1];
	tmpVec[2] = endPos[2] - startPos[2];
	GetVectorAngles(tmpVec, angles);
}

static void ScreenShake(const float pos[3], float amplitude, float frequency, float duration, float radius)
{
	int entity = CreateEntityByName("env_shake");
	if(entity != -1)
	{
		DispatchKeyValueFloat(entity, "amplitude", amplitude);
		DispatchKeyValueFloat(entity, "radius", radius);
		DispatchKeyValueFloat(entity, "duration", duration);
		DispatchKeyValueFloat(entity, "frequency", frequency);
		
		DispatchSpawn(entity);
		
		TeleportEntity(entity, pos);
		AcceptEntityInput(entity, "StartShake");
		
		char buffer[64];
		FormatEx(buffer, sizeof(buffer), "OnUser1 !self:Kill::%f:1,0,1", duration + 0.1);
		SetVariantString(buffer);
		AcceptEntityInput(entity, "AddOutput");
		AcceptEntityInput(entity, "FireUser1");
	}
}

static void ModelIndexToString(int index, char[] model, int size)
{
	int table = FindStringTable("modelprecache");
	ReadStringTable(table, index, model, size);
}

static bool Trace_WorldOnly(int entity, int contentsMask)
{
	return entity == 0;
}
