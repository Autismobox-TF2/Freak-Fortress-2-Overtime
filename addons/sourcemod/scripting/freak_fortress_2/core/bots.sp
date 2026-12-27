/*
	Makes TFBots that are bosses or minions go after the nearest enemy.
	
	TF2's own bots stand still in arena, and one boss against many backs off from them.
	The way to an enemy comes from the map's navigation mesh through VScript.
	Without a navigation mesh, the bot walks straight at the enemy and along the walls in between.
*/

#pragma semicolon 1
#pragma newdecls required

#define BOT_STEPS			8
#define BOT_RANGED_DISTANCE	600.0	// Bots with a gun walk no closer than this
#define BOT_RAGE_DISTANCE	600.0
#define BOT_ATTACK_DISTANCE	150.0
#define BOT_JUMP_DISTANCE	900.0	// Bots use a Super Jump or teleport from this far
#define BOT_TURN_SPEED		600.0	// Degrees per second
#define BOT_JUMP_ANGLE		-45.0
#define BOT_WALL_DISTANCE	70.0	// How far ahead bots look for a wall or ledge
#define BOT_WALL_FALL		500.0
#define BOT_WALL_TURN		0.35	// In radians
#define BOT_WALL_TIME		12.0	// Seconds along a wall before trying the other way

enum
{
	BotPath_Unknown = -1,
	BotPath_NotTFBot,
	BotPath_NoMesh,
	BotPath_NoWay,
	BotPath_Found
}

static int FoundType;
static char FoundPath[512];

static bool NotTFBot[MAXTF2PLAYERS];
static int TargetRef[MAXTF2PLAYERS] = {INVALID_ENT_REFERENCE, ...};
static float ThinkAt[MAXTF2PLAYERS];
static float Steps[MAXTF2PLAYERS][BOT_STEPS][3];
static int StepCount[MAXTF2PLAYERS];
static int StepAt[MAXTF2PLAYERS];
static float LastPos[MAXTF2PLAYERS][3];
static float MovedAt[MAXTF2PLAYERS];
static int StuckCount[MAXTF2PLAYERS];
static float DodgeFor[MAXTF2PLAYERS];
static float DodgeSide[MAXTF2PLAYERS];
static float JumpFor[MAXTF2PLAYERS];
static float WallSide[MAXTF2PLAYERS];
static float WallAngle[MAXTF2PLAYERS];
static float WallSince[MAXTF2PLAYERS];
static float ChargeSince[MAXTF2PLAYERS];
static float AimAngles[MAXTF2PLAYERS][2];
static float AimedAt[MAXTF2PLAYERS];
static float UnreachableFor[MAXTF2PLAYERS][MAXTF2PLAYERS];

void Bots_PluginStart()
{
	HookEvent("tf_map_time_remaining", Bots_VScriptEvent, EventHookMode_Pre);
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
	StepCount[client] = 0;
	StepAt[client] = 0;
	MovedAt[client] = 0.0;
	StuckCount[client] = 0;
	DodgeFor[client] = 0.0;
	JumpFor[client] = 0.0;
	WallSide[client] = 0.0;
	ChargeSince[client] = 0.0;
	AimedAt[client] = 0.0;
}

static Action Bots_VScriptEvent(Event event, const char[] name, bool dontBroadcast)
{
	char buffer[24];
	event.GetString("id", buffer, sizeof(buffer));
	if(!StrEqual(buffer, "freak_fortress_2"))
		return Plugin_Continue;
	
	event.GetString("event", buffer, sizeof(buffer));
	if(!StrEqual(buffer, "botpath"))
		return Plugin_Continue;
	
	FoundType = event.GetInt("type");
	event.GetString("path", FoundPath, sizeof(FoundPath));
	return Plugin_Handled;
}

