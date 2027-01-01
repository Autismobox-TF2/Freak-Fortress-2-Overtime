/*
	"rage_teleport_aim" with "targets", when the boss has no room at the first player
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_teleport_room()
{
	AddStep(Step_TeleportRoom);
}

static bool Step_TeleportRoom()
{
	// The farthest enemy goes outside of the map, where nobody fits
	int first = FindEnemy();
	float old[3], pos[3], other[3];
	GetClientAbsOrigin(first, old);
	pos = old;
	pos[2] = 15000.0;
	Check(TR_PointOutsideWorld(pos), "the first enemy is not outside of the map");
	TeleportEntity(first, pos);
	
	Bosses_UseSlot(Boss, 30, 30);
	GetClientAbsOrigin(Boss, pos);
	TeleportEntity(first, old);
	
	float closest = 99999.0;
	for(int target = 1; target <= MaxClients; target++)
	{
		if(target == first || !IsClientInGame(target) || !IsPlayerAlive(target) || GetClientTeam(target) == GetClientTeam(Boss))
			continue;
		
		GetClientAbsOrigin(target, other);
		float distance = GetVectorDistance(pos, other);
		if(distance < closest)
			closest = distance;
	}
	Check(closest < 1.0, "the boss is %.0f units away from the next enemy", closest);
	return true;
}
