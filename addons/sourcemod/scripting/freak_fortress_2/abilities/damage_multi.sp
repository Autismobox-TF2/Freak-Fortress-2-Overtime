/*
	"special_damage_multi": changes the damage the boss deals

	void DamageMulti_PluginStart()
	void DamageMulti_LibraryAdded(const char[] name)
	void DamageMulti_LibraryRemoved(const char[] name)
	void DamageMulti_BossCreated(int client, BossData boss)
	void DamageMulti_BossRemoved(int client)
	void DamageMulti_PutInServer(int client)
	void DamageMulti_EntityCreated(int entity, const char[] classname)
*/

#tryinclude <tf_ontakedamage>

#pragma semicolon 1
#pragma newdecls required

#define OTD_LIBRARY	"tf_ontakedamage"

#if !defined __tf_ontakedamage_included
enum CritType
{
	CritType_None = 0,
	CritType_MiniCrit,
	CritType_Crit
};
#endif

static bool OTDLoaded;
static float PlayerDamageMulti[MAXTF2PLAYERS];
static float BuildingDamageMulti[MAXTF2PLAYERS];

void DamageMulti_PluginStart()
{
	OTDLoaded = LibraryExists(OTD_LIBRARY);
}

void DamageMulti_LibraryAdded(const char[] name)
{
	if(!OTDLoaded && StrEqual(name, OTD_LIBRARY))
	{
		OTDLoaded = true;
		
		for(int client = 1; client <= MaxClients; client++)
		{
			if(IsClientInGame(client))
				SDKUnhook(client, SDKHook_OnTakeDamage, MultiTakeDamage);
		}
	}
}

void DamageMulti_LibraryRemoved(const char[] name)
{
	if(OTDLoaded && StrEqual(name, OTD_LIBRARY))
	{
		OTDLoaded = false;
		
		for(int client = 1; client <= MaxClients; client++)
		{
			if(IsClientInGame(client))
				SDKHook(client, SDKHook_OnTakeDamage, MultiTakeDamage);
		}
	}
}

void DamageMulti_BossCreated(int client, BossData boss)
{
	if(!PlayerDamageMulti[client] && !BuildingDamageMulti[client])
	{
		AbilityData ability = boss.GetAbility("special_damage_multi");
		if(ability.IsMyPlugin())
		{
			PlayerDamageMulti[client] = ability.GetFloat("players", 1.0);
			BuildingDamageMulti[client] = ability.GetFloat("buildings", 1.0);
		}
	}
}

void DamageMulti_BossRemoved(int client)
{
	PlayerDamageMulti[client] = 0.0;
	BuildingDamageMulti[client] = 0.0;
}

void DamageMulti_PutInServer(int client)
{
	if(!OTDLoaded)
		SDKHook(client, SDKHook_OnTakeDamage, MultiTakeDamage);
}

void DamageMulti_EntityCreated(int entity, const char[] classname)
{
	if(!StrContains(classname, "obj_"))
		SDKHook(entity, SDKHook_OnTakeDamage, BuildingTakeDamage);
}

static Action BuildingTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[3], float damagePosition[3], int damagecustom)
{
	if(attacker > 0 && attacker <= MaxClients && BuildingDamageMulti[attacker])
	{
		damage *= BuildingDamageMulti[attacker];
		return Plugin_Changed;	
	}

	return Plugin_Continue;
}

static Action MultiTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[3], float damagePosition[3], int damagecustom)
{
	CritType crit = (damagetype & DMG_CRIT) ? CritType_Crit : CritType_None;
	return TF2_OnTakeDamage(victim, attacker, inflictor, damage, damagetype, weapon, damageForce, damagePosition, damagecustom, crit);
}

public Action TF2_OnTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype, int &weapon, float damageForce[3], float damagePosition[3], int damagecustom, CritType &critType)
{
	if(attacker > 0 && attacker <= MaxClients && PlayerDamageMulti[attacker])
	{
		damage *= PlayerDamageMulti[attacker];
		return Plugin_Changed;	
	}

	return Plugin_Continue;
}
