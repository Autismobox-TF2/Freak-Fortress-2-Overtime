/*
	Which abilities a slot uses
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_slots()
{
	AddStep(Step_Slots);
	AddStep(Step_Passive);
}

static bool Step_Slots()
{
	int starts;
	Client(Boss).Cfg.GetInt("test starts", starts);
	CheckInt(starts, 1, "times that the start was announced");
	CheckInt(Uses("special_test_start"), 1, "uses of the ability for the start of the round");
	
	Bosses_UseSlot(Boss, 25, 25);
	CheckInt(Uses("special_test_first"), 1, "uses of slot 25");
	CheckInt(Uses("special_test_second"), 0, "uses of slot 26 when only 25 is used");
	
	Bosses_UseSlot(Boss, 25, 26);
	CheckInt(Uses("special_test_first"), 2, "uses of slot 25 when 25 to 26 are used");
	CheckInt(Uses("special_test_second"), 1, "uses of slot 26 when 25 to 26 are used");
	CheckInt(Uses("special_test_blocked"), 0, "uses of an ability that a plugin blocks");
	CheckInt(Uses("special_test_other"), 0, "uses of an ability of another plugin");
	CheckInt(Uses("special_test_other", "test forwards"), 1, "times that every plugin heard of an ability of another plugin");
	CheckInt(Uses("rage_test_all"), 0, "uses of slot 0 when another is used");
	return true;
}

static bool Step_Passive()
{
	return Uses("special_test_passive") > 3;
}
