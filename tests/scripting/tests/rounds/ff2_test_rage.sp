/*
	Rage that costs a part of the charge, and several lives
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_rage()
{
	AddStep(Step_RageCharge);
	AddStep(Step_RageUse);
	AddStep(Step_LoseLife);
	AddStep(Step_LastLifeRage);
}

static bool Step_RageCharge()
{
	CheckInt(Client(Boss).MaxHealth, 1000 + BOTS * 100, "maximum health");
	CheckInt(Client(Boss).Lives, 2, "lives");
	CheckInt(Client(Boss).Health, (1000 + BOTS * 100) * 2, "health of both lives together");
	
	// 1000 damage is 100% rage
	int health = GetClientHealth(Boss);
	Client(Boss).SetCharge(0, 0.0);
	Hurt(Boss, FindEnemy(), 100.0);
	CheckFloat(Client(Boss).GetCharge(0), (health - GetClientHealth(Boss)) * 0.1, "rage from damage");
	
	Client(Boss).SetCharge(0, 149.0);
	Hurt(Boss, FindEnemy(), 100.0);
	CheckFloat(Client(Boss).GetCharge(0), 150.0, "rage above its maximum");
	
	health = GetClientHealth(Boss);
	Client(Boss).SetCharge(0, 20.0);
	Client(Boss).Cfg.Set("ragefromdamage", "0");
	Hurt(Boss, FindEnemy(), 100.0);
	Check(GetClientHealth(Boss) < health, "a hit without rage did no damage");
	CheckFloat(Client(Boss).GetCharge(0), 20.0, "rage from damage when it is turned off");
	Bosses_UseSlot(Boss, 34, 34);
	CheckFloat(Client(Boss).GetCharge(0), 35.0, "rage from an ability when rage from damage is turned off");
	Client(Boss).Cfg.DeleteSection("ragefromdamage");
	
	Client(Boss).SetCharge(0, 90.0);
	CallMedic();
	return true;
}

// It costs 40% each time
static bool Step_RageUse()
{
	int uses = Uses("rage_test_all");
	CheckFloat(Client(Boss).GetCharge(0), 90.0 - uses * 40.0, "rage after %d uses", uses);
	CheckInt(Uses("rage_test_last_life"), 0, "uses of an ability for the last life");
	
	if(uses < 1 || uses > 2)
	{
		Check(false, "the rage was used %d times", uses);
		return true;
	}
	
	if(uses == 1)
	{
		CallMedic();
		return false;
	}
	
	// There is 10% left
	CheckInt(view_as<int>(Bosses_UseRage(Boss)), view_as<int>(Plugin_Continue), "result of a rage without enough charge");
	CheckInt(Uses("rage_test_all"), 2, "uses after a rage without enough charge");
	return true;
}

static bool Step_LoseLife()
{
	Check(GetClientHealth(Boss) > 500, "the boss has too little health left for this");
	Hurt(Boss, FindEnemy(), GetClientHealth(Boss) + 100.0);
	
	Check(IsPlayerAlive(Boss), "the boss died with a life left");
	CheckInt(Client(Boss).Lives, 1, "lives");
	CheckInt(Uses("special_test_life"), 1, "uses of the ability for losing a life");
	
	int health = GetClientHealth(Boss);
	Check(health > 1000 && health <= Client(Boss).MaxHealth, "the new life has %d health", health);
	
	Client(Boss).SetCharge(0, 40.0);
	CallMedic();
	return true;
}

static bool Step_LastLifeRage()
{
	CheckInt(Uses("rage_test_last_life"), 1, "uses of an ability for the last life");
	CheckInt(Uses("rage_test_all"), 3, "uses of an ability for every life");
	return true;
}
