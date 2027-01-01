/*
	What the plugins with small parts have in common: groups of players, the boss's target, places and a few effects
*/

#pragma semicolon 1
#pragma newdecls required
#pragma dynamic 32768	// An ability for kills that kills runs inside itself, up to once for every player

#include "aim.sp"

#define NO_SLOT			-2147483647
#define NO_LIMIT		1000000.0

enum
{
	Group_Boss = 0,
	Group_Target,
	Group_Enemies,
	Group_Allies,
	Group_Aimed,	// The enemy under the crosshair
	Group_Nearest,
	Group_Random,
	Group_Listed,	// Whoever "targets" chooses, see targets.sp. No other group counts then
	
	Group_MAX
}

stock const char GroupNames[][] = { "boss", "target", "enemies", "allies", "aimed enemy", "nearest enemy", "random enemy", "targets" };

#define WHERE_LOOK	Group_MAX	// Where the boss looks

// Where something happens. With a player, it goes along with them
enum struct Spot
{
	int User;	// 0 for a place on the map
	float Pos[3];
	int Look;	// Part of "targets" for which this is where the boss looks, 0 for other places. See LookAgain
	
	void Get(float pos[3])
	{
		int client = GetClientOfUserId(this.User);
		if(client && IsClientInGame(client) && IsPlayerAlive(client))
			GetClientAbsOrigin(client, this.Pos);
		
		pos = this.Pos;
	}
}

#include "targets.sp"

// The boss's target, 0 if there is none or it can't be used anymore
stock int GetTarget(int client)
{
	BossData boss = FF2R_GetBossData(client);
	int target = boss ? GetClientOfUserId(boss.GetInt("target userid")) : 0;
	return (target && IsClientInGame(target) && IsPlayerAlive(target)) ? target : 0;
}

// Every ability plugin sees the same target. 0 for none
stock void SetTarget(int client, int target)
{
	BossData boss = FF2R_GetBossData(client);
	if(boss)
		boss.SetInt("target userid", target ? GetClientUserId(target) : 0);
}

stock void SetOverlay(int client, const char[] overlay)
{
	SetVariantString(overlay);
	AcceptEntityInput(client, "SetScriptOverlayMaterial", client, client);
}

// Takes an overlay away, unless something else has put a newer one there
stock void EndOverlay(int client, const char[] overlay)
{
	char current[PLATFORM_MAX_PATH];
	GetEntPropString(client, Prop_Send, "m_szScriptOverlayMaterial", current, sizeof(current));
	if(overlay[0] && StrEqual(current, overlay, false))
		SetOverlay(client, "");
}

// If a part with "true" and "false" for each group should affect this one.
// The usual group only counts when the config doesn't choose any
stock bool IsChosen(ConfigData cfg, int group, int usual)
{
	if(group == Group_Listed || HasTargets(cfg))
		return group == Group_Listed && HasTargets(cfg);
	
	char buffer[8];
	bool any;
	for(int i; i < Group_Listed; i++)
	{
		if(cfg.GetString(GroupNames[i], buffer, sizeof(buffer)) && cfg.GetBool(GroupNames[i], false))
			any = true;
	}
	
	return any ? cfg.GetBool(GroupNames[group], false) : (group == usual && !cfg.GetString(GroupNames[group], buffer, sizeof(buffer)));
}

// The same for a part where each group has its own default, and choosing one doesn't turn off the others
stock bool IsGroupOn(ConfigData cfg, int group, bool usual = false)
{
	if(group == Group_Listed || HasTargets(cfg))
		return group == Group_Listed && HasTargets(cfg);
	
	return cfg.GetBool(GroupNames[group], usual);
}

// There is no limit when "distance" is left out or blank. GetFloat gives 0 for a blank value
stock float GetMaxDistance(ConfigData cfg)
{
	char buffer[16];
	return cfg.GetString("distance", buffer, sizeof(buffer)) ? StringToFloat(buffer) : NO_LIMIT;
}

