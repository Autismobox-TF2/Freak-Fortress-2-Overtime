/*
	Makes TFBots go after the nearest enemy in a boss round.
	
	TF2's own bots stand still in arena, and one boss against many backs off from them.
	The way to an enemy comes from the map's navigation mesh through VScript.
	Without a navigation mesh, the bot walks straight at the enemy.
*/

#pragma semicolon 1
#pragma newdecls required

#define BOT_STEPS			8
#define BOT_RANGED_DISTANCE	600.0	// Bots with a gun walk no closer than this
#define BOT_FIGHT_DISTANCE	900.0	// Bots against the boss walk no closer than this
#define BOT_CHASE_TIME		8.0		// Seconds without getting closer before going after someone else
#define BOT_SENTRY_TIME		10.0	// Seconds without Sentry Guns after not getting to one
#define BOT_DOORS_TIME		4.0		// Seconds before checking the doors again
#define BOT_RAGE_DISTANCE	600.0
#define BOT_ATTACK_DISTANCE	150.0
#define BOT_REACH_DISTANCE	90.0	// Further away, a bot can be below or above its target without hitting it
#define BOT_JUMP_DISTANCE	900.0	// Bots use a Super Jump or teleport from this far
#define BOT_TURN_SPEED		600.0	// Degrees per second
#define BOT_JUMP_ANGLE		-45.0
#define BOT_MAX_MOBILITY	2

enum
{
	BotPath_Unknown = -1,
	BotPath_NotTFBot,
	BotPath_NoMesh,
	BotPath_NoWay,
	BotPath_Found,
	BotPath_Danger
}

static int FoundType;
static bool FoundDanger;
static char FoundPath[512];

static float UpdateDoorsAt;
static int UpdateDoorsLast;

static bool NotTFBot[MAXTF2PLAYERS];
static int TargetRef[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};
static float ThinkAt[MAXTF2PLAYERS];
static float NoWayFor[MAXTF2PLAYERS];
static float NoSentriesFor[MAXTF2PLAYERS];
static bool InDanger[MAXTF2PLAYERS];
static float Steps[MAXTF2PLAYERS][BOT_STEPS][3];
static int StepCount[MAXTF2PLAYERS];
static int StepAt[MAXTF2PLAYERS];
static float LastPos[MAXTF2PLAYERS][3];
static float MovedAt[MAXTF2PLAYERS];
static int StuckCount[MAXTF2PLAYERS];
static float DodgeFor[MAXTF2PLAYERS];
static float DodgeAngle[MAXTF2PLAYERS];
static float JumpFor[MAXTF2PLAYERS];
static float ChargeSince[MAXTF2PLAYERS];
static int ChargeIndex[MAXTF2PLAYERS];
static float MobilityAt[MAXTF2PLAYERS];
static char MobilityName[MAXTF2PLAYERS][BOT_MAX_MOBILITY][64];	// Blank when there is none
static float AimAngles[MAXTF2PLAYERS][2];
static float AimedAt[MAXTF2PLAYERS];
static float ClosestDistance[MAXTF2PLAYERS];
static float ClosestAt[MAXTF2PLAYERS];
static float UnreachableFor[MAXTF2PLAYERS][MAXTF2PLAYERS];

void Bots_PluginStart()
{
	HookEvent("tf_map_time_remaining", Bots_VScriptEvent, EventHookMode_Pre);
}

void Bots_RoundStart()
{
	// Soon enough to be the same moment as when TF2 looks at the map again
	UpdateDoorsAt = GetGameTime() + 0.5;
	UpdateDoorsLast = 0;
}

void Bots_ClientDisconnect(int client)
{
	NotTFBot[client] = false;
	Bots_Reset(client);
	
	for(int i = 1; i <= MaxClients; i++)
	{
		UnreachableFor[client][i] = 0.0;
		UnreachableFor[i][client] = 0.0;
	}
}

static void Bots_Reset(int client)
{
	TargetRef[client] = INVALID_ENT_REFERENCE;
	ThinkAt[client] = 0.0;
	NoWayFor[client] = 0.0;
	NoSentriesFor[client] = 0.0;
	InDanger[client] = false;
	StepCount[client] = 0;
	StepAt[client] = 0;
	MovedAt[client] = 0.0;
	StuckCount[client] = 0;
	DodgeFor[client] = 0.0;
	JumpFor[client] = 0.0;
	ClosestAt[client] = 0.0;
	ChargeSince[client] = 0.0;
	MobilityAt[client] = 0.0;
	AimedAt[client] = 0.0;
}