static bool Bots_IsHunting(int client)
{
	return Enabled && RoundStatus == 1 && Cvar[BossBots].BoolValue && !NotTFBot[client] &&
		(Client(client).IsBoss || Client(client).MinionType == 1) && IsFakeClient(client) && IsPlayerAlive(client);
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
	if(!Bots_IsHunting(client))
		return false;
	
	if(GetEntityMoveType(client) != MOVETYPE_WALK || TF2_IsPlayerInCondition(client, TFCond_Taunting) || TF2_IsPlayerInCondition(client, TFCond_Dazed))
	{
		Bots_Reset(client);
		return false;
	}
	
	float time = GetGameTime();
	if(ThinkAt[client] <= time)
	{
		ThinkAt[client] = time + 0.4;
		Bots_FindTarget(client, time);
		if(NotTFBot[client])
			return false;
	}
	
	int target = EntRefToEntIndex(TargetRef[client]);
	if(target == INVALID_ENT_REFERENCE)
		return false;
	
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
	if(!melee && visible && distance < BOT_RANGED_DISTANCE)
	{
		MovedAt[client] = 0.0;
		ChargeSince[client] = 0.0;
		AimedAt[client] = 0.0;
		return false;
	}
	
	// Follow the way to the target
	while(StepAt[client] < StepCount[client])
	{
		float x = Steps[client][StepAt[client]][0] - pos[0];
		float y = Steps[client][StepAt[client]][1] - pos[1];
		if((x * x + y * y) > 900.0 || FloatAbs(Steps[client][StepAt[client]][2] - pos[2]) > 80.0)
		{
			goal = Steps[client][StepAt[client]];
			break;
		}
		
		StepAt[client]++;
	}
	
	Bots_CheckStuck(client, target, pos, distance, time);
	
	float direction[3], move[3];
	SubtractVectors(goal, pos, direction);
	float height = direction[2];
	direction[2] = 0.0;
	float away = NormalizeVector(direction, direction);
	
	if(StepAt[client] >= StepCount[client] && !(visible && distance < BOT_ATTACK_DISTANCE))
	{
		Bots_FollowWall(client, pos, direction, time);
	}
	else
	{
		WallSide[client] = 0.0;
	}
	
	// Walk around what is in the way
	if(DodgeFor[client] > time)
	{
		float side = DodgeSide[client];
		float x = direction[0];
		direction[0] = x * 0.4 - direction[1] * side;
		direction[1] = direction[1] * 0.4 + x * side;
		NormalizeVector(direction, direction);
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
	
	int last = EntRefToEntIndex(TargetRef[client]);
	
	// Try the next best when there's no way to the best
	for(int tries; tries < 3; tries++)
	{
		int target = Bots_PickTarget(client, pos, last, time);
		if(target == -1)
			break;
		
		if(target != last)
			StuckCount[client] = 0;
		
		TargetRef[client] = EntIndexToEntRef(target);
		
		int type = Bots_FindPath(client, target);
		if(type == BotPath_NotTFBot)
		{
			NotTFBot[client] = true;
			Bots_Reset(client);
			return;
		}
		
		if(type != BotPath_NoWay || target > MaxClients)
			return;
		
		UnreachableFor[client][target] = time + 5.0;
	}
	
	StepCount[client] = 0;
	StepAt[client] = 0;
	
	// Walk straight to the nearest when there's no way to anyone
	int target = Bots_PickTarget(client, pos, last, FAR_FUTURE);
	TargetRef[client] = target == -1 ? INVALID_ENT_REFERENCE : EntIndexToEntRef(target);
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
		while(StepCount[client] < BOT_STEPS)
		{
			char number[3][12];
			bool found = true;
			for(int i; i < 3; i++)
			{
				int length = SplitString(FoundPath[pos], " ", number[i], sizeof(number[]));
				if(length == -1)
				{
					found = false;
					break;
				}
				
				pos += length;
			}
			
			if(!found)
				break;
			
			for(int i; i < 3; i++)
			{
				Steps[client][StepCount[client]][i] = StringToFloat(number[i]);
			}
			
			StepCount[client]++;
		}
	}
	else if(FoundType == BotPath_Unknown)
	{
		FoundType = BotPath_NotTFBot;
	}
	
	return FoundType;
}