// Who does something for the boss: with "by target" the target instead of the boss. 0 when there is no target
stock int GetCaster(int client, ConfigData cfg)
{
	return cfg.GetBool("by target", false) ? GetTarget(client) : client;
}

// The living players of a group. "distance" limits enemies and allies, and so does "angle": how far they can be from where the boss looks
stock int GetGroup(int client, int group, ConfigData cfg, int players[MAXTF2PLAYERS], bool aimed = true)
{
	if(group == Group_Listed)
	{
		Targets found;
		return GetTargets(client, cfg, players, found);
	}
	
	return GetGroupWithin(client, group, cfg ? GetMaxDistance(cfg) : NO_LIMIT, cfg && aimed ? cfg.GetFloat("angle") : 0.0, players);
}

stock int GetGroupWithin(int client, int group, float distance, float angle, int players[MAXTF2PLAYERS])
{
	int count;
	switch(group)
	{
		case Group_Boss:
		{
			players[count++] = client;
		}
		case Group_Target:
		{
			int target = GetTarget(client);
			if(target)
				players[count++] = target;
		}
		case Group_Aimed:
		{
			int target = Aim_GetTarget(client, distance < 10000.0 ? distance : 10000.0, _, GetClientTeam(client));
			if(target)
				players[count++] = target;
		}
		case Group_Nearest:
		{
			count = GetGroupWithin(client, Group_Enemies, distance, angle, players);
			if(count > 1)
			{
				players[0] = players[GetNearest(client, players, count)];
				count = 1;
			}
		}
		case Group_Random:
		{
			count = GetGroupWithin(client, Group_Enemies, distance, angle, players);
			if(count > 1)
			{
				players[0] = players[GetURandomInt() % count];
				count = 1;
			}
		}
		case Group_Enemies, Group_Allies:
		{
			distance *= distance;
			
			float pos1[3], pos2[3];
			GetClientAbsOrigin(client, pos1);
			int team = GetClientTeam(client);
			
			for(int target = 1; target <= MaxClients; target++)
			{
				if(target == client || !IsClientInGame(target) || !IsPlayerAlive(target))
					continue;
				
				if((GetClientTeam(target) == team) != (group == Group_Allies))
					continue;
				
				GetClientAbsOrigin(target, pos2);
				if(GetVectorDistance(pos1, pos2, true) <= distance && (angle <= 0.0 || LooksAt(client, target, angle)))
					players[count++] = target;
			}
		}
	}
	return count;
}

// Which of these players is the closest to the boss
stock int GetNearest(int client, const int[] players, int count)
{
	int best;
	float nearest, pos1[3], pos2[3];
	GetClientAbsOrigin(client, pos1);
	for(int i; i < count; i++)
	{
		GetClientAbsOrigin(players[i], pos2);
		float distance = GetVectorDistance(pos1, pos2, true);
		if(!i || distance < nearest)
		{
			best = i;
			nearest = distance;
		}
	}
	return best;
}

// For parts that work on one player: the target, unless the config chooses another group. One of them at random when it has several,
// or the first one of "targets"
stock int GetOnePlayer(int client, ConfigData cfg)
{
	int players[MAXTF2PLAYERS];
	for(int group = Group_Target; group < Group_MAX; group++)
	{
		if(!IsChosen(cfg, group, Group_Target))
			continue;
		
		int count = GetGroup(client, group, cfg, players);
		if(group == Group_Listed)
		{
			for(int i; i < count; i++)
			{
				if(players[i] != client)
					return players[i];
			}
			return 0;
		}
		
		if(count)
			return players[GetURandomInt() % count];
	}
	return 0;
}

