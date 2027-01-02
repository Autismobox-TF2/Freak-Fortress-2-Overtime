/*
	A blank "low" or "high" is the same as one that is left out, and not slot 0, which is the rage
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_blank_slots()
{
	AddStep(Step_BlankSlots);
	AddStep(Step_BlankPassive);
}

// Only uses of the rage by these slots count, as the boss can also use it by itself
static void Expect(int slot, const char[] ability, const char[] text)
{
	int rage = Uses("rage_test_blank_rage");
	int before = ability[0] ? Uses(ability) : 0;
	Bosses_UseSlot(Boss, slot, slot);
	CheckInt(Uses("rage_test_blank_rage") - rage, 0, "uses of the rage by %s", text);
	if(ability[0])
		CheckInt(Uses(ability) - before, 1, "uses of the other slot by %s", text);
}

static bool Step_BlankSlots()
{
	Expect(50, "special_test_blank_check", "a blank \"low\"");
	Expect(51, "", "a blank \"low\" and \"high\"");
	Expect(52, "special_test_blank_random", "a random slot with a blank \"low\"");
	Expect(53, "", "a menu mode with a blank \"low\"");
	Wait(2.5);
	return true;
}

static bool Step_BlankPassive()
{
	CheckInt(Uses("special_test_blank_start"), 1, "uses of the slot at the start, with a blank \"low\"");
	Check(Uses("special_test_blank_interval") > 0, "the slot of an interval with a blank \"high\" was not used");
	CheckInt(Uses("rage_test_blank_rage"), 0, "uses of the rage in the whole round");
	return true;
}
