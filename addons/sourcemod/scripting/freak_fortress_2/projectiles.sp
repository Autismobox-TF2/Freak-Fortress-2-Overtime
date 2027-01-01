/*
	What the game keeps about rockets and grenades without giving it a name

	A game update can move such a value. So look for it when the value itself can be recognized, like the time of a grenade.
	If it can't be, put the place here and add it to tests/scripting/tests/projectiles.sp, which fails when it is wrong.
*/

#pragma semicolon 1
#pragma newdecls required

#define FUSE_SEARCH		128	// How many bytes around a value with a name to look for the time
#define FUSE_SHORTEST	1.0	// TF2 gives a new grenade 2.0 seconds. Accept other times too, in case an update changes that
#define FUSE_LONGEST	5.0

// Where a grenade keeps the time it explodes, or -1 when that isn't clear. Only for a grenade that has just spawned
// It is the only value near "m_hDeflectOwner" that is a time a few seconds from now. The one called "m_flDetonateTime" isn't used by TF2
stock int FindFuse(int entity)
{
	int near = FindSendPropInfo("CTFGrenadePipebombProjectile", "m_hDeflectOwner");
	if(near <= FUSE_SEARCH)
		return -1;
	
	float now = GetGameTime();
	int found = -1;
	for(int offset = near - FUSE_SEARCH; offset <= near + FUSE_SEARCH; offset += 4)
	{
		float left = GetEntDataFloat(entity, offset) - now;
		if(left >= FUSE_SHORTEST && left <= FUSE_LONGEST)
		{
			if(found != -1)
				return -1;
			
			found = offset;
		}
	}
	return found;
}

// Call this right after DispatchSpawn. Without a time, or when its place isn't found, the grenade keeps the time of TF2
stock void SetFuse(int entity, float time)
{
	if(time <= 0.0)
		return;
	
	static int offset = -1;
	if(offset == -1)
	{
		offset = FindFuse(entity);
		if(offset == -1)
		{
			static bool logged;
			if(!logged)
				LogError("Could not find the time of a grenade, so \"fuse\" does nothing. A TF2 update probably changed it");
			
			logged = true;
			return;
		}
	}
	
	SetEntDataFloat(entity, offset, GetGameTime() + time, true);
}

// Where the damage of a rocket or an energy ball is, or of a direct hit with a pipe. Nothing recognizes these, so the tests check them
stock int GetDamageOffset(int entity)
{
	char class[64];
	GetEntityNetClass(entity, class, sizeof(class));
	if(StrEqual(class, "CTFGrenadePipebombProjectile"))
		return FindSendPropInfo(class, "m_hDeflectOwner") + 56;
	
	return FindSendPropInfo(class, "m_iDeflected") + 4;
}
