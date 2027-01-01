/*
	"targets" of abilities about buildings and packs, and some of them without it. The sentry gun of the boss is the closest one,
	then three of an enemy
*/

#pragma semicolon 1
#pragma newdecls required

static int Guns[4];	// The first one is the boss's
static int Dispensers[2];
static int Packs[2];

public void Steps_ff2_test_targets_buildings()
{
	AddStep(Step_Sentries);
	AddStep(Step_Stunned);
	AddStep(Step_Removed);
	AddStep(Step_RemovedOwn);
	AddStep(Step_DispensersEnd);
	AddStep(Step_DispensersAll);
}

static void Use(int slot)
{
	Bosses_UseSlot(Boss, slot, slot);
}

// Away from the boss, without checking for walls
static int Create(const char[] classname, int builder, float away)
{
	float pos[3];
	GetClientAbsOrigin(Boss, pos);
	pos[0] += away;
	
	int entity = CreateEntityByName(classname);
	if(builder)
	{
		int team = GetClientTeam(builder);
		SetEntProp(entity, Prop_Send, "m_iUpgradeLevel", 3);
		SetEntProp(entity, Prop_Send, "m_iHighestUpgradeLevel", 3);
		SetEntProp(entity, Prop_Data, "m_spawnflags", 4);
		SetEntProp(entity, Prop_Send, "m_bBuilding", 0);
		SetEntProp(entity, Prop_Send, "m_iTeamNum", team);
		DispatchSpawn(entity);
		SetVariantInt(team);
		AcceptEntityInput(entity, "SetTeam");
		ActivateEntity(entity);
		SetEntPropEnt(entity, Prop_Send, "m_hBuilder", builder);
	}
	else
	{
		DispatchSpawn(entity);
	}
	TeleportEntity(entity, pos, NULL_VECTOR, NULL_VECTOR);
	return entity;
}

static void CheckGuns(const char[] text, const char[] prop, int own, int first, int second, int third)
{
	int expected[4];
	expected[0] = own;
	expected[1] = first;
	expected[2] = second;
	expected[3] = third;
	for(int i; i < sizeof(Guns); i++)
	{
		int value = GetEntProp(Guns[i], Prop_Send, prop);
		Check(value == expected[i], "%s: %s of sentry gun %d is %d instead of %d", text, prop, i, value, expected[i]);
	}
}

static bool IsBlack(int entity)
{
	int r, g, b, a;
	GetEntityRenderColor(entity, r, g, b, a);
	return !r && !g && !b;
}

static bool Step_Sentries()
{
	int enemy = FindEnemy();
	Guns[0] = Create("obj_sentrygun", Boss, 50.0);
	Guns[1] = Create("obj_sentrygun", enemy, 100.0);
	Guns[2] = Create("obj_sentrygun", enemy, 200.0);
	Guns[3] = Create("obj_sentrygun", enemy, 300.0);
	CheckGuns("at first", "m_iUpgradeLevel", 3, 3, 3, 3);
	
	Use(30);
	CheckGuns("\"rage_sentry_level\" with \"targets\"", "m_iUpgradeLevel", 3, 1, 3, 3);
	Use(31);
	CheckGuns("\"rage_sentry_boost\" with \"targets\"", "m_iUpgradeLevel", 3, 3, 3, 3);
	Use(37);
	CheckGuns("\"rage_sentry_level\" with \"distance\"", "m_iUpgradeLevel", 3, 2, 2, 3);
	
	Use(32);
	CheckGuns("\"rage_sentry_hijack\" with \"targets\"", "m_bDisabled", 0, 0, 0, 1);
	Use(33);
	Wait(0.3);
	return true;
}

static bool Step_Stunned()
{
	CheckGuns("\"rage_stunsg\" with \"targets\"", "m_bDisabled", 0, 0, 1, 1);
	for(int i; i < sizeof(Guns); i++)
	{
		Guns[i] = EntIndexToEntRef(Guns[i]);
	}
	Use(34);
	Wait(0.2);
	return true;
}

static bool Step_Removed()
{
	Check(IsValidEntity(Guns[0]) && !IsValidEntity(Guns[1]) && IsValidEntity(Guns[2]) && IsValidEntity(Guns[3]), "\"rage_sentry_remove\" with \"targets\" didn't remove only the closest sentry gun of an enemy");
	Use(38);
	Wait(0.2);
	return true;
}

static bool Step_RemovedOwn()
{
	Check(!IsValidEntity(Guns[0]) && IsValidEntity(Guns[2]) && IsValidEntity(Guns[3]), "\"rage_sentry_remove\" without \"targets\" didn't remove only the boss's sentry gun");
	RemoveEntity(Guns[2]);
	RemoveEntity(Guns[3]);
	
	int enemy = FindEnemy();
	Dispensers[0] = Create("obj_dispenser", enemy, 100.0);
	Dispensers[1] = Create("obj_dispenser", enemy, 300.0);
	Use(35);
	Check(IsBlack(Dispensers[0]) && !IsBlack(Dispensers[1]), "\"rage_bad_dispensers\" with \"targets\" has the color on %d and %d", IsBlack(Dispensers[0]), IsBlack(Dispensers[1]));
	
	Packs[0] = Create("item_healthkit_small", 0, 20.0);
	Packs[1] = Create("item_healthkit_small", 0, 300.0);
	Use(36);
	Check(IsBlack(Packs[0]) && !IsBlack(Packs[1]), "\"rage_bad_pickups\" with \"targets\" has the color on %d and %d", IsBlack(Packs[0]), IsBlack(Packs[1]));
	RemoveEntity(Packs[0]);
	RemoveEntity(Packs[1]);
	
	Wait(1.3);
	return true;
}

static bool Step_DispensersEnd()
{
	Check(!IsBlack(Dispensers[0]), "the Dispenser keeps its color after \"rage_bad_dispensers\"");
	Use(39);
	Check(IsBlack(Dispensers[0]) && IsBlack(Dispensers[1]), "\"rage_bad_dispensers\" without \"targets\" has the color on %d and %d", IsBlack(Dispensers[0]), IsBlack(Dispensers[1]));
	Wait(0.8);
	return true;
}

static bool Step_DispensersAll()
{
	Check(!IsBlack(Dispensers[0]) && !IsBlack(Dispensers[1]), "the Dispensers keep their color");
	RemoveEntity(Dispensers[0]);
	RemoveEntity(Dispensers[1]);
	return true;
}
