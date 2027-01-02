/*
	The "targets" section of an ability, which docs/targets.md explains. It chooses players and places, and then the settings
	for groups of players and "where" don't count. In the code it is one more group, Group_Listed
*/

#pragma semicolon 1
#pragma newdecls required

#define KEPT_LATER	"?"	// Remember who is found the next time

enum
{
	State_Ground = (1 << 0),
	State_Air = (1 << 1),
	State_Water = (1 << 2)
}

enum
{
	Who_Enemies = (1 << 0),
	Who_Allies = (1 << 1),
	Who_Boss = (1 << 2),
	Who_Target = (1 << 3),
	Who_Bosses = (1 << 4),
	Who_Minions = (1 << 5),
	Who_Spot = (1 << 6),	// No players, only the spot itself
	Who_RandomSpot = (1 << 7)
}

// By player, as somebody can be in several parts of the section
enum struct Targets
{
	int Part[MAXTF2PLAYERS];	// Number of the first part that found them
	float Away[MAXTF2PLAYERS];	// Distance to the closest spot of that part
}

stock bool HasTargets(ConfigData cfg)
{
	return GetTargetsPart(cfg, 1) != null;
}

// "1", "2" and so on, null after the last one
stock ConfigData GetTargetsPart(ConfigData cfg, int number)
{
	if(!cfg)
		return null;
	
	ConfigData targets = cfg.GetSection("targets");
	if(!targets)
		return null;
	
	char key[8];
	IntToString(number, key, sizeof(key));
	return targets.GetSection(key);
}

// Everyone the section chooses, once each
stock int GetTargets(int client, ConfigData cfg, int players[MAXTF2PLAYERS], Targets found)
{
	for(int i; i < MAXTF2PLAYERS; i++)
	{
		found.Part[i] = 0;
	}
	
	int total;
	ConfigData part;
	for(int number = 1; (part = GetTargetsPart(cfg, number)); number++)
	{
		int some[MAXTF2PLAYERS];
		float away[MAXTF2PLAYERS];
		int count = GetPartTargets(client, part, some, away);
		for(int i; i < count; i++)
		{
			if(found.Part[some[i]])
				continue;
			
			found.Part[some[i]] = number;
			found.Away[some[i]] = away[some[i]];
			players[total++] = some[i];
		}
	}
	return total;
}

// For abilities that are about the boss without the section
stock int GetTargetsOrBoss(int client, ConfigData cfg, int players[MAXTF2PLAYERS])
{
	Targets found;
	if(HasTargets(cfg))
		return GetTargets(client, cfg, players, found);
	
	players[0] = client;
	return 1;
}

// For abilities with groups of their own, which don't count when this is true. Then "found.Part" is above 0 for the chosen players
stock bool FindListed(int client, ConfigData cfg, Targets found)
{
	if(!HasTargets(cfg))
		return false;
	
	int players[MAXTF2PLAYERS];
	GetTargets(client, cfg, players, found);
	return true;
}

// The players of one part, in its order. "away" goes by player
stock int GetPartTargets(int client, ConfigData part, int players[MAXTF2PLAYERS], float away[MAXTF2PLAYERS])
{
	int who = GetWho(part);
	if(!(who & ~(Who_Spot|Who_RandomSpot)))
		return 0;
	
	float spots[MAXTF2PLAYERS][3];
	int users[MAXTF2PLAYERS];
	int amount = GetSpots(client, part, spots, users);
	
	char kept[512];
	part.GetString("kept", kept, sizeof(kept));
	if(kept[0] && !StrEqual(kept, KEPT_LATER))
	{
		int count = ReadKept(kept, players);
		for(int i; i < count; i++)
		{
			away[players[i]] = GetAway(players[i], spots, amount);
		}
		return count;
	}
	
	if(!amount)
		return 0;
	
	char order[16];
	part.GetString("order", order, sizeof(order), "closest");
	
	int team = GetClientTeam(client);
	int marked = GetTarget(client);
	float keys[MAXTF2PLAYERS];
	int count;
	for(int target = 1; target <= MaxClients; target++)
	{
		if(!IsClientInGame(target) || !IsPlayerAlive(target) || !IsWho(client, target, who, team, marked))
			continue;
		
		if(!IsInArea(client, target, part, spots, amount) || !FitsConditions(client, target, part) || IsCoolingDown(GetClientUserId(target), part))
			continue;
		
		away[target] = GetAway(target, spots, amount);
		keys[target] = GetOrderKey(client, target, order, away[target]);
		
		// The lowest first
		int at = count++;
		while(at > 0 && keys[players[at - 1]] > keys[target])
		{
			players[at] = players[at - 1];
			at--;
		}
		players[at] = target;
	}
	
	int first = part.GetInt("skip");
	if(first < 0)
		first = 0;
	
	int most = GetPartCount(part, count);
	int left;
	for(int i = first; i < count && left < most; i++)
	{
		players[left++] = players[i];
	}
	
	if(kept[0] && left)
	{
		int length;
		for(int i; i < left; i++)
		{
			length += FormatEx(kept[length], sizeof(kept) - length, i ? ";%d" : "%d", GetClientUserId(players[i]));
		}
		part.SetString("kept", kept);
	}
	
	for(int i; i < left; i++)
	{
		StartCooldown(GetClientUserId(players[i]), part);
	}
	return left;
}