static Action Bots_VScriptEvent(Event event, const char[] name, bool dontBroadcast)
{
	char buffer[24];
	event.GetString("id", buffer, sizeof(buffer));
	if(!StrEqual(buffer, "freak_fortress_2"))
		return Plugin_Continue;
	
	event.GetString("event", buffer, sizeof(buffer));
	if(StrEqual(buffer, "botinside"))
	{
		static char points[2048];
		event.GetString("points", points, sizeof(points));
		int bits = Bots_GetInsideTrigger(event.GetInt("trigger"), points);
		if(bits)
		{
			char code[48];
			FormatEx(code, sizeof(code), "::_FF2_BotInside <- %d", bits);
			SetVariantString(code);
			AcceptEntityInput(0, "RunScriptCode");
		}
		
		return Plugin_Handled;
	}
	
	if(!StrEqual(buffer, "botpath"))
		return Plugin_Continue;
	
	FoundType = event.GetInt("type");
	FoundDanger = event.GetBool("danger");
	event.GetString("path", FoundPath, sizeof(FoundPath));
	return Plugin_Handled;
}

/**
 * Checks if someone who stands on most of the points of an area would touch a trigger
 * 
 * @return	A bit for every area of five points
 */
static int Bots_GetInsideTrigger(int entity, const char[] points)
{
	int bits, count, inside, pos;
	float start[3], end[3];
	while((pos = Bots_ReadPoint(points, pos, start)) != -1)
	{
		start[2] += 1.0;
		end = start;
		end[2] += 70.0;
		
		Handle trace = TR_ClipRayToEntityEx(start, end, MASK_ALL, RayType_EndPoint, entity);
		if(TR_DidHit(trace))
			inside++;
		
		delete trace;
		
		if(++count % 5 == 0)
		{
			if(inside > 2)
				bits |= 1 << (count / 5 - 1);
			
			inside = 0;
		}
	}
	
	return bits;
}

/**
 * Reads "x y z " from a text
 * 
 * @return	Where the next point starts, -1 if there is no point
 */
static int Bots_ReadPoint(const char[] text, int pos, float point[3])
{
	for(int i; i < 3; i++)
	{
		char number[12];
		int length = SplitString(text[pos], " ", number, sizeof(number));
		if(length == -1)
			return -1;
		
		point[i] = StringToFloat(number);
		pos += length;
	}
	
	return pos;
}

static bool Bots_IsHunting(int client)
{
	if(!Enabled || RoundStatus != 1 || NotTFBot[client] || !Cvar[BossBots].IntValue || !IsFakeClient(client) || !IsPlayerAlive(client))
		return false;
	
	return Bots_IsBossSide(client) || (Cvar[BossBots].IntValue > 1 && Bots_IsFighter(client));
}

static bool Bots_IsBossSide(int client)
{
	return Client(client).IsBoss || Client(client).MinionType == 1;
}

/**
 * If a bot against the boss has nothing better to do than to look for the boss
 */
static bool Bots_IsFighter(int client)
{
	if(Client(client).MinionType)
		return false;
	
	switch(TF2_GetPlayerClass(client))
	{
		case TFClass_Medic, TFClass_Sniper, TFClass_Spy:
			return false;
		
		case TFClass_Engineer:
		{
			int entity = -1;
			while((entity = FindEntityByClassname(entity, "obj_sentrygun")) != -1)
			{
				if(GetEntPropEnt(entity, Prop_Send, "m_hBuilder") == client)
					return false;
			}
		}
	}
	
	return true;
}

/**
 * If a bot should use its rage now, which is when an enemy is close enough
 */
bool Bots_ShouldRage(int client)
{
	if(!Bots_IsHunting(client))
		return true;
	
	float pos[3];
	GetClientAbsOrigin(client, pos);
	
	int target = EntRefToEntIndex(TargetRef[client]);
	return target == INVALID_ENT_REFERENCE || Bots_GetDistance(pos, target) < BOT_RAGE_DISTANCE;
}

