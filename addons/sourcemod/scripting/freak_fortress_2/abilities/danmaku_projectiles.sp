/*
	Custom weapon attributes that change how projectiles fly:
	"danmaku bounce", "danmaku gravity", "danmaku clock", "danmaku clock x", "danmaku clock y", "danmaku ring",
	"danmaku split", "danmaku drunk", "danmaku speedup" and "danmaku deviation"

	They work on every weapon, and don't name a plugin. ff2r_danmaku_abilities from Batfoxkid's version does the
	same with them, so this does nothing while that plugin runs. This version of FF2R doesn't load it.

	void DanmakuProjectiles_MapStart()
	void DanmakuProjectiles_BossCreated()
	void DanmakuProjectiles_EntityCreated(int entity, const char[] classname)
*/

#pragma semicolon 1
#pragma newdecls required

static const char ReflectSound[][] =
{
	"mvm/melee_impacts/bottle_hit_robo01.wav",
	"mvm/melee_impacts/bottle_hit_robo02.wav",
	"mvm/melee_impacts/bottle_hit_robo03.wav"
};

static bool OldPlugin;

void DanmakuProjectiles_MapStart()
{
	for(int i; i < sizeof(ReflectSound); i++)
	{
		PrecacheSound(ReflectSound[i]);
	}
}

// All ability plugins are loaded by then
void DanmakuProjectiles_BossCreated()
{
	OldPlugin = false;
	
	Handle iterator = GetPluginIterator();
	while(!OldPlugin && MorePlugins(iterator))
	{
		char filename[PLATFORM_MAX_PATH];
		GetPluginFilename(ReadPlugin(iterator), filename, sizeof(filename));
		OldPlugin = StrContains(filename, "ff2r_danmaku_abilities", false) != -1;
	}
	delete iterator;
}

void DanmakuProjectiles_EntityCreated(int entity, const char[] classname)
{
	if(!OldPlugin && !StrContains(classname, "tf_projectile"))
		SDKHook(entity, SDKHook_SpawnPost, ProjectileSpawn);
}

static void ProjectileSpawn(int entity)
{
	int weapon = GetEntPropEnt(entity, Prop_Send, "m_hOriginalLauncher");
	if(weapon == -1 || !HasEntProp(weapon, Prop_Send, "m_iItemDefinitionIndex"))	// Sentry guns have no attributes
		return;
	
	float value;
	if(CustomAttrib_Get(weapon, "danmaku bounce", value))
		SDKHook(entity, SDKHook_StartTouch, ProjectileStartTouch);
	
	if(CustomAttrib_Get(weapon, "danmaku gravity", value))
	{
		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat(value * GetTickInterval());
		RequestFrame(ProjectileGravityFrame, pack);
	}
	
	if(CustomAttrib_Get(weapon, "danmaku clock", value))
	{
		if(!GetEntProp(weapon, Prop_Send, "m_bFlipViewModel"))
			value = -value;

		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat(value * GetTickInterval());
		pack.WriteFloat(90.0);
		pack.WriteCell(0);
		RequestFrame(ProjectileClockFrame, pack);
	}
	else if(CustomAttrib_Get(weapon, "danmaku clock x", value))
	{
		if(!GetEntProp(weapon, Prop_Send, "m_bFlipViewModel"))
			value = -value;

		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat(value * GetTickInterval());
		pack.WriteFloat(90.0);
		pack.WriteCell(1);
		RequestFrame(ProjectileClockFrame, pack);
	}
	else if(CustomAttrib_Get(weapon, "danmaku clock y", value))
	{
		if(!GetEntProp(weapon, Prop_Send, "m_bFlipViewModel"))
			value = -value;

		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat(value * GetTickInterval());
		pack.WriteFloat(90.0);
		pack.WriteCell(2);
		RequestFrame(ProjectileClockFrame, pack);
	}
	
	if(CustomAttrib_Get(weapon, "danmaku ring", value))
	{
		int flip = GetEntProp(weapon, Prop_Send, "m_bFlipViewModel") != 0;
		if(flip)
			value = -value;
		
		float ang[3];
		GetEntPropVector(entity, Prop_Data, "m_angRotation", ang);
		ang[1] += (flip ? 90.0 : -90.0);

		while(ang[1] > 360.0)
			ang[1] -= 360.0;

		while(ang[1] < 0.0)
			ang[1] += 360.0;

		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat(value * GetTickInterval());
		pack.WriteFloat(ang[1]);
		RequestFrame(ProjectileRingFrame, pack);
	}
	
	if(CustomAttrib_Get(weapon, "danmaku split", value))
	{
		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat((entity % 2) ? value : -value);
		RequestFrame(ProjectileSplitFrame, pack);
	}
	
	if(CustomAttrib_Get(weapon, "danmaku drunk", value))
	{
		if(GetGameTickCount() % 2)
			value = -value;
		
		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat(value * GetTickInterval());
		RequestFrame(ProjectileDrunkFrame, pack);
	}
	
	if(CustomAttrib_Get(weapon, "danmaku speedup", value))
	{
		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat(1.0 + ((value - 1.0) * GetTickInterval()));
		RequestFrame(ProjectileSpeedUpFrame, pack);
	}
	
	if(CustomAttrib_Get(weapon, "danmaku deviation", value))
	{
		DataPack pack = new DataPack();
		pack.WriteCell(EntIndexToEntRef(entity));
		pack.WriteFloat(value);
		RequestFrame(ProjectileDeviationFrame, pack);
	}
}

