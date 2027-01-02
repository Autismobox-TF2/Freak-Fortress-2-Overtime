/*
	"targets" of abilities with a choice of players of their own, such as "rage_spell" and "rage_gaze", and the same abilities without it
*/

#pragma semicolon 1
#pragma newdecls required

static float Pos[MAXPLAYERS + 1][3];
static bool Before[MAXPLAYERS + 1];

public void Steps_ff2_test_targets_who()
{
	AddStep(Step_Spells);
	AddStep(Step_Checks);
	AddStep(Step_Gaze);
	AddStep(Step_GazeAll);
	AddStep(Step_Swallow);
	AddStep(Step_Swallowed);
	AddStep(Step_SwallowedAll);
	AddStep(Step_SwallowedAgain);
	AddStep(Step_Mark);
	AddStep(Step_MarkAll);
	AddStep(Step_Marked);
}

static void Use(int slot)
{
	Bosses_UseSlot(Boss, slot, slot);
}

static int CountEnemies()
{
	int count;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsLivingEnemy(client))
			count++;
	}
	return count;
}

// So that everyone is close to the boss with nothing in between
static void Gather()
{
	float pos[3];
	GetClientAbsOrigin(Boss, pos);
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsLivingEnemy(client))
			continue;
		
		GetClientAbsOrigin(client, Pos[client]);
		TeleportEntity(client, pos, NULL_VECTOR, {0.0, 0.0, 0.0});
	}
}

static void Scatter()
{
	for(int client = 1; client <= MaxClients; client++)
	{
		if(IsLivingEnemy(client))
			TeleportEntity(client, Pos[client], NULL_VECTOR, {0.0, 0.0, 0.0});
	}
}

static bool HasSpell(int client)
{
	int entity = -1;
	while((entity = FindEntityByClassname(entity, "tf_projectile_spellfireball")) != -1)
	{
		if(GetEntPropEnt(entity, Prop_Send, "m_hOwnerEntity") == client)
			return true;
	}
	return false;
}

static bool Step_Spells()
{
	FindListed();
	CheckWho("fireballs before", HasSpell, false, Enemies_None);
	Use(30);
	CheckWho("a fireball with \"targets\"", HasSpell, false, Enemies_Listed);
	Use(31);
	CheckWho("a fireball without \"targets\"", HasSpell, true, Enemies_Listed);	// The two still from the one before
	return true;
}

static void ExpectCheck(int slot, bool right, const char[] text)
{
	int yes = Uses("special_test_right"), no = Uses("special_test_wrong");
	Use(slot);
	CheckInt(Uses("special_test_right") - yes, right ? 1 : 0, "%s: slot if it is right", text);
	CheckInt(Uses("special_test_wrong") - no, right ? 0 : 1, "%s: slot if it is wrong", text);
}

static int FindClosest()
{
	float pos1[3], pos2[3], best;
	GetClientAbsOrigin(Boss, pos1);
	int closest;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsLivingEnemy(client))
			continue;
		
		GetClientAbsOrigin(client, pos2);
		float distance = GetVectorDistance(pos1, pos2);
		if(!closest || distance < best)
		{
			closest = client;
			best = distance;
		}
	}
	return closest;
}

static bool Step_Checks()
{
	ExpectCheck(50, true, "two players are two");
	ExpectCheck(51, false, "two players are three");
	ExpectCheck(52, true, "anybody is there");
	ExpectCheck(53, false, "any ally is there");
	
	// The same abilities without "targets"
	ExpectCheck(54, true, "nine enemies are nine");
	ExpectCheck(55, false, "nine enemies are ten");
	
	FindListed();
	Use(38);
	CheckInt(Uses("special_test_class"), 1, "slot for a class");
	int userid;
	Client(Boss).Cfg.GetInt("target userid", userid);
	CheckInt(GetClientOfUserId(userid), Listed[0], "the target of \"rage_target_class\"");
	
	Use(39);
	CheckInt(Uses("special_test_class"), 2, "slots for a class with \"closest\"");
	Client(Boss).Cfg.GetInt("target userid", userid);
	CheckInt(GetClientOfUserId(userid), FindClosest(), "the target of \"rage_target_class\" with \"closest\"");
	return true;
}

static bool Step_Gaze()
{
	Gather();
	Use(32);
	Wait(0.6);
	return true;
}

static bool Step_GazeAll()
{
	CheckInt(Uses("special_test_gaze"), 2, "players who look at the boss, with \"targets\"");
	Gather();
	Use(33);
	Wait(0.4);
	return true;
}

static bool Step_Swallow()
{
	int enemies = CountEnemies();
	Check(Uses("special_test_gaze_all") >= enemies - 1, "players who look at the boss, without \"targets\": %d of %d", Uses("special_test_gaze_all"), enemies);
	FindListed();
	Gather();
	Use(36);
	Wait(0.1);
	return true;
}

static bool IsSwallowed(int client)
{
	char overlay[64];
	GetEntPropString(client, Prop_Send, "m_szScriptOverlayMaterial", overlay, sizeof(overlay));
	return StrEqual(overlay, "test/swallowed");
}

static bool Step_Swallowed()
{
	CheckWho("swallowed with \"targets\"", IsSwallowed, false, Enemies_Listed);
	for(int client = 1; client <= MaxClients; client++)
	{
		Before[client] = IsLivingEnemy(client) && IsSwallowed(client);
	}
	Use(37);
	CheckWho("swallowed after the end", IsSwallowed, false, Enemies_None);
	Gather();
	Use(56);
	Wait(0.3);
	return true;
}

static bool Step_SwallowedAll()
{
	CheckWho("swallowed without \"targets\"", IsSwallowed, false, Enemies_All);
	Use(37);
	Gather();
	Use(36);
	Wait(0.3);
	return true;
}

// The ones of the first time still have their "cooldown"
static bool Step_SwallowedAgain()
{
	int count, again;
	for(int client = 1; client <= MaxClients; client++)
	{
		if(!IsLivingEnemy(client) || !IsSwallowed(client))
			continue;
		
		count++;
		if(Before[client])
			again++;
	}
	CheckInt(count, 2, "swallowed the second time");
	CheckInt(again, 0, "swallowed twice within the \"cooldown\"");
	Use(37);
	Scatter();
	return true;
}

static bool Step_Mark()
{
	FindListed();
	Use(34);
	Wait(1.5);
	return true;
}

static bool Step_MarkAll()
{
	CheckInt(Uses("special_test_mark"), 2, "marked players with \"targets\"");
	Use(35);
	Wait(1.5);
	return true;
}

static bool Step_Marked()
{
	Check(Uses("special_test_mark_all") >= CountEnemies(), "marked players without \"targets\": %d of %d", Uses("special_test_mark_all"), CountEnemies());
	return true;
}
