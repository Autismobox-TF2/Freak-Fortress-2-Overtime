/*
	The example of "Airblasts speed up projectiles", with a Pyro who really airblasts. Only for a test, never merge this
*/

#pragma semicolon 1
#pragma newdecls required

static int AirPyro;
static int AirRocket = -1;		// Reference of the one that was airblasted
static int AirTries;
static float AirSince;
static float AirAngles[3];

public void Steps_ff2_test_site_air()
{
	AirTries = 0;
	AddStep(Step_AirPyro);
	AddStep(Step_AirShoot);
	AddStep(Step_AirBlast);
	AddStep(Step_AirSpeed);
}

static bool AirNoPlayers(int entity, int mask)
{
	return entity > MaxClients;
}

static bool Step_AirPyro()
{
	AirPyro = FindEnemy();
	TF2_SetPlayerClass(AirPyro, TFClass_Pyro, _, false);
	TF2_RegeneratePlayer(AirPyro);
	
	// Where there is the most room in front of the boss
	float eyes[3], pos[3], end[3], best;
	GetClientEyePosition(Boss, eyes);
	for(float yaw; yaw < 360.0; yaw += 15.0)
	{
		float ang[3];
		ang[1] = yaw;
		Handle trace = TR_TraceRayFilterEx(eyes, ang, MASK_SHOT, RayType_Infinite, AirNoPlayers);
		TR_GetEndPosition(end, trace);
		delete trace;
		float room = GetVectorDistance(eyes, end);
		if(room > best)
		{
			best = room;
			AirAngles = ang;
		}
	}
	Check(best > 500.0, "only %.0f units of room", best);
	
	float forwards[3], back[3];
	GetAngleVectors(AirAngles, forwards, NULL_VECTOR, NULL_VECTOR);
	GetClientAbsOrigin(Boss, pos);
	ScaleVector(forwards, 400.0);
	AddVectors(pos, forwards, pos);
	back[1] = AirAngles[1] + 180.0;
	TeleportEntity(AirPyro, pos, back, {0.0, 0.0, 0.0});
	TeleportEntity(Boss, NULL_VECTOR, AirAngles, NULL_VECTOR);
	SetEntityHealth(AirPyro, 5000);
	
	int weapon = GetPlayerWeaponSlot(AirPyro, TFWeaponSlot_Primary);
	Check(weapon != -1, "the Pyro has no flamethrower");
	if(weapon != -1)
		SetEntPropEnt(AirPyro, Prop_Send, "m_hActiveWeapon", weapon);
	Wait(1.5);
	return true;
}

static bool Step_AirShoot()
{
	AirSince = GetGameTime();
	AirTries++;
	float back[3];
	back[1] = AirAngles[1] + 180.0;
	TeleportEntity(AirPyro, NULL_VECTOR, back, {0.0, 0.0, 0.0});
	TeleportEntity(Boss, NULL_VECTOR, AirAngles, NULL_VECTOR);
	Bosses_UseSlot(Boss, 0, 0);
	return true;
}

// Presses the key when a rocket of the boss comes close
static bool Step_AirBlast()
{
	float pos[3], at[3], back[3];
	GetClientEyePosition(AirPyro, pos);
	back[1] = AirAngles[1] + 180.0;
	TeleportEntity(AirPyro, NULL_VECTOR, back, NULL_VECTOR);
	TeleportEntity(Boss, NULL_VECTOR, AirAngles, NULL_VECTOR);
	
	bool near;
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "tf_projectile_rocket")) != -1)
	{
		if(GetEntProp(entity, Prop_Send, "m_iTeamNum") == GetClientTeam(AirPyro))
		{
			SetEntProp(AirPyro, Prop_Data, "m_afButtonForced", 0);
			AirRocket = EntIndexToEntRef(entity);
			Wait(0.05);
			return true;
		}
		GetEntPropVector(entity, Prop_Data, "m_vecAbsOrigin", at);
		if(GetVectorDistance(pos, at) < 220.0)
			near = true;
	}
	SetEntProp(AirPyro, Prop_Data, "m_afButtonForced", near ? IN_ATTACK2 : 0);
	
	if(GetGameTime() - AirSince > 2.5)
	{
		if(AirTries >= 4)
		{
			Check(false, "the Pyro hit no rocket in %d rages", AirTries);
			AirRocket = -1;
			return true;
		}
		Step_AirShoot();
	}
	return false;
}

static bool Step_AirSpeed()
{
	int entity = AirRocket == -1 ? -1 : EntRefToEntIndex(AirRocket);
	Check(entity != -1, "the rocket is gone");
	if(entity != -1)
	{
		float vel[3];
		GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", vel);
		float speed = GetVectorLength(vel);
		Check(speed > 1310.0 && speed < 1330.0, "speed after one airblast: %.0f, expected 1320", speed);
	}
	return true;
}