bool Bots_PlayerRunCmd(int client, int &buttons, float vel[3], float angles[3])
{
	bool changed = Bots_Steer(client, buttons, vel, angles);
	if(Bots_StopAtPit(client, buttons, vel, angles))
		return true;
	
	return changed;
}

/**
 * Stops a bot that is about to fall into a place where the map hurts, also when TF2's own bot code is in control
 */
static bool Bots_StopAtPit(int client, int &buttons, float vel[3], const float angles[3])
{
	if(!Enabled || RoundStatus != 1 || !Cvar[BossBots].IntValue || !IsFakeClient(client) || !IsPlayerAlive(client))
		return false;
	
	if(!(GetEntityFlags(client) & FL_ONGROUND) || (Cvar[BossBots].IntValue < 2 && !Bots_IsBossSide(client)))
		return false;
	
	// Someone who stops still slides a quarter of a second further
	float pos[3], next[3], velocity[3];
	GetClientAbsOrigin(client, pos);
	GetEntPropVector(client, Prop_Data, "m_vecAbsVelocity", velocity);
	velocity[2] = 0.0;
	next[0] = pos[0] + velocity[0] * 0.35;
	next[1] = pos[1] + velocity[1] * 0.35;
	next[2] = pos[2];
	
	int team = GetClientTeam(client);
	bool sliding = Bots_IsAbovePit(client, next, team);
	
	// The place someone wants to walk or jump to
	float yaw = DegToRad(angles[1]);
	float move[3];
	move[0] = vel[0] * Cosine(yaw) + vel[1] * Sine(yaw);
	move[1] = vel[0] * Sine(yaw) - vel[1] * Cosine(yaw);
	if(NormalizeVector(move, move) > 0.0)
	{
		next[0] = pos[0] + move[0] * 60.0;
		next[1] = pos[1] + move[1] * 60.0;
		if(!Bots_IsAbovePit(client, next, team))
		{
			// Someone on the very edge is already above it, let them step back once they stopped
			if(!sliding || GetVectorLength(velocity) < 100.0)
				return false;
		}
	}
	else if(!sliding)
	{
		return false;
	}
	
	vel[0] = 0.0;
	vel[1] = 0.0;
	buttons &= ~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP);
	return true;
}

/**
 * If someone would fall into a place where the map hurts from a position
 */
static bool Bots_IsAbovePit(int client, const float pos[3], int team)
{
	float start[3], end[3];
	start = pos;
	start[2] += 20.0;
	end = start;
	end[2] -= 20000.0;
	
	TR_TraceRayFilter(start, end, MASK_PLAYERSOLID, RayType_EndPoint, Bots_TraceFilter, client);
	if(TR_StartSolid())
		return false;
	
	TR_GetEndPosition(end);
	// Anything lower than this is a step
	if((start[2] - end[2]) < 60.0)
		return false;
	
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "trigger_hurt")) != -1)
	{
		if(!Bots_IsDanger(entity, team))
			continue;
		
		Handle trace = TR_ClipRayToEntityEx(start, end, MASK_ALL, RayType_EndPoint, entity);
		bool hit = TR_DidHit(trace);
		delete trace;
		
		if(hit)
			return true;
	}
	
	return false;
}

/**
 * If a trigger can hurt a team a lot now, the same as _FF2_IsBotDanger in freak_fortress_2.nut
 */
static bool Bots_IsDanger(int entity, int team)
{
	// It has to hurt players (1) or everything (64)
	if(GetEntProp(entity, Prop_Data, "m_bDisabled") || GetEntPropFloat(entity, Prop_Data, "m_flDamage") < 20.0 || !(GetEntProp(entity, Prop_Data, "m_spawnflags") & 65))
		return false;
	
	int filter = GetEntPropEnt(entity, Prop_Data, "m_hFilter");
	if(filter == -1)
		return true;
	
	char buffer[32];
	GetEntityClassname(filter, buffer, sizeof(buffer));
	if(!StrEqual(buffer, "filter_activator_tfteam"))
		return false;
	
	return (GetEntProp(filter, Prop_Data, "m_iTeamNum") == team) != view_as<bool>(GetEntProp(filter, Prop_Data, "m_bNegated"));
}