// The group or WHERE_LOOK that "where" names, -1 when it is left out or blank
stock int GetWhere(ConfigData cfg)
{
	char buffer[16];
	if(!cfg.GetString("where", buffer, sizeof(buffer)))
		return -1;
	
	if(StrEqual(buffer, "look", false))
		return WHERE_LOOK;
	
	for(int group; group < Group_Listed; group++)
	{
		if(StrEqual(buffer, GroupNames[group], false))
			return group;
	}
	
	LogError("[Boss] '%s' is not a place for \"where\"", buffer);
	return -1;
}

// How far the players of "where" can be from the boss. No limit when left out or blank
stock float GetWhereDistance(ConfigData cfg)
{
	char buffer[16];
	return cfg.GetString("where distance", buffer, sizeof(buffer)) ? StringToFloat(buffer) : NO_LIMIT;
}

// The place on the map where the boss looks, or a place on the way there that isn't farther than the limit
stock void GetLookPlace(int client, float pos[3], float limit = NO_LIMIT)
{
	float start[3], ang[3], normal[3];
	GetClientEyePosition(client, start);
	GetClientEyeAngles(client, ang);
	
	Handle trace = TR_TraceRayFilterEx(start, ang, MASK_SHOT, RayType_Infinite, TraceRay_NoPlayers);
	TR_GetEndPosition(pos, trace);
	TR_GetPlaneNormal(trace, normal);
	delete trace;
	
	if(GetVectorDistance(start, pos) > limit)
	{
		GetAngleVectors(ang, pos, NULL_VECTOR, NULL_VECTOR);
		ScaleVector(pos, limit);
		AddVectors(start, pos, pos);
		return;
	}
	
	// Off a wall or ceiling, so it isn't inside of it
	if(normal[2] < 0.7)
	{
		ScaleVector(normal, 30.0);
		AddVectors(pos, normal, pos);
	}
}

// Finds the places that "where" names, with one for each player of a group. "where distance" limits how far those players can be.
// Returns null when it is left out, so the part uses its usual place. An empty list means that nobody was found. Has to be deleted
stock ArrayList GetPlaces(int client, ConfigData cfg)
{
	if(HasTargets(cfg))
		return GetTargetPlaces(client, cfg);
	
	int where = GetWhere(cfg);
	if(where == -1)
		return null;
	
	ArrayList places = new ArrayList(sizeof(Spot));
	Spot place;
	if(where == WHERE_LOOK)
	{
		GetLookPlace(client, place.Pos);
		places.PushArray(place);
		return places;
	}
	
	int players[MAXTF2PLAYERS];
	int count = GetGroupWithin(client, where, GetWhereDistance(cfg), 0.0, players);
	for(int i; i < count; i++)
	{
		place.User = GetClientUserId(players[i]);
		place.Get(place.Pos);
		places.PushArray(place);
	}
	return places;
}

// If a player looks at another one, less than this many degrees off, and nothing is in between
stock bool LooksAt(int client, int target, float angle)
{
	float pos1[3], pos2[3], ang[3], dir[3];
	GetClientEyePosition(client, pos1);
	GetClientEyePosition(target, pos2);
	GetClientEyeAngles(client, ang);
	GetAngleVectors(ang, dir, NULL_VECTOR, NULL_VECTOR);
	SubtractVectors(pos2, pos1, pos2);
	NormalizeVector(pos2, pos2);
	if(GetVectorDotProduct(dir, pos2) < Cosine(DegToRad(angle)))
		return false;
	
	return HasClearView(client, target);
}

// If no wall is between two players
stock bool HasClearView(int client, int target)
{
	float pos1[3], pos2[3];
	GetClientEyePosition(client, pos1);
	GetClientEyePosition(target, pos2);
	Handle trace = TR_TraceRayFilterEx(pos1, pos2, MASK_SOLID_BRUSHONLY, RayType_EndPoint, TraceRay_NoPlayers);
	bool blocked = TR_DidHit(trace) && !TR_GetEntityIndex(trace);
	delete trace;
	return !blocked;
}