// What "only if" a player can be chosen: everything about the player, and not about the place. The chance is the last one
stock bool FitsConditions(int client, int target, ConfigData cfg)
{
	return FitsAllButChance(client, target, cfg) && HasLuck(cfg);
}

stock bool FitsAllButChance(int client, int target, ConfigData cfg)
{
	char buffer[128];
	if(cfg.GetString("class", buffer, sizeof(buffer)) && !IsOfClass(target, buffer))
		return false;
	
	if(!FitsHealth(GetClientHealth(target), GetMostHealth(target), cfg))
		return false;
	
	if(cfg.GetString("state", buffer, sizeof(buffer)) && !IsInState(target, buffer))
		return false;
	
	if(cfg.GetString("condition", buffer, sizeof(buffer)) && !HasAnyCondition(target, buffer))
		return false;
	
	if(cfg.GetString("without", buffer, sizeof(buffer)) && HasAnyCondition(target, buffer))
		return false;
	
	if(cfg.GetString("holding", buffer, sizeof(buffer)) && !IsHolding(target, buffer))
		return false;
	
	if(target != client && cfg.GetString("looks at boss", buffer, sizeof(buffer)))
	{
		bool looks = GetLookAngle(target, client) <= cfg.GetFloat("look angle", 45.0);
		if(looks != cfg.GetBool("looks at boss", false))
			return false;
	}
	
	return true;
}

stock bool FitsHealth(int health, int most, ConfigData cfg)
{
	char buffer[16];
	if(cfg.GetString("min health", buffer, sizeof(buffer)) && float(health) < GetHealthLimit(most, buffer))
		return false;
	
	return !cfg.GetString("max health", buffer, sizeof(buffer)) || float(health) <= GetHealthLimit(most, buffer);
}

stock bool HasLuck(ConfigData cfg)
{
	char buffer[16];
	if(!cfg.GetString("chance", buffer, sizeof(buffer)))
		return true;
	
	float chance = StringToFloat(buffer);
	if(StrContains(buffer, "%") != -1)
		chance /= 100.0;
	
	return GetURandomFloat() < chance;
}

// The next of several values with a comma in between. "at" starts at 0. False after the last one
stock bool NextValue(const char[] list, int &at, char[] value, int length)
{
	while(list[at])
	{
		int size = SplitString(list[at], ",", value, length);
		if(size == -1)
		{
			strcopy(value, length, list[at]);
			at += strlen(list[at]);
		}
		else
		{
			at += size;
		}
		
		TrimString(value);
		if(value[0])
			return true;
	}
	return false;
}

stock bool IsOfClass(int target, const char[] list)
{
	char value[16];
	int at;
	while(NextValue(list, at, value, sizeof(value)))
	{
		for(int i; value[i]; i++)
		{
			value[i] = CharToLower(value[i]);
		}
		
		TFClassType class = TF2_GetClass(value);
		if(class == TFClass_Unknown)
			LogError("[Boss] '%s' is not a choice for \"class\"", value);
		else if(class == TF2_GetPlayerClass(target))
			return true;
	}
	return false;
}