static bool Bots_Steer(int client, int &buttons, float vel[3], float angles[3])
{
	if(!Bots_IsHunting(client))
		return false;
	
	if(GetEntityMoveType(client) != MOVETYPE_WALK || TF2_IsPlayerInCondition(client, TFCond_Taunting) || TF2_IsPlayerInCondition(client, TFCond_Dazed))
	{
		Bots_Reset(client);
		return false;
	}
	
	float time = GetGameTime();
	if(ThinkAt[client] <= time && Bots_CanThink())
	{
		ThinkAt[client] = time + 0.4;
		Bots_FindTarget(client, time);
		if(NotTFBot[client])
			return false;
	}
	
	int target = EntRefToEntIndex(TargetRef[client]);
	if(target == INVALID_ENT_REFERENCE)
		return Bots_EscapeDanger(client, buttons, angles, time);
	
	float pos[3], goal[3], eye[3], aim[3];
	GetClientAbsOrigin(client, pos);
	GetClientEyePosition(client, eye);
	GetEntPropVector(target, Prop_Data, "m_vecAbsOrigin", goal);
	aim = goal;
	aim[2] += 45.0;
	
	float distance = GetVectorDistance(pos, goal);
	bool visible = Bots_CanSee(client, target, eye, aim);
	bool melee = Bots_HasMelee(client);
	
	// TF2's own bot code knows how to fight with a gun
	if(visible && (Bots_IsBossSide(client) ? (!melee && distance < BOT_RANGED_DISTANCE) : (distance < BOT_FIGHT_DISTANCE)))
	{
		MovedAt[client] = 0.0;
		ClosestAt[client] = 0.0;
		AimedAt[client] = 0.0;
		if(Bots_EscapeDanger(client, buttons, angles, time))
			return true;
		
		ChargeSince[client] = 0.0;
		return false;
	}
	
	// Follow the way to the target
	while(StepAt[client] < StepCount[client])
	{
		float x = Steps[client][StepAt[client]][0] - pos[0];
		float y = Steps[client][StepAt[client]][1] - pos[1];
		if((x * x + y * y) > 900.0 || (Steps[client][StepAt[client]][2] - pos[2]) > 80.0)
		{
			goal = Steps[client][StepAt[client]];
			break;
		}
		
		StepAt[client]++;
	}
	
	Bots_CheckStuck(client, target, pos, goal, distance, time);
	Bots_CheckChase(client, target, distance, time);
	
	float direction[3], move[3];
	SubtractVectors(goal, pos, direction);
	float height = direction[2];
	direction[2] = 0.0;
	float away = NormalizeVector(direction, direction);
	
	// Walk around what is in the way
	if(DodgeFor[client] > time)
	{
		float x = direction[0];
		direction[0] = x * Cosine(DodgeAngle[client]) - direction[1] * Sine(DodgeAngle[client]);
		direction[1] = direction[1] * Cosine(DodgeAngle[client]) + x * Sine(DodgeAngle[client]);
	}
	
	// Look at the target when it's near, and ahead when it isn't
	float want[3];
	if(visible && (melee || distance < BOT_JUMP_DISTANCE))
	{
		SubtractVectors(aim, eye, want);
		GetVectorAngles(want, want);
	}
	else
	{
		GetVectorAngles(direction, want);
	}
	
	Bots_Turn(client, want, angles, time);
	
	bool charging = Bots_UseMobility(client, buttons, angles, visible, distance, height, time);
	
	// Step or jump up to something
	if(!charging && JumpFor[client] < time && height > 20.0 && away < 70.0 && StepAt[client] < StepCount[client])
		JumpFor[client] = time + 0.4;
	
	if(JumpFor[client] > time)
	{
		// The jump button only counts on the first frame, crouching makes the jump higher
		if(GetEntityFlags(client) & FL_ONGROUND)
		{
			if(!(GetClientButtons(client) & IN_JUMP))
				buttons |= IN_JUMP;
			else
				buttons &= ~IN_JUMP;
		}
		else
		{
			buttons |= IN_DUCK;
		}
	}
	
	if(melee && visible && distance < BOT_ATTACK_DISTANCE)
		buttons |= IN_ATTACK;
	
	// Turn the direction into what a player would press
	float yaw = DegToRad(angles[1]);
	move[0] = direction[0] * Cosine(yaw) + direction[1] * Sine(yaw);
	move[1] = direction[0] * Sine(yaw) - direction[1] * Cosine(yaw);
	vel[0] = move[0] * 450.0;
	vel[1] = move[1] * 450.0;
	
	buttons &= ~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT);
	if(move[0] > 0.3)
		buttons |= IN_FORWARD;
	else if(move[0] < -0.3)
		buttons |= IN_BACK;
	
	if(move[1] > 0.3)
		buttons |= IN_MOVERIGHT;
	else if(move[1] < -0.3)
		buttons |= IN_MOVELEFT;
	
	return true;
}

