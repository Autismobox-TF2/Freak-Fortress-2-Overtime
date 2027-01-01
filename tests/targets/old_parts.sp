// The functions of main, to compare with
#define Group_MAX_OLD 7
#define OLD_LOOK 7
stock bool Old_IsChosen(ConfigData cfg, int group, int usual)
{
	char buffer[8];
	bool any;
	for(int i; i < Group_MAX_OLD; i++)
	{
		if(cfg.GetString(GroupNames[i], buffer, sizeof(buffer)) && cfg.GetBool(GroupNames[i], false))
			any = true;
	}
	
	return any ? cfg.GetBool(GroupNames[group], false) : (group == usual && !cfg.GetString(GroupNames[group], buffer, sizeof(buffer)));
}

stock float Old_GetMaxDistance(ConfigData cfg)
{
	char buffer[16];
	return cfg.GetString("distance", buffer, sizeof(buffer)) ? StringToFloat(buffer) : NO_LIMIT;
}

stock int Old_GetGroup(int client, int group, ConfigData cfg, int players[MAXTF2PLAYERS], bool aimed = true)
{
	return Old_GetGroupWithin(client, group, cfg ? Old_GetMaxDistance(cfg) : NO_LIMIT, cfg && aimed ? cfg.GetFloat("angle") : 0.0, players);
}

stock int Old_GetGroupWithin(int client, int group, float distance, float angle, int players[MAXTF2PLAYERS])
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
			count = Old_GetGroupWithin(client, Group_Enemies, distance, angle, players);
			if(count > 1)
			{
				players[0] = players[Old_GetNearest(client, players, count)];
				count = 1;
			}
		}
		case Group_Random:
		{
			count = Old_GetGroupWithin(client, Group_Enemies, distance, angle, players);
			if(count > 1)
			{
				players[0] = players[GetURandomInt() % count];
				count = 1;
			}
		}
		default:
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
				if(GetVectorDistance(pos1, pos2, true) <= distance && (angle <= 0.0 || Old_LooksAt(client, target, angle)))
					players[count++] = target;
			}
		}
	}
	return count;
}

stock int Old_GetNearest(int client, const int[] players, int count)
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

stock int Old_GetOnePlayer(int client, ConfigData cfg)
{
	int players[MAXTF2PLAYERS];
	for(int group = Group_Target; group < Group_MAX_OLD; group++)
	{
		if(!Old_IsChosen(cfg, group, Group_Target))
			continue;
		
		int count = Old_GetGroup(client, group, cfg, players);
		if(count)
			return players[GetURandomInt() % count];
	}
	return 0;
}

stock int Old_GetWhere(ConfigData cfg)
{
	char buffer[16];
	if(!cfg.GetString("where", buffer, sizeof(buffer)))
		return -1;
	
	if(StrEqual(buffer, "look", false))
		return OLD_LOOK;
	
	for(int group; group < Group_MAX_OLD; group++)
	{
		if(StrEqual(buffer, GroupNames[group], false))
			return group;
	}
	
	LogError("[Boss] '%s' is not a place for \"where\"", buffer);
	return -1;
}

stock float Old_GetWhereDistance(ConfigData cfg)
{
	char buffer[16];
	return cfg.GetString("where distance", buffer, sizeof(buffer)) ? StringToFloat(buffer) : NO_LIMIT;
}

stock ArrayList Old_GetPlaces(int client, ConfigData cfg)
{
	int where = Old_GetWhere(cfg);
	if(where == -1)
		return null;
	
	ArrayList places = new ArrayList(sizeof(Spot));
	Spot place;
	if(where == OLD_LOOK)
	{
		float ang[3], normal[3];
		GetClientEyePosition(client, place.Pos);
		GetClientEyeAngles(client, ang);
		
		Handle trace = TR_TraceRayFilterEx(place.Pos, ang, MASK_SHOT, RayType_Infinite, TraceRay_NoPlayers);
		TR_GetEndPosition(place.Pos, trace);
		TR_GetPlaneNormal(trace, normal);
		delete trace;
		
		// Off a wall or ceiling, so it isn't inside of it
		if(normal[2] < 0.7)
		{
			ScaleVector(normal, 30.0);
			AddVectors(place.Pos, normal, place.Pos);
		}
		places.PushArray(place);
		return places;
	}
	
	int players[MAXTF2PLAYERS];
	int count = Old_GetGroupWithin(client, where, Old_GetWhereDistance(cfg), 0.0, players);
	for(int i; i < count; i++)
	{
		place.User = GetClientUserId(players[i]);
		place.Get(place.Pos);
		places.PushArray(place);
	}
	return places;
}

stock bool Old_LooksAt(int client, int target, float angle)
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
	
	GetClientEyePosition(target, pos2);
	Handle trace = TR_TraceRayFilterEx(pos1, pos2, MASK_SOLID_BRUSHONLY, RayType_EndPoint, TraceRay_NoPlayers);
	bool blocked = TR_DidHit(trace) && !TR_GetEntityIndex(trace);
	delete trace;
	return !blocked;
}