// Activates the slots from low to high, or only low. Nothing happens for a player who isn't a boss, such as when
// the boss was removed in the meantime, or when a projectile has a new owner
stock void DoSlot(int client, int low, int high = NO_SLOT)
{
	if(FF2R_GetBossData(client))
		FF2R_DoBossSlot(client, low, high);
}

// Activates the slots between two keys, either of which can be left out
stock void DoSlots(int client, ConfigData cfg, const char[] lowKey, const char[] highKey)
{
	int high = cfg.GetInt(highKey, cfg.GetInt(lowKey, NO_SLOT));
	if(high != NO_SLOT)
		DoSlot(client, cfg.GetInt(lowKey, high), high);
}

// Above 1.0, a curve that rises quickly at first. Starts at 0.0 and ends at 1.0 either way
stock float CurveDistance(float part, float curve)
{
	if(curve <= 0.0 || curve == 1.0 || part >= 1.0)
		return part;
	
	return Pow(1.0 - Pow(1.0 - part, curve), 1.0 / curve);
}

// Before a push that should lift a player. The game keeps calling them on the ground until they land when only one of these is cleared
stock void LiftOff(int client)
{
	SetEntPropEnt(client, Prop_Send, "m_hGroundEntity", -1);
	SetEntityFlags(client, GetEntityFlags(client) & ~FL_ONGROUND);
}

// On the ground, or not far above it
stock bool NearGround(int client)
{
	if(GetEntityFlags(client) & FL_ONGROUND)
		return true;
	
	float pos[3], end[3];
	GetClientAbsOrigin(client, pos);
	end = pos;
	end[2] -= 80.0;
	Handle trace = TR_TraceRayFilterEx(pos, end, MASK_PLAYERSOLID, RayType_EndPoint, TraceRay_NoPlayers);
	bool hit = TR_DidHit(trace);
	delete trace;
	return hit;
}

stock void ShakeGround(const float pos[3], float radius, float amplitude = 16.0, float duration = 5.0, float frequency = 255.0)
{
	int entity = CreateEntityByName("env_shake");
	if(entity == -1)
		return;
	
	DispatchKeyValueFloat(entity, "amplitude", amplitude);
	DispatchKeyValueFloat(entity, "radius", radius);
	DispatchKeyValueFloat(entity, "duration", duration);
	DispatchKeyValueFloat(entity, "frequency", frequency);
	DispatchKeyValue(entity, "spawnflags", "4");	// Players in midair too
	DispatchSpawn(entity);
	TeleportEntity(entity, pos);
	AcceptEntityInput(entity, "StartShake");
	KillLater(entity);
}

stock void PushAway(int client, const float from[3], float force)
{
	float vec[3];
	GetClientAbsOrigin(client, vec);
	SubtractVectors(vec, from, vec);
	vec[2] += 40.0;	// Off the ground, or players would stay where they are
	NormalizeVector(vec, vec);
	ScaleVector(vec, force);
	if(vec[2] < 300.0)
		vec[2] = 300.0;
	
	TeleportEntity(client, NULL_VECTOR, NULL_VECTOR, vec);
}

// FF2 triples hits up to 160 damage of most bosses. This is what a hit needs for the damage in the config
stock float ConfigDamage(int client, float damage)
{
	BossData boss = FF2R_GetBossData(client);
	return (boss && damage <= 160.0 && boss.GetBool("triple", false)) ? damage / 3.0 : damage;
}

stock bool TraceRay_NoPlayers(int entity, int mask)
{
	return entity > MaxClients || !entity;
}

// Leaves some time for the sound
stock void KillLater(int entity)
{
	SetVariantString("OnUser1 !self:Kill::5:1");
	AcceptEntityInput(entity, "AddOutput");
	AcceptEntityInput(entity, "FireUser1");
}