static Action ProjectileStartTouch(int entity, int target)
{
	if(IsEntityTarget(target))
		return Plugin_Continue;
	
	int weapon = GetEntPropEnt(entity, Prop_Send, "m_hOriginalLauncher");
	if(weapon == -1)
		return Plugin_Continue;
	
	float value;
	if(!CustomAttrib_Get(weapon, "danmaku bounce", value) || RoundFloat(value) <= GetEntProp(entity, Prop_Send, "m_iDeflected"))
		return Plugin_Continue;
	
	SDKHook(entity, SDKHook_Touch, ProjectileTouch);
	return Plugin_Handled;
}

static Action ProjectileTouch(int entity, int target)
{
	float vec1[3], vec2[3];
	GetEntPropVector(entity, Prop_Data, "m_vecOrigin", vec1);
	GetEntPropVector(entity, Prop_Data, "m_angRotation", vec2);
	
	Handle trace = TR_TraceRayFilterEx(vec1, vec2, MASK_SHOT, RayType_Infinite, TraceRay_DontHitSelf, entity);
	if(!TR_DidHit(trace) || (TR_GetSurfaceFlags(trace) & SURF_SKY))
	{
		delete trace;
		return Plugin_Continue;
	}
	
	TR_GetPlaneNormal(trace, vec1);
	GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", vec2);
	delete trace;
	
	ScaleVector(vec1, GetVectorDotProduct(vec1, vec2) * 2.0);
	
	SubtractVectors(vec2, vec1, vec2);
	GetVectorAngles(vec2, vec1);
	
	TeleportEntity(entity, _, vec1, vec2);
	SetEntPropVector(entity, Prop_Send, "m_vInitialVelocity", vec2);

	EmitSoundToAll(ReflectSound[GetURandomInt() % sizeof(ReflectSound)], entity, SNDCHAN_WEAPON, 70);

	SetEntProp(entity, Prop_Send, "m_iDeflected", GetEntProp(entity, Prop_Send, "m_iDeflected") + 1);
	SDKUnhook(entity, SDKHook_Touch, ProjectileTouch);
	return Plugin_Handled;
}

static void ProjectileGravityFrame(DataPack pack)
{
	pack.Reset();
	int entity = EntRefToEntIndex(pack.ReadCell());
	if(entity == -1)
	{
		delete pack;
		return;
	}

	float ang[3], vel[3];
	GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", vel);
	vel[2] -= pack.ReadFloat();
	GetVectorAngles(vel, ang);
	TeleportEntity(entity, _, ang, vel);
	RequestFrame(ProjectileGravityFrame, pack);
}

static void ProjectileClockFrame(DataPack pack)
{
	pack.Reset();
	int entity = EntRefToEntIndex(pack.ReadCell());
	if(entity == -1)
	{
		delete pack;
		return;
	}

	float change = pack.ReadFloat();
	float current = pack.ReadFloat();	// 0.0 at top of the 'clock'
	int type = pack.ReadCell();

	float ang[3], vel[3];

	float x = current - 90.0;
	if(x > 180.0)
		x -= 180.0;
	
	if(x < 0.0)
		x += 180.0;
	
	x = Fabs(x - 90.0) / 90.0;
	x = change * x * 45.0;
	if(current < 180.0)	// Right of 'clock'
		x = -x;
	
	float y = current;
	if(y > 180.0)
		y -= 180.0;
	
	if(y < 0.0)
		y += 180.0;
	
	y = Fabs(y - 90.0) / 90.0;
	y = change * y * 45.0;
	if(current > 90.0 && current < 270.0)	// Bottom of 'clock'
		y = -y;
	
	GetEntPropVector(entity, Prop_Send, "m_vInitialVelocity", ang);

	float fwd[3], right[3], up[3];
	GetVectorAngles(ang, fwd);
	GetAngleVectors(fwd, fwd, right, up);
	
	for(int i; i < 3; i++)
	{
		vel[i] = Fabs(fwd[i]) * ang[i];
		if(type == 0 || type == 1)
			vel[i] += Fabs(right[i]) * x;
		
		if(type == 0 || type == 2)
			vel[i] += Fabs(up[i]) * y;
	}

	GetVectorAngles(vel, ang);
	TeleportEntity(entity, _, ang, vel);

	current += change;
	while(current > 360.0)
		current -= 360.0;
	
	while(current < 0.0)
		current += 360.0;
	
	pack.Position--;
	pack.Position--;
	pack.WriteFloat(current, false);
	RequestFrame(ProjectileClockFrame, pack);
}