// "50%" is half of the most
stock float GetHealthLimit(int most, const char[] value)
{
	float limit = StringToFloat(value);
	return StrContains(value, "%") == -1 ? limit : float(most) * limit / 100.0;
}

// Without overheal
stock int GetMostHealth(int target)
{
	BossData boss = FF2R_GetBossData(target);
	return boss ? boss.MaxHealth : GetEntProp(GetPlayerResourceEntity(), Prop_Send, "m_iMaxHealth", _, target);
}

stock bool IsInState(int target, const char[] list)
{
	static const char Names[][] = { "ground", "air", "water" };
	
	int state = State_Air;
	if(GetEntProp(target, Prop_Send, "m_nWaterLevel") > 1)
		state = State_Water;
	else if(GetEntityFlags(target) & FL_ONGROUND)
		state = State_Ground;
	
	return (GetChoices(list, Names, sizeof(Names), "state") & state) != 0;
}

stock bool HasAnyCondition(int target, const char[] list)
{
	char value[16];
	int at;
	while(NextValue(list, at, value, sizeof(value)))
	{
		int condition;
		if(!StringToIntEx(value, condition) || condition < 0)
			LogError("[Boss] '%s' is not the number of a condition", value);
		else if(TF2_IsPlayerInCondition(target, view_as<TFCond>(condition)))
			return true;
	}
	return false;
}

stock bool IsHolding(int target, const char[] list)
{
	static const char Names[][] = { "primary", "secondary", "melee", "other" };
	
	int choices = GetChoices(list, Names, sizeof(Names), "holding");
	int weapon = GetEntPropEnt(target, Prop_Send, "m_hActiveWeapon");
	if(weapon == -1)
		return false;
	
	int slot;
	while(slot < 3 && GetPlayerWeaponSlot(target, slot) != weapon)
	{
		slot++;
	}
	return (choices & (1 << slot)) != 0;
}

// Values with a comma in between as bits, in the order of their names
stock int GetChoices(const char[] list, const char[][] names, int amount, const char[] setting)
{
	char value[16];
	int at, choices;
	while(NextValue(list, at, value, sizeof(value)))
	{
		int name;
		while(name < amount && !StrEqual(value, names[name], false))
		{
			name++;
		}
		
		if(name < amount)
			choices |= 1 << name;
		else
			LogError("[Boss] '%s' is not a choice for \"%s\"", value, setting);
	}
	return choices;
}

// If "cooldown" of a part still goes on for a userid, or the reference of an entity. Not within the same tick, as abilities can ask more than once who is chosen
stock bool IsCoolingDown(int id, ConfigData part)
{
	float cooldown = part.GetFloat("cooldown");
	if(cooldown <= 0.0)
		return false;
	
	char key[24];
	FormatEx(key, sizeof(key), "chosen %d", id);
	int ticks = GetGameTickCount() - part.GetInt(key, -RoundToCeil(cooldown / GetTickInterval()));
	return ticks > 0 && float(ticks) * GetTickInterval() < cooldown;
}

stock void StartCooldown(int id, ConfigData part)
{
	if(part.GetFloat("cooldown") <= 0.0)
		return;
	
	char key[24];
	FormatEx(key, sizeof(key), "chosen %d", id);
	part.SetInt(key, GetGameTickCount());
}

stock int GetWho(ConfigData part)
{
	static const char Names[][] = { "enemies", "allies", "boss", "target", "other bosses", "minions", "spot", "random spot" };
	
	char buffer[96];
	part.GetString("who", buffer, sizeof(buffer), "enemies");
	return GetChoices(buffer, Names, sizeof(Names), "who");
}

stock bool IsWho(int client, int target, int who, int team, int marked)
{
	if((who & Who_Target) && target == marked)
		return true;
	
	if(target == client)
		return (who & Who_Boss) != 0;
	
	if(who & (GetClientTeam(target) == team ? Who_Allies : Who_Enemies))
		return true;
	
	return ((who & Who_Bosses) && FF2R_GetBossData(target)) || ((who & Who_Minions) && FF2R_GetClientMinion(target));
}