// One of up to 8 sounds, such as "a.wav ; b.wav". False when there is none
stock bool PickSound(const char[] sounds, char[] sound, int length)
{
	char list[8][PLATFORM_MAX_PATH];
	int count = ExplodeString(sounds, ";", list, sizeof(list), sizeof(list[]));
	int found;
	for(int i; i < count; i++)
	{
		TrimString(list[i]);
		if(list[i][0] && GetURandomInt() % ++found == 0)
			strcopy(sound, length, list[i]);
	}
	return found > 0;
}

// For effects that can be left out. A map with too many entities crashes the server
stock bool HasRoomForEffects()
{
	return GetEntityCount() < GetMaxEntities() - 300;
}

// "{team}" in the name of an effect becomes the player's team, such as "player_sparkles_{team}"
stock void PutTeam(int client, char[] effect, int length)
{
	ReplaceString(effect, length, "{team}", GetClientTeam(client) == view_as<int>(TFTeam_Red) ? "red" : "blue", false);
}

stock int AttachParticle(int client, const char[] effect, float duration, float height, const char[] attachment = "")
{
	int entity = CreateEntityByName("info_particle_system");
	if(entity == -1)
		return -1;
	
	float pos[3];
	GetEntPropVector(client, Prop_Data, "m_vecAbsOrigin", pos);
	pos[2] += height;
	TeleportEntity(entity, pos);
	
	DispatchKeyValue(entity, "effect_name", effect);
	DispatchSpawn(entity);
	
	// An entity takes what is attached to it along when it goes, and then this effect would stay on the players' screens
	if(client > MaxClients && IsEndlessEffect(effect))
	{
		ActivateEntity(entity);
		AcceptEntityInput(entity, "Start");
		WatchParticle(entity, client, duration, height, false);
		return entity;
	}
	
	SetVariantString("!activator");
	AcceptEntityInput(entity, "SetParent", client);
	
	if(attachment[0])
	{
		SetVariantString(attachment);
		AcceptEntityInput(entity, "SetParentAttachment", client);
	}
	
	ActivateEntity(entity);
	AcceptEntityInput(entity, "Start");
	
	if(IsEndlessEffect(effect))
	{
		WatchParticle(entity, client, duration, height, true);
	}
	else
	{
		char buffer[64];
		FormatEx(buffer, sizeof(buffer), "OnUser1 !self:Kill::%.1f:1", duration);
		SetVariantString(buffer);
		AcceptEntityInput(entity, "AddOutput");
		AcceptEntityInput(entity, "FireUser1");
	}
	return entity;
}

// The number of an effect for a temporary entity
stock int GetEffectIndex(const char[] effect)
{
	int table = FindStringTable("ParticleEffectNames");
	if(table == INVALID_STRING_TABLE)
		return INVALID_STRING_INDEX;
	
	int index = FindStringIndex(table, effect);
	if(index == INVALID_STRING_INDEX)
	{
		bool locked = LockStringTables(false);
		AddToStringTable(table, effect);
		LockStringTables(locked);
		index = FindStringIndex(table, effect);
	}
	return index;
}

// A temporary entity keeps the values of the last one, so all of them are set
stock void StartEffect(int index, int entity, int attach)
{
	TE_Start("TFParticleEffect");
	TE_WriteNum("m_iParticleSystemIndex", index);
	TE_WriteNum("entindex", entity);
	TE_WriteNum("m_iAttachType", attach);
	TE_WriteNum("m_iAttachmentPointIndex", 0);
	TE_WriteNum("m_bResetParticles", false);
	TE_WriteNum("m_bCustomColors", false);
	TE_WriteNum("m_bControlPoint1", false);
	
	static const char start[][] = { "m_vecStart[0]", "m_vecStart[1]", "m_vecStart[2]" };
	for(int i; i < sizeof(start); i++)
	{
		TE_WriteFloat(start[i], 0.0);
	}
}