static void Bots_FindTarget(int client, float time)
{
	float pos[3];
	GetClientAbsOrigin(client, pos);
	
	if(!UpdateDoorsLast)
		Bots_UpdateDoors(time);
	
	int last = EntRefToEntIndex(TargetRef[client]);
	
	int target = Bots_PickTarget(client, pos, last, time);
	bool reachable = target != -1;
	if(!reachable)
	{
		// Go after the nearest when there's no one else
		target = Bots_PickTarget(client, pos, last, FAR_FUTURE);
		if(target == -1)
		{
			TargetRef[client] = INVALID_ENT_REFERENCE;
			return;
		}
	}
	
	if(target != last)
	{
		StuckCount[client] = 0;
		ClosestAt[client] = 0.0;
	}
	
	TargetRef[client] = EntIndexToEntRef(target);
	
	// Walk straight at the target for a while when there's no way, because looking for one takes the longest then
	if(!reachable && NoWayFor[client] > time)
	{
		StepCount[client] = 0;
		StepAt[client] = 0;
		return;
	}
	
	int type = Bots_FindPath(client, target);
	InDanger[client] = FoundDanger;
	if(type == BotPath_NotTFBot)
	{
		NotTFBot[client] = true;
		Bots_Reset(client);
	}
	else if(type == BotPath_NoWay || type == BotPath_Danger)
	{
		if(type == BotPath_NoWay)
		{
			Bots_UpdateDoors(time);
			NoWayFor[client] = time + 2.0;
		}
		else
		{
			// Don't walk into a pit when an enemy is in or above it
			TargetRef[client] = INVALID_ENT_REFERENCE;
		}
		
		// Try the next best soon
		if(reachable)
		{
			Bots_GiveUp(client, target, time, 2.0);
			
			// It stays the target when it's this close
			if(Bots_GetDistance(pos, target) > BOT_REACH_DISTANCE)
				ThinkAt[client] = time + 0.1;
		}
	}
}

/**
 * Makes a bot go after others for a while
 */
static void Bots_GiveUp(int client, int target, float time, float duration)
{
	if(target <= MaxClients)
		UnreachableFor[client][target] = time + duration;
	else
		NoSentriesFor[client] = time + BOT_SENTRY_TIME;
}

/**
 * Spreads the bots over the ticks, so they don't all look for a way at once
 */
static bool Bots_CanThink()
{
	static int lastTick, count;
	
	int tick = GetGameTickCount();
	if(tick != lastTick)
	{
		lastTick = tick;
		count = 0;
	}
	
	// One a tick is enough for 26 bots
	if(count > MaxClients / 26)
		return false;
	
	count++;
	return true;
}

/**
 * TF2 keeps the doors of an arena map marked as closed after they open. This makes it look again.
 */
static void Bots_UpdateDoors(float time)
{
	if(UpdateDoorsAt > time)
		return;
	
	UpdateDoorsAt = time + BOT_DOORS_TIME;
	
	// This can stop the game for a moment on a large map, so only do it when a door changed
	int doors = Bots_GetOpenDoors();
	if(!doors || doors == UpdateDoorsLast)
		return;
	
	UpdateDoorsLast = doors;
	
	int entity = CreateEntityByName("tf_point_nav_interface");
	if(entity != -1)
	{
		DispatchSpawn(entity);
		AcceptEntityInput(entity, "RecomputeBlockers");
		RemoveEntity(entity);
	}
}

/**
 * A number for which doors and walls are open, 0 if none are
 */
static int Bots_GetOpenDoors()
{
	int result;
	
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "func_door*")) != -1)
	{
		// 1 is closed, 3 is closing
		int state = GetEntProp(entity, Prop_Data, "m_toggle_state");
		if(state != 1 && state != 3)
			result = result * 31 + entity;
	}
	
	entity = -1;
	while((entity = FindEntityByClassname(entity, "func_brush")) != -1)
	{
		// FSOLID_NOT_SOLID
		if(GetEntProp(entity, Prop_Send, "m_usSolidFlags") & 0x0004)
			result = result * 31 + entity;
	}
	
	return result;
}