// How many of these players a part takes at most
stock int GetPartCount(ConfigData part, int count)
{
	char buffer[16];
	if(!part.GetString("count", buffer, sizeof(buffer)))
		return count;
	
	float most = StringToFloat(buffer);
	if(most <= 0.0)
		return count;
	
	return StrContains(buffer, "%") == -1 ? RoundToFloor(most) : RoundToCeil(float(count) * most / 100.0);
}

stock float GetOrderKey(int client, int target, const char[] order, float away)
{
	if(StrEqual(order, "closest", false))
		return away;
	
	if(StrEqual(order, "farthest", false))
		return -away;
	
	if(StrEqual(order, "random", false))
		return GetURandomFloat();
	
	if(StrEqual(order, "crosshair", false))
		return target == client ? 360.0 : GetLookAngle(client, target);
	
	if(StrEqual(order, "lowest health", false))
		return float(GetClientHealth(target));
	
	if(StrEqual(order, "highest health", false))
		return -float(GetClientHealth(target));
	
	if(StrEqual(order, "most damage", false))
	{
		int damage;
		FF2R_GetClientScore(target, damage);
		return -float(damage);
	}
	
	LogError("[Boss] '%s' is not a choice for \"order\"", order);
	return away;
}

stock float GetAway(int target, const float spots[MAXTF2PLAYERS][3], int amount)
{
	float pos[3];
	GetClientAbsOrigin(target, pos);
	return GetAwayFrom(pos, spots, amount);
}

stock float GetAwayFrom(const float pos[3], const float spots[MAXTF2PLAYERS][3], int amount)
{
	float closest = NO_LIMIT;
	for(int i; i < amount; i++)
	{
		float distance = GetVectorDistance(pos, spots[i]);
		if(distance < closest)
			closest = distance;
	}
	return closest;
}

stock bool IsInArea(int client, int target, ConfigData part, const float spots[MAXTF2PLAYERS][3], int amount)
{
	float feet[3], eyes[3];
	GetClientAbsOrigin(target, feet);
	GetClientEyePosition(target, eyes);
	return IsNearSpot(feet, part, spots, amount) && (target == client || IsInView(client, feet, eyes, eyes, part));
}

stock bool IsNearSpot(const float pos[3], ConfigData part, const float spots[MAXTF2PLAYERS][3], int amount)
{
	float most = GetMaxDistance(part);
	float least = part.GetFloat("min distance");
	float height = part.GetFloat("height");
	
	bool inside;
	for(int i; i < amount && !inside; i++)
	{
		float distance = GetVectorDistance(pos, spots[i]);
		inside = distance <= most && distance >= least && (height <= 0.0 || FloatAbs(pos[2] - spots[i][2]) <= height);
	}
	return inside;
}

// For something that goes from "bottom" to "top", with "middle" as the point that the boss has to see
stock bool IsInView(int client, const float bottom[3], const float top[3], const float middle[3], ConfigData part)
{
	float angle = part.GetFloat("angle");
	if(angle > 0.0 && GetLookAngleTo(client, middle) >= angle)
		return false;
	
	float width = part.GetFloat("width");
	if(width > 0.0 && !IsInLine(client, bottom, top, width))
		return false;
	
	return !part.GetBool("visible", false) || !IsBehindWall(client, middle);
}

// Only the map counts. HasClearView stops at the first door or object, and then misses a wall behind it
stock bool IsBehindWall(int client, const float pos2[3])
{
	float pos1[3];
	GetClientEyePosition(client, pos1);
	Handle trace = TR_TraceRayFilterEx(pos1, pos2, MASK_SOLID_BRUSHONLY, RayType_EndPoint, TraceRay_OnlyMap);
	bool blocked = TR_DidHit(trace);
	delete trace;
	return blocked;
}

stock bool TraceRay_OnlyMap(int entity, int mask)
{
	return !entity;
}

// How many degrees a player is off from where the boss looks
stock float GetLookAngle(int client, int target)
{
	float pos[3];
	GetClientEyePosition(target, pos);
	return GetLookAngleTo(client, pos);
}

stock float GetLookAngleTo(int client, const float pos[3])
{
	float eyes[3], ang[3], dir[3], to[3];
	GetClientEyePosition(client, eyes);
	GetClientEyeAngles(client, ang);
	GetAngleVectors(ang, dir, NULL_VECTOR, NULL_VECTOR);
	SubtractVectors(pos, eyes, to);
	NormalizeVector(to, to);
	
	float dot = GetVectorDotProduct(dir, to);
	if(dot > 1.0)
		dot = 1.0;
	else if(dot < -1.0)
		dot = -1.0;
	
	return RadToDeg(ArcCosine(dot));
}