static void Bots_CheckStuck(int client, int target, const float pos[3], float distance, float time)
{
	if(MovedAt[client] > time)
		return;
	
	if(MovedAt[client] && distance > 100.0 && GetVectorDistance(pos, LastPos[client]) < 25.0)
	{
		StuckCount[client]++;
		JumpFor[client] = time + 0.4;
		
		if(StuckCount[client] > 1)
		{
			DodgeFor[client] = time + 0.6;
			DodgeSide[client] = GetURandomInt() % 2 ? 1.0 : -1.0;
		}
		
		if(StuckCount[client] > 12)
		{
			StuckCount[client] = 0;
			ThinkAt[client] = 0.0;
			if(target <= MaxClients)
				UnreachableFor[client][target] = time + 5.0;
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
 * Turns the direction along a wall or ledge, for when there's no known way
 */
static void Bots_FollowWall(int client, const float pos[3], float direction[3], float time)
{
	float ahead = ArcTangent2(direction[1], direction[0]);
	
	if(!WallSide[client])
	{
		if(Bots_CanWalk(client, pos, ahead))
			return;
		
		// Start on the side that opens up first
		WallSide[client] = GetURandomInt() % 2 ? 1.0 : -1.0;
		WallAngle[client] = 0.0;
		WallSince[client] = time;
		for(float turn = BOT_WALL_TURN; turn < FLOAT_PI; turn += BOT_WALL_TURN)
		{
			bool same = Bots_CanWalk(client, pos, ahead + turn * WallSide[client]);
			if(same || Bots_CanWalk(client, pos, ahead - turn * WallSide[client]))
			{
				if(!same)
					WallSide[client] = -WallSide[client];
				
				break;
			}
		}
	}
	else if((time - WallSince[client]) > BOT_WALL_TIME)
	{
		// Try the other way around
		WallSide[client] = -WallSide[client];
		WallAngle[client] = 0.0;
		WallSince[client] = time;
	}
	
	// Stay close to the wall by first turning back towards it
	float turn = WallAngle[client] - BOT_WALL_TURN * 2.0;
	if(turn < 0.0)
		turn = 0.0;
	
	for(; turn < FLOAT_PI * 1.5; turn += BOT_WALL_TURN)
	{
		if(Bots_CanWalk(client, pos, ahead + turn * WallSide[client]))
			break;
	}
	
	WallAngle[client] = turn;
	if(turn == 0.0)
		WallSide[client] = 0.0;
	
	direction[0] = Cosine(ahead + turn * WallSide[client]);
	direction[1] = Sine(ahead + turn * WallSide[client]);
}

/**
 * If there's room to walk in a direction, with ground at the end that isn't a deep fall
 */
static bool Bots_CanWalk(int client, const float pos[3], float yaw)
{
	float mins[3], maxs[3], start[3], end[3];
	GetClientMins(client, mins);
	GetClientMaxs(client, maxs);
	
	// High enough to jump on
	start = pos;
	start[2] += 45.0;
	maxs[2] -= 45.0;
	
	end = start;
	end[0] += Cosine(yaw) * BOT_WALL_DISTANCE;
	end[1] += Sine(yaw) * BOT_WALL_DISTANCE;
	
	TR_TraceHullFilter(start, end, mins, maxs, MASK_PLAYERSOLID, Bots_TraceFilter, client);
	if(TR_DidHit())
		return false;
	
	start = end;
	end[2] -= BOT_WALL_FALL;
	TR_TraceHullFilter(start, end, mins, maxs, MASK_PLAYERSOLID, Bots_TraceFilter, client);
	return TR_DidHit();
}

/**
 * Holds and lets go of the button of the boss's Super Jump or teleport
 * 
 * @return	If the bot is charging it
 */
static bool Bots_UseMobility(int client, int &buttons, float angles[3], bool visible, float distance, float height, float time)
{
	ConfigMap cfg;
	if(!Client(client).IsBoss || !(cfg = Client(client).Cfg.GetSection("special_mobility")))
		return false;
	
	bool cooldown = true;
	cfg.GetBool("incooldown", cooldown, false);
	if(cooldown)
	{
		ChargeSince[client] = 0.0;
		return false;
	}
	
	int options = 1;
	cfg.GetInt("options", options);
	bool jump = view_as<bool>(options & 1);
	bool teleport = view_as<bool>(options & 2);
	
	if(!ChargeSince[client])
	{
		// A jump only goes towards where the boss is walking, so it needs a clear view
		bool far = distance > BOT_JUMP_DISTANCE;
		if((teleport && far) || (jump && ((far && visible) || height > 100.0 || StuckCount[client] > 3)))
			ChargeSince[client] = time;
		else
			return false;
	}
	
	int button = 11;
	cfg.GetInt("button", button);
	
	float charge = 1.5;
	cfg.GetFloat("charge", charge);
	
	if(button < 0 || charge > 30.0)
	{
		ChargeSince[client] = 0.0;
		return false;
	}
	
	if((time - ChargeSince[client]) < (charge + 0.2))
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