// Some effects spread over a model, but a particle entity has none, so they would only show at one point.
// An unseen copy of the player's model carries the effect, and the effect ends with it
stock int AttachBodyParticle(int client, const char[] effect, float duration, bool own)
{
	int index = GetEffectIndex(effect);
	if(index == INVALID_STRING_INDEX)
		return -1;
	
	char model[PLATFORM_MAX_PATH];
	GetEntPropString(client, Prop_Send, "m_iszCustomModel", model, sizeof(model));
	if(!model[0])
		GetEntPropString(client, Prop_Data, "m_ModelName", model, sizeof(model));
	
	int entity = model[0] ? CreateEntityByName("tf_taunt_prop") : -1;
	if(entity == -1)
		return -1;
	
	DispatchSpawn(entity);
	SetEntityModel(entity, model);
	SetEntPropEnt(entity, Prop_Data, "m_hEffectEntity", client);
	SetEntProp(entity, Prop_Send, "m_fEffects", GetEntProp(entity, Prop_Send, "m_fEffects")|1|8|16);	// EF_BONEMERGE, EF_NOINTERP and EF_NOSHADOW
	SetEntityRenderMode(entity, RENDER_TRANSALPHA);
	SetEntityRenderColor(entity, 255, 255, 255, 0);
	
	float pos[3];
	GetEntPropVector(client, Prop_Data, "m_vecAbsOrigin", pos);
	TeleportEntity(entity, pos);
	SetVariantString("!activator");
	AcceptEntityInput(entity, "SetParent", client);
	
	// The effect stays away for players who don't know this entity yet
	SetEdictFlags(entity, GetEdictFlags(entity)|FL_EDICT_ALWAYS);
	
	int players[MAXPLAYERS];
	int count;
	for(int target = 1; target <= MaxClients; target++)
	{
		if(IsClientInGame(target) && (own || target != client))
			players[count++] = target;
	}
	
	StartEffect(index, entity, 1);	// Follows the entity
	TE_Send(players, count, -1.0);	// In the same update as the entity, not before it
	
	WatchParticle(entity, client, duration, 0.0, true);
	return entity;
}

// Some effects, such as those of taunts and hats, are made to last, and players keep seeing them when only the entity is removed
stock bool IsEndlessEffect(const char[] effect)
{
	static const char starts[][] = { "utaunt_", "unusual_", "superrare_", "community_sparkle", "spell_lightningball_parent_", "dxhr_lightningball_parent_", "dxhr_arm_muzzleflash2", "tfc_sniper_charge_", "halloween_jack", "pyrotaunt_rainbow_balloonicorn_" };
	for(int i; i < sizeof(starts); i++)
	{
		if(!StrContains(effect, starts[i], false))
			return true;
	}
	return false;
}

// Ends an effect that stays at one place after some time. Returns false if it isn't endless, and then removing its entity is enough
stock bool EndEndlessAfter(int entity, const char[] effect, float duration)
{
	if(!IsEndlessEffect(effect))
		return false;
	
	WatchParticle(entity, entity, duration, 0.0, true);
	return true;
}

enum struct EndlessEffect
{
	int Entity;		// Reference
	int Parent;		// Reference
	float Until;
	float Height;
	bool Attached;		// Otherwise it is moved along
	RoundState State;	// When it began
}

stock ArrayList EndlessEffects;
stock bool EndlessRunning;

// Ends an endless effect in time: before its player or entity is gone, when the player dies and when the round ends
stock void WatchParticle(int entity, int parent, float duration, float height, bool attached)
{
	if(!EndlessEffects)
	{
		EndlessEffects = new ArrayList(sizeof(EndlessEffect));
		HookEvent("player_disconnect", OnEndlessDisconnect, EventHookMode_Pre);
	}
	
	// A new round removes particle entities at once, but leaves this class alone
	DispatchKeyValue(entity, "classname", "info_target");
	
	EndlessEffect effect;
	effect.Entity = EntIndexToEntRef(entity);
	effect.Parent = EntIndexToEntRef(parent);
	effect.Until = GetGameTime() + duration;
	effect.Height = height;
	effect.Attached = attached;
	effect.State = GameRules_GetRoundState();
	EndlessEffects.PushArray(effect);
	
	if(!EndlessRunning)
	{
		EndlessRunning = true;
		RequestFrame(Frame_EndlessEffects);
	}
}