// In a line of this width in front of the boss. Any part of a body counts, from the feet to the eyes
stock bool IsInLine(int client, const float bottom[3], const float top[3], float width)
{
	float start[3], feet[3], body[3], ang[3], dir[3];
	GetClientEyePosition(client, start);
	GetClientEyeAngles(client, ang);
	GetAngleVectors(ang, dir, NULL_VECTOR, NULL_VECTOR);
	SubtractVectors(top, bottom, body);
	SubtractVectors(bottom, start, feet);
	
	// "part" goes from 0.0 at the feet to 1.0 at the eyes. Only the parts in front of the boss count
	float along = GetVectorDotProduct(feet, dir);
	float rise = GetVectorDotProduct(body, dir);
	float low, high = 1.0;
	if(rise > 0.0 && along < 0.0)
		low = -along / rise;
	else if(rise < 0.0 && along + rise < 0.0)
		high = -along / rise;
	
	if(low > high || (along <= 0.0 && along + rise <= 0.0))
		return false;
	
	// The part that is the closest to the middle of the line
	float part = low;
	float square = GetVectorDotProduct(body, body) - rise * rise;
	if(square > 0.0001)
		part = (along * rise - GetVectorDotProduct(feet, body)) / square;
	
	if(part < low)
		part = low;
	else if(part > high)
		part = high;
	
	float pos[3];
	for(int i; i < 3; i++)
	{
		pos[i] = feet[i] + body[i] * part - dir[i] * (along + rise * part);
	}
	return GetVectorLength(pos) <= width / 2.0;
}

// The middle of the area, several when it is around each player of a group. "users" is 0 for a place that stays where it is
stock int GetSpots(int client, ConfigData part, float spots[MAXTF2PLAYERS][3], int users[MAXTF2PLAYERS])
{
	char around[16];
	part.GetString("around", around, sizeof(around), "boss");
	
	char buffer[16];
	float limit = part.GetString("around distance", buffer, sizeof(buffer)) ? StringToFloat(buffer) : NO_LIMIT;
	
	float forwards = part.GetFloat("forward");
	float right = part.GetFloat("right");
	float up = part.GetFloat("up");
	bool moved = forwards || right || up;
	
	if(StrEqual(around, "look", false))
	{
		GetLookPlace(client, spots[0], limit);
		if(moved)
			MoveSpot(client, spots[0], forwards, right, up);
		
		users[0] = 0;
		return 1;
	}
	
	int group;
	while(group < Group_Listed && !StrEqual(around, GroupNames[group], false))
	{
		group++;
	}
	
	if(group == Group_Listed)
	{
		LogError("[Boss] '%s' is not a choice for \"around\"", around);
		return 0;
	}
	
	int players[MAXTF2PLAYERS], count;
	char kept[16];
	if(group == Group_Random)
		part.GetString("kept around", kept, sizeof(kept));
	
	if(kept[0] && !StrEqual(kept, KEPT_LATER))
	{
		count = ReadKept(kept, players);
	}
	else
	{
		count = GetGroupWithin(client, group, limit, 0.0, players);
		
		// Abilities find their target at any distance, but a spot has a limit
		if(group == Group_Target && count)
		{
			float pos1[3], pos2[3];
			GetClientAbsOrigin(client, pos1);
			GetClientAbsOrigin(players[0], pos2);
			if(GetVectorDistance(pos1, pos2) > limit)
				count = 0;
		}
		
		if(kept[0] && count)
		{
			IntToString(GetClientUserId(players[0]), kept, sizeof(kept));
			part.SetString("kept around", kept);
		}
	}
	
	for(int i; i < count; i++)
	{
		GetClientAbsOrigin(players[i], spots[i]);
		if(moved)
			MoveSpot(players[i], spots[i], forwards, right, up);
		
		users[i] = moved ? 0 : GetClientUserId(players[i]);
	}
	return count;
}

