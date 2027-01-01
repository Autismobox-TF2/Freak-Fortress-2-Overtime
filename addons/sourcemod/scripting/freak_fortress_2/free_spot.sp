/*
	A place for a player who gets teleported, so that they don't get stuck in a wall, a ceiling or a building. Bigger bosses don't fit everywhere a normal player stands

	bool FindFreeSpot(int client, const float pos[3], float spot[3])
	bool FindFreeSpotForSize(float size, const float pos[3], float spot[3])
	void FindFreeSpotOrSame(int client, const float pos[3], float spot[3])
	bool TouchesPlayerAt(int client, const float pos[3], int other)
	bool IsInsideEnemy(int client)

	Players don't count as in the way, so abilities that land in one still have to let both walk out. The player has to crouch when they arrive
*/

#pragma semicolon 1
#pragma newdecls required

#define FREE_SPOT_STEP	8.0
#define FREE_SPOT_STEPS	16	// Up to 128 units to the side
#define FREE_SPOT_EYES	20.0	// Above the feet, and inside of everyone, even tiny players
#define FREE_SPOT_DROP	72.0	// How much lower the floor may be
#define MAX_ROOM_TRIES	6	// Players without room that a teleport looks at. Each takes up to 20 ms

// The place itself when the player fits there, or else the closest one around it. Returns false if there is none
stock bool FindFreeSpot(int client, const float pos[3], float spot[3])
{
	return FindFreeSpotForSize(GetEntPropFloat(client, Prop_Send, "m_flModelScale"), pos, spot);
}

bool FindFreeSpotForSize(float size, const float pos[3], float spot[3])
{
	// The box of a crouching player. The game makes it as big as the model
	float mins[3] = {-24.0, -24.0, 0.0};
	float maxs[3] = {24.0, 24.0, 62.0};
	ScaleVector(mins, size);
	ScaleVector(maxs, size);
	
	spot = pos;
	if(FreeSpot_Fits(spot, mins, maxs))
		return true;
	
	// Not right against a wall, where a rounded number can already be in it
	mins[0] -= 0.5;
	mins[1] -= 0.5;
	maxs[0] += 0.5;
	maxs[1] += 0.5;
	maxs[2] += 0.5;
	
	static const float heights[] = {0.0, 18.0, -18.0, 36.0, -36.0, 54.0, -54.0};
	float floor = FreeSpot_Floor(pos);
	
	for(int step; step <= FREE_SPOT_STEPS; step++)
	{
		for(int side; side < 9; side++)
		{
			// The middle only has other heights, and comes first
			if((side == 4) != (step == 0))
				continue;
			
			for(int i; i < sizeof(heights); i++)
			{
				spot[0] = pos[0] + (side / 3 - 1) * step * FREE_SPOT_STEP;
				spot[1] = pos[1] + (side % 3 - 1) * step * FREE_SPOT_STEP;
				spot[2] = pos[2] + heights[i];
				
				if(FreeSpot_Reaches(pos, spot) && FreeSpot_Fits(spot, mins, maxs) && FreeSpot_Floor(spot) > floor - FREE_SPOT_DROP)
					return true;
			}
		}
	}
	
	return false;
}

// For who has to go there anyway
stock void FindFreeSpotOrSame(int client, const float pos[3], float spot[3])
{
	if(!FindFreeSpot(client, pos, spot))
		spot = pos;
}

// If the player would be in this other one at a place. The game also makes their boxes as big as their models
stock bool TouchesPlayerAt(int client, const float pos[3], int other)
{
	float size = GetEntPropFloat(client, Prop_Send, "m_flModelScale");
	float size2 = GetEntPropFloat(other, Prop_Send, "m_flModelScale");
	float reach = 24.0 * (size + size2) + 1.0;
	
	float pos2[3];
	GetClientAbsOrigin(other, pos2);
	return FloatAbs(pos[0] - pos2[0]) < reach && FloatAbs(pos[1] - pos2[1]) < reach && pos[2] < pos2[2] + 83.0 * size2 && pos2[2] < pos[2] + 83.0 * size;
}

stock bool IsInsideEnemy(int client)
{
	float pos[3];
	GetClientAbsOrigin(client, pos);
	int team = GetClientTeam(client);
	for(int target = 1; target <= MaxClients; target++)
	{
		if(target != client && IsClientInGame(target) && IsPlayerAlive(target) && GetClientTeam(target) != team && TouchesPlayerAt(client, pos, target))
			return true;
	}
	return false;
}

static bool FreeSpot_Fits(float pos[3], const float mins[3], const float maxs[3])
{
	TR_TraceHullFilter(pos, pos, mins, maxs, MASK_PLAYERSOLID, FreeSpot_TraceBox);
	return !TR_DidHit() && !TR_PointOutsideWorld(pos);
}

// Not on the other side of a wall, or of the door of a spawn room
static bool FreeSpot_Reaches(const float from[3], const float to[3])
{
	float start[3], end[3];
	start = from;
	end = to;
	start[2] += FREE_SPOT_EYES;
	end[2] += FREE_SPOT_EYES;
	TR_TraceRayFilter(start, end, MASK_PLAYERSOLID|CONTENTS_TEAM1|CONTENTS_TEAM2, RayType_EndPoint, FreeSpot_TraceLine);
	return !TR_DidHit();
}

// Not over a pit
static float FreeSpot_Floor(const float pos[3])
{
	float start[3], end[3];
	start = pos;
	start[2] += FREE_SPOT_EYES;
	end = start;
	end[2] -= 8192.0;
	TR_TraceRayFilter(start, end, MASK_PLAYERSOLID, RayType_EndPoint, FreeSpot_TraceLine);
	TR_GetEndPosition(end);
	return end[2];
}

static bool FreeSpot_TraceBox(int entity, int mask)
{
	return FreeSpot_Blocks(entity, false);
}

static bool FreeSpot_TraceLine(int entity, int mask)
{
	return FreeSpot_Blocks(entity, true);
}

static bool FreeSpot_Blocks(int entity, bool line)
{
	if(entity < 1)
		return true;
	
	if(entity <= MaxClients)
		return false;
	
	char classname[32];
	GetEntityClassname(entity, classname, sizeof(classname));
	if(!StrContains(classname, "func_respawnroomvis"))	// Stops only one team
		return line;
	
	if(!StrContains(classname, "obj_"))
		return !line;
	
	// Things that players walk through, such as ammo, dropped weapons and projectiles
	switch(GetEntProp(entity, Prop_Data, "m_CollisionGroup"))
	{
		case 1, 2, 11, 13, 20, 24, 27:
			return false;
	}
	
	return true;
}