static void ProjectileRingFrame(DataPack pack)
{
	pack.Reset();
	int entity = EntRefToEntIndex(pack.ReadCell());
	if(entity == -1)
	{
		delete pack;
		return;
	}

	float change = pack.ReadFloat();
	float current = pack.ReadFloat();	// 0.0 at top of the 'clock'

	float ang[3], vel[3];
	GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", vel);

	float x = current - 90.0;
	if(x > 180.0)
		x -= 180.0;
	
	if(x < 0.0)
		x += 180.0;
	
	x = Fabs(x - 90.0) / 90.0;
	x = change * x * 90.0;
	if(current > 180.0)	// Left of 'clock'
		x = -x;
	
	float y = current;
	if(y > 180.0)
		y -= 180.0;
	
	if(y < 0.0)
		y += 180.0;
	
	y = Fabs(y - 90.0) / 90.0;
	y = change * y * 90.0;
	if(current > 90.0 && current < 270.0)	// Bottom of 'clock'
		y = -y;
	
	GetEntPropVector(entity, Prop_Send, "m_vInitialVelocity", ang);

	float fwd[3], right[3], up[3];
	GetVectorAngles(ang, fwd);
	GetAngleVectors(fwd, fwd, right, up);
	
	for(int i; i < 2; i++)
	{
		float force = Fabs(fwd[i]);
		vel[i] = force * ang[i] * (0.35 + ((i ? y : x) / 277.0));
		vel[i] += (1.0 - force) * (i ? y : x);
	}

	GetVectorAngles(vel, ang);
	TeleportEntity(entity, _, ang, vel);

	current += change;
	while(current > 360.0)
		current -= 360.0;
	
	while(current < 0.0)
		current += 360.0;
	
	pack.Position--;
	pack.WriteFloat(current, false);
	RequestFrame(ProjectileRingFrame, pack);
}

static void ProjectileSplitFrame(DataPack pack)
{
	pack.Reset();
	int entity = EntRefToEntIndex(pack.ReadCell());
	if(entity != -1)
	{
		float change = pack.ReadFloat();

		float vel[3];
		GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", vel);
		float speed = GetLinearVelocity(vel);

		float ang[3];
		GetEntPropVector(entity, Prop_Data, "m_angRotation", ang);
		ang[1] += change;

		GetAngleVectors(ang, vel, NULL_VECTOR, NULL_VECTOR);
		ScaleVector(vel, speed);
		TeleportEntity(entity, _, ang, vel);
	}
	delete pack;
}

static void ProjectileDrunkFrame(DataPack pack)
{
	pack.Reset();
	int entity = EntRefToEntIndex(pack.ReadCell());
	if(entity == -1)
	{
		delete pack;
		return;
	}

	float change = pack.ReadFloat();

	float vel[3];
	GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", vel);
	float speed = GetLinearVelocity(vel);

	float ang[3];
	GetEntPropVector(entity, Prop_Data, "m_angRotation", ang);
	ang[entity % 2] += change;

	GetAngleVectors(ang, vel, NULL_VECTOR, NULL_VECTOR);
	ScaleVector(vel, speed);
	TeleportEntity(entity, _, ang, vel);
	
	RequestFrame(ProjectileDrunkFrame, pack);
}

static void ProjectileSpeedUpFrame(DataPack pack)
{
	pack.Reset();
	int entity = EntRefToEntIndex(pack.ReadCell());
	if(entity == -1)
	{
		delete pack;
		return;
	}

	float change = pack.ReadFloat();

	float vel[3];
	GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", vel);
	ScaleVector(vel, change);
	TeleportEntity(entity, _, _, vel);
	
	RequestFrame(ProjectileSpeedUpFrame, pack);
}

static void ProjectileDeviationFrame(DataPack pack)
{
	pack.Reset();
	int entity = EntRefToEntIndex(pack.ReadCell());
	if(entity != -1)
	{
		float change = pack.ReadFloat();

		float vel[3];
		GetEntPropVector(entity, Prop_Data, "m_vecAbsVelocity", vel);
		float speed = GetLinearVelocity(vel);

		float ang[3];
		GetEntPropVector(entity, Prop_Data, "m_angRotation", ang);
		ang[0] += GetRandomFloat(-change, change);
		ang[1] += GetRandomFloat(-change, change);

		GetAngleVectors(ang, vel, NULL_VECTOR, NULL_VECTOR);
		ScaleVector(vel, speed);
		TeleportEntity(entity, _, ang, vel);
	}
	delete pack;
}

static bool IsEntityTarget(int entity)
{
	if(entity < 1)
		return false;
	
	return GetEntProp(entity, Prop_Data, "m_takedamage") == 2;
}

static float GetLinearVelocity(float vec[3])
{
	return SquareRoot((vec[0] * vec[0]) + (vec[1] * vec[1]) + (vec[2] * vec[2]));
}

static float Fabs(float value)
{
	if(value < 0.0)
		return -value;
	
	return value;
}

static bool TraceRay_DontHitSelf(int entity, int mask, any data)
{
	return (entity != data);
}