// Seen from the way a player looks, but not through walls
stock void MoveSpot(int client, float pos[3], float forwards, float right, float up)
{
	float ang[3], dir[3], side[3], move[3];
	GetClientEyeAngles(client, ang);
	ang[0] = 0.0;
	ang[2] = 0.0;
	GetAngleVectors(ang, dir, side, NULL_VECTOR);
	for(int i; i < 3; i++)
	{
		move[i] = dir[i] * forwards + side[i] * right;
	}
	move[2] += up;
	SlideSpot(pos, move);
}

stock void SlideSpot(float pos[3], const float move[3])
{
	float start[3], end[3];
	start = pos;
	start[2] += 20.0;	// Over small steps
	AddVectors(start, move, end);
	Handle trace = TR_TraceRayFilterEx(start, end, MASK_SOLID_BRUSHONLY, RayType_EndPoint, TraceRay_NoPlayers);
	if(TR_DidHit(trace))
	{
		float normal[3];
		TR_GetEndPosition(end, trace);
		TR_GetPlaneNormal(trace, normal);
		ScaleVector(normal, 20.0);
		AddVectors(end, normal, end);
	}
	delete trace;
	pos = end;
	pos[2] -= 20.0;
}

// On the ground below a place, if there is any
stock void DropSpot(float pos[3])
{
	float start[3];
	start = pos;
	start[2] += 20.0;
	Handle trace = TR_TraceRayFilterEx(start, view_as<float>({90.0, 0.0, 0.0}), MASK_PLAYERSOLID_BRUSHONLY, RayType_Infinite, TraceRay_NoPlayers);
	if(TR_DidHit(trace))
		TR_GetEndPosition(pos, trace);
	
	delete trace;
}

// For abilities that a player sets off: if that player fits "only if", a section with the same settings as a part of "targets".
// True without it. Settings about several players don't count, such as "count" and "order".
// "unlucky" says if only "chance" is why the player doesn't fit, for an ability that asks again and again
stock bool FitsOnlyIf(int client, int target, ConfigData cfg, bool &unlucky = false)
{
	unlucky = false;
	ConfigData part = cfg.GetSection("only if");
	if(!part)
		return true;
	
	char buffer[4];
	if(part.GetString("who", buffer, sizeof(buffer)) && !IsWho(client, target, GetWho(part), GetClientTeam(client), GetTarget(client)))
		return false;
	
	float spots[MAXTF2PLAYERS][3];
	int users[MAXTF2PLAYERS];
	int amount = GetSpots(client, part, spots, users);
	if(!amount || !IsInArea(client, target, part, spots, amount) || IsCoolingDown(GetClientUserId(target), part) || !FitsAllButChance(client, target, part))
		return false;
	
	unlucky = !HasLuck(part);
	return !unlucky;
}

// Call it when the ability activates, for "cooldown" in that section
stock void StartOnlyIf(int target, ConfigData cfg)
{
	ConfigData part = cfg.GetSection("only if");
	if(part)
		StartCooldown(GetClientUserId(target), part);
}

// For abilities that are about buildings or packs. Leaves only those of the list that the section chooses, in its order.
// "who" is whose building it is. Settings about a player don't count, such as "class"
stock void ChooseEntities(int client, ConfigData cfg, ArrayList list)
{
	ArrayList left = new ArrayList();
	ConfigData part;
	for(int number = 1; (part = GetTargetsPart(cfg, number)); number++)
	{
		ChoosePartEntities(client, part, list, left);
	}
	
	list.Clear();
	for(int i; i < left.Length; i++)
	{
		list.Push(left.Get(i));
	}
	delete left;
}