stock void Frame_EndlessEffects()
{
	RoundState state = GameRules_GetRoundState();
	for(int i = EndlessEffects.Length - 1; i >= 0; i--)
	{
		EndlessEffect effect;
		EndlessEffects.GetArray(i, effect);
		
		int entity = EntRefToEntIndex(effect.Entity);
		if(entity == INVALID_ENT_REFERENCE)
		{
			EndlessEffects.Erase(i);
			continue;
		}
		
		int parent = EntRefToEntIndex(effect.Parent);
		if(parent == INVALID_ENT_REFERENCE || (parent <= MaxClients && !IsPlayerAlive(parent)) || GetGameTime() > effect.Until || IsRoundOver(effect.State, state))
		{
			EndParticle(entity);
			continue;
		}
		
		if(!effect.Attached)
		{
			float pos[3];
			GetEntPropVector(parent, Prop_Data, "m_vecAbsOrigin", pos);
			pos[2] += effect.Height;
			TeleportEntity(entity, pos);
		}
	}
	
	EndlessRunning = EndlessEffects.Length > 0;
	if(EndlessRunning)
		RequestFrame(Frame_EndlessEffects);
}

// If the round in which something began at one state is over at the other
stock bool IsRoundOver(RoundState before, RoundState now)
{
	if(now == RoundState_TeamWin)
		return before != RoundState_TeamWin;
	
	bool starting = now == RoundState_StartGame || now == RoundState_Preround;
	return starting && before != RoundState_StartGame && before != RoundState_Preround;
}

stock void OnEndlessDisconnect(Event event, const char[] name, bool dontBroadcast)
{
	int client = GetClientOfUserId(event.GetInt("userid"));
	if(!client)
		return;
	
	int parent = EntIndexToEntRef(client);
	for(int i = EndlessEffects.Length - 1; i >= 0; i--)
	{
		if(EndlessEffects.Get(i, EndlessEffect::Parent) != parent)
			continue;
		
		int entity = EntRefToEntIndex(EndlessEffects.Get(i, EndlessEffect::Entity));
		if(entity == INVALID_ENT_REFERENCE)
			continue;
		
		AcceptEntityInput(entity, "ClearParent");
		EndParticle(entity);
	}
}

// From AttachBodyParticle, all others are particle entities
stock bool IsBodyParticle(int entity)
{
	return !HasEntProp(entity, Prop_Data, "m_iszEffectName");
}

// Removes a particle entity, also when its effect is endless
stock void RemoveParticle(int entity)
{
	if(entity == INVALID_ENT_REFERENCE)
		return;
	
	char effect[64];
	bool body = IsBodyParticle(entity);
	if(!body)
		GetEntPropString(entity, Prop_Data, "m_iszEffectName", effect, sizeof(effect));
	
	if(body || IsEndlessEffect(effect))
	{
		EndParticle(entity);
	}
	else
	{
		RemoveEntity(entity);
	}
}