static int Bots_PickTarget(int client, const float pos[3], int last, float time)
{
	int team = GetClientTeam(client);
	bool specTeam = Cvar[SpecTeam].BoolValue;
	
	int best = -1;
	float bestScore;
	for(int target = 1; target <= MaxClients; target++)
	{
		if(target == client || !IsClientInGame(target) || !IsPlayerAlive(target) || Client(target).MinionType == 2 || UnreachableFor[client][target] > time)
			continue;
		
		int team2 = GetClientTeam(target);
		if(team2 == team || (!specTeam && team2 <= TFTeam_Spectator))
			continue;
		
		float score = Bots_GetDistance(pos, target);
		
		// A cloaked or disguised Spy only gets noticed up close
		if(score > 200.0 && (TF2_IsPlayerInCondition(target, TFCond_Cloaked) || TF2_IsPlayerInCondition(target, TFCond_Disguised)))
			continue;
		
		if(IsInvuln(target))
			score = score * 3.0 + 500.0;
		
		if(target == last)
			score *= 0.7;
		
		if(best == -1 || score < bestScore)
		{
			best = target;
			bestScore = score;
		}
	}
	
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "obj_*")) != -1)
	{
		if(GetEntProp(entity, Prop_Send, "m_iTeamNum") == team || GetEntProp(entity, Prop_Send, "m_bCarried") || GetEntProp(entity, Prop_Send, "m_bPlacing"))
			continue;
		
		// Sentry Guns are as important as players, other buildings only when they're in the way
		float score = Bots_GetDistance(pos, entity);
		if(TF2_GetObjectType(entity) != TFObject_Sentry && (score > 120.0 || !StuckCount[client]))
			continue;
		
		if(score > BOT_REACH_DISTANCE && NoSentriesFor[client] > time)
			continue;
		
		if(entity == last)
			score *= 0.7;
		
		if(best == -1 || score < bestScore)
		{
			best = entity;
			bestScore = score;
		}
	}
	
	return best;
}

static int Bots_FindPath(int client, int target)
{
	StepCount[client] = 0;
	StepAt[client] = 0;
	FoundType = BotPath_Unknown;
	FoundDanger = false;
	
	float goal[3];
	GetEntPropVector(target, Prop_Data, "m_vecAbsOrigin", goal);
	
	// An older freak_fortress_2.nut doesn't have this function
	char buffer[128];
	FormatEx(buffer, sizeof(buffer), "if(\"_FF2_BotPath\" in getroottable()) _FF2_BotPath(%.1f, %.1f, %.1f)", goal[0], goal[1], goal[2]);
	SetVariantString(buffer);
	AcceptEntityInput(0, "RunScriptCode", client, client);
	
	if(FoundType == BotPath_Found)
	{
		int pos;
		while(StepCount[client] < BOT_STEPS && (pos = Bots_ReadPoint(FoundPath, pos, Steps[client][StepCount[client]])) != -1)
		{
			StepCount[client]++;
		}
	}
	else if(FoundType == BotPath_Unknown)
	{
		FoundType = BotPath_NotTFBot;
	}
	
	return FoundType;
}

static void Bots_CheckStuck(int client, int target, const float pos[3], const float goal[3], float distance, float time)
{
	if(MovedAt[client] > time)
		return;
	
	if(MovedAt[client] && distance > 100.0 && (FloatAbs(pos[0] - LastPos[client][0]) + FloatAbs(pos[1] - LastPos[client][1])) < 25.0)
	{
		StuckCount[client]++;
		JumpFor[client] = time + 0.4;
		
		if(StuckCount[client] > 1)
		{
			// Every third time it tries the other side first
			DodgeFor[client] = time + 0.4;
			DodgeAngle[client] = Bots_FindOpening(client, pos, goal, (StuckCount[client] / 3) % 2 ? -1.0 : 1.0);
		}
		
		if(StuckCount[client] > 12)
		{
			StuckCount[client] = 0;
			ThinkAt[client] = 0.0;
			Bots_GiveUp(client, target, time, 5.0);
		}
	}
	else if(StuckCount[client] && DodgeFor[client] < time)
	{
		StuckCount[client]--;
	}
	
	LastPos[client] = pos;
	MovedAt[client] = time + 0.3;
}