stock void ChoosePartEntities(int client, ConfigData part, ArrayList list, ArrayList left)
{
	float spots[MAXTF2PLAYERS][3];
	int users[MAXTF2PLAYERS];
	int amount = GetSpots(client, part, spots, users);
	if(!amount)
		return;
	
	char order[16];
	part.GetString("order", order, sizeof(order), "closest");
	
	int who = GetWho(part);
	ArrayList found = new ArrayList(2);	// What to sort them by, and the entity
	for(int i; i < list.Length; i++)
	{
		int entity = list.Get(i);
		if(!IsWhose(client, entity, who))
			continue;
		
		float bottom[3], top[3], middle[3], maxs[3];
		GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", bottom);
		GetEntPropVector(entity, Prop_Send, "m_vecMaxs", maxs);
		top = bottom;
		top[2] += maxs[2];
		middle = bottom;
		middle[2] += maxs[2] / 2.0;
		if(!IsNearSpot(bottom, part, spots, amount) || !IsInView(client, bottom, top, middle, part))
			continue;
		
		int health = GetEntProp(entity, Prop_Data, "m_iHealth");
		if(!FitsHealth(health, GetEntProp(entity, Prop_Data, "m_iMaxHealth"), part) || !HasLuck(part) || IsCoolingDown(EntIndexToEntRef(entity), part))
			continue;
		
		float key = GetAwayFrom(bottom, spots, amount);
		if(StrEqual(order, "farthest", false))
			key = -key;
		else if(StrEqual(order, "random", false))
			key = GetURandomFloat();
		else if(StrEqual(order, "crosshair", false))
			key = GetLookAngleTo(client, middle);
		else if(StrEqual(order, "lowest health", false))
			key = float(health);
		else if(StrEqual(order, "highest health", false))
			key = -float(health);
		
		int index = found.Push(key);
		found.Set(index, entity, 1);
	}
	
	found.Sort(Sort_Ascending, Sort_Float);
	
	int first = part.GetInt("skip");
	if(first < 0)
		first = 0;
	
	int most = GetPartCount(part, found.Length);
	for(int i = first; i < found.Length && i - first < most; i++)
	{
		int entity = found.Get(i, 1);
		StartCooldown(EntIndexToEntRef(entity), part);
		if(left.FindValue(entity) == -1)
			left.Push(entity);
	}
	delete found;
}

// Something without a builder goes by its team, and packs are nobody's
stock bool IsWhose(int client, int entity, int who)
{
	if(!HasEntProp(entity, Prop_Send, "m_hBuilder"))
		return true;
	
	int builder = GetEntPropEnt(entity, Prop_Send, "m_hBuilder");
	if(builder > 0 && builder <= MaxClients)
		return IsWho(client, builder, who, GetClientTeam(client), GetTarget(client));
	
	return (who & (GetEntProp(entity, Prop_Send, "m_iTeamNum") == GetClientTeam(client) ? Who_Allies : Who_Enemies)) != 0;
}

// Every place the section chooses: spots and players
stock ArrayList GetTargetPlaces(int client, ConfigData cfg)
{
	ArrayList places = new ArrayList(sizeof(Spot));
	bool had[MAXTF2PLAYERS];
	ConfigData part;
	for(int number = 1; (part = GetTargetsPart(cfg, number)); number++)
	{
		int who = GetWho(part);
		if(who & (Who_Spot|Who_RandomSpot))
		{
			float spots[MAXTF2PLAYERS][3];
			int users[MAXTF2PLAYERS];
			int amount = GetSpots(client, part, spots, users);
			
			char around[8];
			part.GetString("around", around, sizeof(around));
			bool look = StrEqual(around, "look", false);
			for(int i; i < amount && (who & Who_Spot); i++)
			{
				Spot place;
				place.User = users[i];
				place.Pos = spots[i];
				if(look)
					place.Look = number;
				
				places.PushArray(place);
			}
			
			for(int i = amount && (who & Who_RandomSpot) ? GetPartCount(part, 1) : 0; i > 0; i--)
			{
				Spot place;
				place.Pos = spots[GetURandomInt() % amount];
				
				float most = part.GetFloat("distance");
				float least = part.GetFloat("min distance");
				if(most > least)
				{
					// As many near the edge as in the middle, for the same space
					float away = SquareRoot(GetRandomFloat(least * least, most * most));
					float turn = GetRandomFloat(0.0, 2.0 * FLOAT_PI);
					float move[3];
					move[0] = Cosine(turn) * away;
					move[1] = Sine(turn) * away;
					SlideSpot(place.Pos, move);
					DropSpot(place.Pos);
				}
				places.PushArray(place);
			}
		}
		
		int players[MAXTF2PLAYERS];
		float away[MAXTF2PLAYERS];
		int count = GetPartTargets(client, part, players, away);
		for(int i; i < count; i++)
		{
			if(had[players[i]])
				continue;
			
			had[players[i]] = true;
			
			Spot place;
			place.User = GetClientUserId(players[i]);
			GetClientAbsOrigin(players[i], place.Pos);
			places.PushArray(place);
		}
	}
	return places;
}

