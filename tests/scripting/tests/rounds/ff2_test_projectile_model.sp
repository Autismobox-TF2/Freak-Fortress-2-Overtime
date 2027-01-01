/*
	"special_projectile_model", with one projectile and "all"
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_projectile_model()
{
	AddStep(Step_ProjectileModel);
}

static void CheckProjectile(const char[] classname, const char[] expected, float scale, int spawns = 1)
{
	int entity = CreateEntityByName(classname);
	SetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity", Boss);
	for(int i; i < spawns; i++)
	{
		DispatchSpawn(entity);
	}
	
	char model[PLATFORM_MAX_PATH];
	GetEntPropString(entity, Prop_Data, "m_ModelName", model, sizeof(model));
	CheckString(model, expected, "model of %s", classname);
	CheckFloat(GetEntPropFloat(entity, Prop_Send, "m_flModelScale"), scale, "size of %s that spawned %d times", classname, spawns);
	RemoveEntity(entity);
}

static bool Step_ProjectileModel()
{
	CheckProjectile("tf_projectile_pipe", "models/player/saxton_hale/w_easteregg.mdl", 1.0);
	CheckProjectile("tf_projectile_rocket", "models/props_halloween/eyeball_projectile.mdl", 1.5);
	
	// The game spawns a rocket of a weapon twice
	CheckProjectile("tf_projectile_rocket", "models/props_halloween/eyeball_projectile.mdl", 1.5, 2);
	CheckProjectile("tf_projectile_rocket", "models/props_halloween/eyeball_projectile.mdl", 1.5, 2);
	return true;
}