/**
 * How far to turn away from the goal to get past what's in between, in radians
 */
static float Bots_FindOpening(int client, const float pos[3], const float goal[3], float side)
{
	float mins[3], maxs[3], start[3], end[3];
	GetClientMins(client, mins);
	GetClientMaxs(client, maxs);
	
	// What's lower can be stepped on
	start = pos;
	start[2] += 20.0;
	maxs[2] -= 20.0;
	
	float yaw = ArcTangent2(goal[1] - pos[1], goal[0] - pos[0]);
	for(float turn = 0.5; turn < 2.6; turn += 0.5)
	{
		for(int i; i < 2; i++)
		{
			float angle = i ? -turn * side : turn * side;
			end = start;
			end[0] += Cosine(yaw + angle) * 60.0;
			end[1] += Sine(yaw + angle) * 60.0;
			
			TR_TraceHullFilter(start, end, mins, maxs, MASK_PLAYERSOLID, Bots_TraceFilter, client);
			if(!TR_DidHit())
				return angle;
		}
	}
	
	return FLOAT_PI;
}

/**
 * Goes after someone else when the target keeps running away
 */
static void Bots_CheckChase(int client, int target, float distance, float time)
{
	if(!ClosestAt[client] || distance < (ClosestDistance[client] - 50.0) || distance < BOT_REACH_DISTANCE)
	{
		ClosestDistance[client] = distance;
		ClosestAt[client] = time;
	}
	else if((time - ClosestAt[client]) > BOT_CHASE_TIME)
	{
		ClosestAt[client] = 0.0;
		ThinkAt[client] = 0.0;
		Bots_GiveUp(client, target, time, BOT_CHASE_TIME);
	}
}

/**
 * Looks up which "special_mobility" abilities a boss can use now, a teleport first because it always gets out of a pit
 */
static void Bots_FindMobility(int client, float time)
{
	if(!Client(client).IsBoss || ChargeSince[client] || MobilityAt[client] > time)
		return;
	
	MobilityAt[client] = time + 1.0;
	
	int count;
	StringMapSnapshot snap = Client(client).Cfg.Snapshot();
	int length = snap.Length;
	for(int i; i < length && count < BOT_MAX_MOBILITY; i++)
	{
		char key[64];
		snap.GetKey(i, key, sizeof(key));
		if(StrContains(key, "special_mobility", false))
			continue;
		
		// The ability plugin only sets this for the ones it runs
		ConfigMap cfg = Client(client).Cfg.GetSection(key);
		if(!cfg || !cfg.GetSize("incooldown"))
			continue;
		
		int options = 1;
		cfg.GetInt("options", options);
		
		int at = (options & 2) ? 0 : count;
		for(int a = count; a > at; a--)
		{
			strcopy(MobilityName[client][a], sizeof(MobilityName[][]), MobilityName[client][a - 1]);
		}
		
		strcopy(MobilityName[client][at], sizeof(MobilityName[][]), key);
		count++;
	}
	delete snap;
	
	for(int i = count; i < BOT_MAX_MOBILITY; i++)
	{
		MobilityName[client][i][0] = 0;
	}
}

static ConfigMap Bots_GetMobility(int client, int index)
{
	if(!Client(client).IsBoss || !MobilityName[client][index][0])
		return null;
	
	return Client(client).Cfg.GetSection(MobilityName[client][index]);
}

/**
 * If the map just hurt a boss that can jump or teleport away
 */
static bool Bots_IsEmergency(ConfigMap cfg, float time)
{
	float emergencyFor;
	cfg.GetFloat("emergencyfor", emergencyFor);
	return emergencyFor > time;
}

/**
 * Gets a boss out of a place where the map hurts while TF2's own bot code is in control
 */
static bool Bots_EscapeDanger(int client, int &buttons, float angles[3], float time)
{
	Bots_FindMobility(client, time);
	
	for(int i; i < BOT_MAX_MOBILITY; i++)
	{
		ConfigMap cfg = Bots_GetMobility(client, i);
		if(!cfg || !Bots_IsEmergency(cfg, time))
			continue;
		
		// Attacking can stop the jump
		buttons &= ~(IN_ATTACK|IN_ATTACK2);
		Bots_UseMobility(client, buttons, angles, false, 0.0, 0.0, time);
		return true;
	}
	
	return false;
}