// For abilities that go to one place, which is the first. The boss is no place to go to
stock bool GetOnePlace(int client, ConfigData cfg, Spot place)
{
	ArrayList places = GetTargetPlaces(client, cfg);
	bool found;
	for(int i; i < places.Length && !found; i++)
	{
		places.GetArray(i, place);
		found = place.User != GetClientUserId(client);
	}
	delete places;
	return found;
}

// The spot where the boss looks now, for a place that had "Look"
stock void LookAgain(int client, ConfigData cfg, Spot place)
{
	ConfigData part = place.Look ? GetTargetsPart(cfg, place.Look) : null;
	if(!part)
		return;
	
	float spots[MAXTF2PLAYERS][3];
	int users[MAXTF2PLAYERS];
	if(GetSpots(client, part, spots, users))
		place.Pos = spots[0];
}

stock bool KeepsPlayers(ConfigData part)
{
	char order[16], count[16], chance[16];
	part.GetString("order", order, sizeof(order));
	return part.GetBool("keep", false) || part.GetString("chance", chance, sizeof(chance)) || (StrEqual(order, "random", false) && part.GetString("count", count, sizeof(count)));
}

// For abilities that look for players again and again: choices at random are made once, and with "keep" all of them.
// Call it each time such an ability starts
stock void StartTargets(ConfigData cfg)
{
	ConfigData part;
	for(int number = 1; (part = GetTargetsPart(cfg, number)); number++)
	{
		part.SetString("kept around", KEPT_LATER);
		
		// ContinueTargets also keeps them with only a cooldown, and those of the last time have to wait
		char kept[2];
		if(KeepsPlayers(part) || part.GetString("kept", kept, sizeof(kept)))
			part.SetString("kept", KEPT_LATER);
	}
}

// The same for abilities that always run. They choose again once nobody is left. Their players stay with a cooldown,
// or it would take them away right after they were chosen
stock void ContinueTargets(ConfigData cfg)
{
	ConfigData part;
	for(int number = 1; (part = GetTargetsPart(cfg, number)); number++)
	{
		char kept[512];
		int players[MAXTF2PLAYERS];
		part.GetString("kept around", kept, sizeof(kept));
		if(!ReadKept(kept, players))
			part.SetString("kept around", KEPT_LATER);
		
		part.GetString("kept", kept, sizeof(kept));
		if((KeepsPlayers(part) || part.GetFloat("cooldown") > 0.0) && !ReadKept(kept, players))
			part.SetString("kept", KEPT_LATER);
	}
}

// Those who are still alive
stock int ReadKept(const char[] kept, int players[MAXTF2PLAYERS])
{
	char list[MAXTF2PLAYERS][12];
	int amount = ExplodeString(kept, ";", list, sizeof(list), sizeof(list[]));
	int count;
	for(int i; i < amount; i++)
	{
		int client = GetClientOfUserId(StringToInt(list[i]));
		if(client && IsClientInGame(client) && IsPlayerAlive(client))
			players[count++] = client;
	}
	return count;
}

// If a group gets something, for abilities with an amount for each group. It can still be zero
stock bool HasAmount(ConfigData cfg, int group)
{
	if(HasTargets(cfg))
		return group == Group_Listed;
	
	char buffer[8];
	return group != Group_Listed && cfg.GetString(GroupNames[group], buffer, sizeof(buffer));
}

// GetGroup for abilities with an amount for each group
stock int GetAmountGroup(int client, int group, ConfigData cfg, int players[MAXTF2PLAYERS], Targets found)
{
	return group == Group_Listed ? GetTargets(client, cfg, players, found) : GetGroup(client, group, cfg, players);
}

// What a player of such a group gets: "amount" of their part of the section, or the setting of the group
stock int GetAmount(ConfigData cfg, int group, int player, Targets found, char[] buffer, int length)
{
	if(group != Group_Listed)
		return cfg.GetString(GroupNames[group], buffer, length);
	
	return GetTargetsPart(cfg, found.Part[player]).GetString("amount", buffer, length);
}
