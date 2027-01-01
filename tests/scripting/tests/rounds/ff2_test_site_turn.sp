/*
	The example of "Turn bosses into normal players". Only for a test, never merge this
*/

#pragma semicolon 1
#pragma newdecls required

static int TurnOther;

public void Steps_ff2_test_site_turn()
{
	AddStep(Step_TurnMake);
	AddStep(Step_TurnUse);
	AddStep(Step_Turned);
	AddStep(Step_TurnedAlone);
}

static bool Step_TurnMake()
{
	int special;
	Client(Boss).Cfg.GetInt("special", special);
	TurnOther = FindEnemy();
	Bosses_CreateFromSpecial(TurnOther, special, GetClientTeam(Boss));
	Wait(1.0);
	return true;
}

static bool Step_TurnUse()
{
	Check(Client(TurnOther).IsBoss && IsPlayerAlive(TurnOther), "there is no second boss");
	CheckInt(GetClientTeam(TurnOther), GetClientTeam(Boss), "team of the second boss");
	Bosses_UseSlot(Boss, 0, 0);
	Wait(0.5);
	return true;
}

static bool Step_Turned()
{
	Check(!Client(TurnOther).IsBoss, "the second boss is still a boss");
	Check(IsPlayerAlive(TurnOther), "the second boss died");
	Check(GetClientTeam(TurnOther) != GetClientTeam(Boss), "the player is still on the team of the boss");
	Check(Client(Boss).IsBoss && IsPlayerAlive(Boss), "the boss is gone");
	CheckInt(RoundStatus, 1, "state of the round");
	Bosses_UseSlot(Boss, 0, 0);
	Wait(0.5);
	return true;
}

static bool Step_TurnedAlone()
{
	Check(Client(Boss).IsBoss && IsPlayerAlive(Boss), "the last boss turned too");
	return true;
}
