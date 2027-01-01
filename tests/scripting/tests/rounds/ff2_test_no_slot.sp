/*
	Abilities that start other slots, in a config that doesn't say which
*/

#pragma semicolon 1
#pragma newdecls required

public void Steps_ff2_test_no_slot()
{
	AddStep(Step_NoSlot);
	AddStep(Step_NoSlotUsed);
}

static bool Step_NoSlot()
{
	Bosses_UseSlot(Boss, 40, 47);
	ChooseSpell("ff2r_spellmenu_abilities");
	ChooseSpell("ff2r_menu_abilities");
	Wait(2.0);	// "special_interval" goes on by itself
	return true;
}

static bool Step_NoSlotUsed()
{
	static const char used[][] = {"rage_random_slot", "rage_hold_button", "rage_power", "rage_dice", "rage_choice", "rage_ability_management"};
	for(int i; i < sizeof(used); i++)
	{
		CheckInt(Uses(used[i], "test forwards"), 1, "uses of %s", used[i]);
	}
	
	static const char menus[][] = {"rage_ability_management", "special_spell_menu", "special_menu_manager"};
	for(int i; i < sizeof(menus); i++)
	{
		Check(Uses(menus[i], "spells.0.delayfor") > 0, "the spell of %s was not cast", menus[i]);
	}
	
	CheckInt(Uses("special_test_rage"), 0, "uses of slot 0, which nothing should start");
	CheckInt(Uses("special_test_ten"), 0, "uses of slot 10, which nothing should start");
	CheckInt(Uses("special_test_twenty"), 0, "uses of slot 20, which nothing should start");
	CheckInt(Uses("special_test_random"), 1, "uses of slot 55, from a \"rage_random_slot\" with only \"low\"");
	return true;
}

// Bots don't get menus, so this is what the game does when a player presses 1
static void ChooseSpell(const char[] name)
{
	Handle iter = GetPluginIterator();
	while(MorePlugins(iter))
	{
		Handle plugin = ReadPlugin(iter);
		char filename[PLATFORM_MAX_PATH];
		GetPluginFilename(plugin, filename, sizeof(filename));
		if(StrContains(filename, name) == -1)
			continue;
		
		Function func = GetFunctionByName(plugin, "ShowMenuH");
		if(func == INVALID_FUNCTION)
			continue;
		
		Menu menu = new Menu(OnChooseSpell);
		menu.AddItem("0", "0");
		Call_StartFunction(plugin, func);
		Call_PushCell(menu);
		Call_PushCell(MenuAction_Select);
		Call_PushCell(Boss);
		Call_PushCell(0);
		Call_Finish();
		delete menu;
	}
	delete iter;
}

static int OnChooseSpell(Menu menu, MenuAction action, int client, int selection)
{
	return 0;
}