/**
 * Holds and lets go of the button of the boss's Super Jump or teleport, one at a time
 * 
 * @return	If the bot is charging one
 */
static bool Bots_UseMobility(int client, int &buttons, float angles[3], bool visible, float distance, float height, float time)
{
	Bots_FindMobility(client, time);
	
	for(int i; i < BOT_MAX_MOBILITY; i++)
	{
		if(ChargeSince[client] && ChargeIndex[client] != i)
			continue;
		
		ConfigMap cfg = Bots_GetMobility(client, i);
		if(!cfg)
		{
			ChargeSince[client] = 0.0;
			continue;
		}
		
		// It's ready at once then, but every hit starts it over
		bool emergency = Bots_IsEmergency(cfg, time);
		
		bool cooldown = true;
		cfg.GetBool("incooldown", cooldown, false);
		
		int button = 11;
		cfg.GetInt("button", button);
		
		float charge = 1.5;
		cfg.GetFloat("charge", charge);
		
		if((cooldown && !emergency) || button < 0 || charge > 30.0)
		{
			ChargeSince[client] = 0.0;
			continue;
		}
		
		int options = 1;
		cfg.GetInt("options", options);
		bool jump = view_as<bool>(options & 1);
		bool teleport = view_as<bool>(options & 2);
		
		if(!ChargeSince[client])
		{
			// A jump only goes towards where the boss is walking, so it needs a clear view
			bool far = distance > BOT_JUMP_DISTANCE;
			if(!emergency && !(teleport && far) && !(jump && ((far && visible) || height > 100.0 || StuckCount[client] > 3 || InDanger[client])))
				continue;
			
			ChargeSince[client] = time;
			ChargeIndex[client] = i;
		}
		
		if((time - ChargeSince[client]) < (emergency ? 0.1 : charge + 0.2))
		{
			buttons |= (1 << button);
			return true;
		}
		
		buttons &= ~(1 << button);
		if(!teleport)
			angles[0] = BOT_JUMP_ANGLE;
		
		ChargeSince[client] = 0.0;
		return false;
	}
	
	return false;
}

static void Bots_Turn(int client, const float want[3], float angles[3], float time)
{
	if(!AimedAt[client])
	{
		AimAngles[client][0] = angles[0];
		AimAngles[client][1] = angles[1];
		AimedAt[client] = time;
	}
	
	float limit = (time - AimedAt[client]) * BOT_TURN_SPEED;
	AimedAt[client] = time;
	
	for(int i; i < 2; i++)
	{
		float turn = want[i] - AimAngles[client][i];
		while(turn > 180.0)
		{
			turn -= 360.0;
		}
		while(turn < -180.0)
		{
			turn += 360.0;
		}
		
		if(turn > limit)
			turn = limit;
		else if(turn < -limit)
			turn = -limit;
		
		AimAngles[client][i] += turn;
		while(AimAngles[client][i] > 180.0)
		{
			AimAngles[client][i] -= 360.0;
		}
		while(AimAngles[client][i] < -180.0)
		{
			AimAngles[client][i] += 360.0;
		}
	}
	
	angles[0] = AimAngles[client][0];
	angles[1] = AimAngles[client][1];
	angles[2] = 0.0;
}

static bool Bots_HasMelee(int client)
{
	int weapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
	return weapon != -1 && weapon == GetPlayerWeaponSlot(client, TFWeaponSlot_Melee);
}

static float Bots_GetDistance(const float pos[3], int target)
{
	float pos2[3];
	GetEntPropVector(target, Prop_Data, "m_vecAbsOrigin", pos2);
	return GetVectorDistance(pos, pos2);
}

static bool Bots_CanSee(int client, int target, const float eye[3], const float aim[3])
{
	Handle trace = TR_TraceRayFilterEx(eye, aim, MASK_SOLID, RayType_EndPoint, Bots_TraceFilter, client);
	bool result = !TR_DidHit(trace) || TR_GetEntityIndex(trace) == target;
	delete trace;
	return result;
}

static bool Bots_TraceFilter(int entity, int contentsMask, any client)
{
	return entity > MaxClients || !entity;
}