// Ends an effect that would stay on the players' screens. A game client only forgets such an effect when its entity is
// removed after it was out of sight for about 8 seconds, so it goes far below the map first
stock void EndParticle(int entity)
{
	int ref = EntIndexToEntRef(entity);
	int at = EndlessEffects ? EndlessEffects.FindValue(ref, EndlessEffect::Entity) : -1;
	if(at != -1)
		EndlessEffects.Erase(at);
	
	// A copy of a player can't stop its effect, so it goes away at once. It has to be out of sight for the game clients too
	if(IsBodyParticle(entity))
	{
		SetEdictFlags(entity, GetEdictFlags(entity) & ~FL_EDICT_ALWAYS);
		AcceptEntityInput(entity, "ClearParent");
		TeleportEntity(entity, {0.0, 0.0, -15000.0});
	}
	
	// Outputs still work after this plugin is gone, but a new round forgets them. The timers are for that
	static const char steps[][] = { "Stop:", "ClearParent:", "AddOutput:origin 0 0 -15000", "Kill:" };
	static const float times[] = { 0.0, 1.0, 1.1, 14.0 };
	
	char buffer[96];
	for(int i; i < sizeof(steps); i++)
	{
		FormatEx(buffer, sizeof(buffer), "OnUser2 !self:%s:%.1f:1", steps[i], times[i]);
		SetVariantString(buffer);
		AcceptEntityInput(entity, "AddOutput");
	}
	AcceptEntityInput(entity, "FireUser2");
	
	CreateTimer(1.2, Timer_HideParticle, ref, TIMER_FLAG_NO_MAPCHANGE);
	CreateTimer(14.5, Timer_KillParticle, ref, TIMER_FLAG_NO_MAPCHANGE);
}

stock Action Timer_HideParticle(Handle timer, int ref)
{
	int entity = EntRefToEntIndex(ref);
	if(entity != INVALID_ENT_REFERENCE)
	{
		AcceptEntityInput(entity, "ClearParent");
		TeleportEntity(entity, {0.0, 0.0, -15000.0});
	}
	return Plugin_Continue;
}

stock Action Timer_KillParticle(Handle timer, int ref)
{
	int entity = EntRefToEntIndex(ref);
	if(entity != INVALID_ENT_REFERENCE)
		RemoveEntity(entity);
	return Plugin_Continue;
}

// Reads "red ; green ; blue ; alpha"
stock bool GetColor(ConfigData cfg, int color[4])
{
	char buffer[64], buffers[4][8];
	if(!cfg.GetString("color", buffer, sizeof(buffer)))
		return false;
	
	int count = ExplodeString(buffer, ";", buffers, sizeof(buffers), sizeof(buffers[]));
	for(int i; i < 4; i++)
	{
		color[i] = i < count ? StringToInt(buffers[i]) : 255;
	}
	return true;
}

// Moves a model along with a player. TF2 doesn't draw a model that is attached to a player with "SetParent", unless it is an item
stock void FollowPlayer(int entity, int client, float height)
{
	char script[1024];
	FormatEx(script, sizeof(script), "follow <- activator; "
	... "function FollowThink() { "
	... "if(follow == null || !follow.IsValid()) return 1; "
	... "local pos = follow.GetOrigin(); pos.z += %f; self.SetAbsOrigin(pos); "
	... "self.SetAbsAngles(QAngle(0, follow.EyeAngles().y, 0)); "
	... "return -1; } "
	... "AddThinkToEnt(self, \"FollowThink\");", height);
	SetVariantString(script);
	AcceptEntityInput(entity, "RunScriptCode", client, entity);
}

stock void StopFollowing(int entity)
{
	SetVariantString("AddThinkToEnt(self, null);");
	AcceptEntityInput(entity, "RunScriptCode");
}

// A particle that is removed together with the entity it follows
stock void FollowParticle(int parent, const char[] effect)
{
	int entity = CreateEntityByName("info_particle_system");
	if(entity == -1)
		return;
	
	float pos[3];
	GetEntPropVector(parent, Prop_Data, "m_vecAbsOrigin", pos);
	TeleportEntity(entity, pos);
	
	DispatchKeyValue(entity, "effect_name", effect);
	DispatchSpawn(entity);
	
	if(IsEndlessEffect(effect))
	{
		ActivateEntity(entity);
		AcceptEntityInput(entity, "Start");
		WatchParticle(entity, parent, 600.0, 0.0, false);
		return;
	}
	
	SetVariantString("!activator");
	AcceptEntityInput(entity, "SetParent", parent);
	
	ActivateEntity(entity);
	AcceptEntityInput(entity, "Start");
}
