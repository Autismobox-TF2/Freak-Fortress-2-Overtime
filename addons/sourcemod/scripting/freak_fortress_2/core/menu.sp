#pragma semicolon 1
#pragma newdecls required

// Command of each main menu item
static const char MainMenuCommands[][] =
{
	"ff2_boss",
	"ff2_queue",
	"ff2_music",
	"ff2_voice",
	"ff2_weapons",
	"ff2_hud",
	"ff2_modifier",
	"ff2_toggle"
};

static bool InMainMenu[MAXTF2PLAYERS];

void Menu_PluginStart()
{
	RegPlayerCmd("ff2", "ff2", Menu_MainMenuCmd, "Freak Fortress 2 Main Menu");
	RegPlayerCmd("ff2", "hale", Menu_MainMenuCmd, "Freak Fortress 2 Main Menu", FCVAR_HIDDEN);
	RegPlayerCmd("ff2", "vsh", Menu_MainMenuCmd, "Freak Fortress 2 Main Menu", FCVAR_HIDDEN);
	RegPlayerCmd("ff2", "pony", Menu_MainMenuCmd, "Freak Fortress 2 Main Menu", FCVAR_HIDDEN);
	
	RegFreakCmd("voice", Menu_VoiceToggle, "Freak Fortress 2 Voices Preference");
	
	RegFreakCmd("queue", Menu_QueueMenuCmd, "Freak Fortress 2 Queue Menu");
	RegFreakCmd("next", Menu_QueueMenuCmd, "Freak Fortress 2 Queue Menu", FCVAR_HIDDEN, "queue");
	
	RegFreakCmd("hud", Menu_HudToggle, "Freak Fortress 2 HUD Preference");
	
	RegAdminCmd("ff2_addpoints", Menu_AddPointsCmd, ADMFLAG_CHEATS, "Add Queue Points to a Player");
}

void Menu_Command(int client)
{
	InMainMenu[client] = false;
}

bool Menu_BackButton(int client)
{
	return InMainMenu[client];
}

static Action Menu_MainMenuCmd(int client, int args)
{
	if(!CanUseCommand(client, "ff2"))
		return Plugin_Handled;
	
	if(!client)
	{
		PrintToServer("Freak Fortress 2: Overtime (" ... PLUGIN_VERSION ... "." ... PLUGIN_VERSION_REVISION ... ")");
		
		if(Cvar[Debugging].BoolValue)
			PrintToServer("Debug Mode Enabled");
		
		PrintToServer("Status: %s", Charset < 0 ? "Disabled" : Enabled ? "Gamemode Running" : "Ready");
		
		if(Charset < 0)
		{
			PrintToServer("Boss Pack: N/A");
		}
		else
		{
			char buffer[48];
			Bosses_GetCharsetName(Charset, buffer, sizeof(buffer));
			PrintToServer("Boss Pack: %s (%d)", buffer, Charset);
		}
		
		Attrib_PrintStatus();
		CustomAttrib_PrintStatus();
		DHook_PrintStatus();
		FileNet_PrintStatus();
		Goomba_PrintStatus();
		SDKHook_PrintStatus();
		SteamWorks_PrintStatus();
		TF2Items_PrintStatus();
		TF2U_PrintStatus();
		TFED_PrintStatus();
		Weapons_PrintStatus();
		
		int amount, ready;
		bool enabled;
		ConfigMap cfg;
		while((cfg = Bosses_GetConfig(amount++)))
		{
			if(cfg.GetBool("enabled", enabled) && enabled)
				ready++;
		}
		
		PrintToServer("%d bosses found", amount-1);
		PrintToServer("%d bosses precached", ready);
		
		ready = 0;
		for(amount = 1; amount<=MaxClients; amount++)
		{
			if(Client(amount).IsBoss)
				ready++;
		}
		
		PrintToServer("%d bosses in play", ready);
	}
	else if(GetCmdReplySource() == SM_REPLY_TO_CONSOLE)
	{
		PrintToConsole(client, "Freak Fortress 2: Overtime (" ... PLUGIN_VERSION ... "." ... PLUGIN_VERSION_REVISION ... ")");
		PrintToConsole(client, "%T", "Available Commands", client);
	}
	else
	{
		InMainMenu[client] = true;
		Menu_MainMenu(client);
	}
	return Plugin_Handled;
}

void Menu_MainMenu(int client)
{
	if(!HasCommandAccess(client, "ff2") || !Forward_OnMenuPagePre(client, "menu.main"))
		return;
	
	Menu menu = new Menu(Menu_MainMenuH);
	menu.SetTitle("Freak Fortress 2: Overtime (" ... PLUGIN_VERSION ... "." ... PLUGIN_VERSION_REVISION ... ")\n" ... GITHUB_URL ... "\n ");
	
	char buffer[64];
	SetGlobalTransTarget(client);
	
	if(HasCommandAccess(client, MainMenuCommands[0]))
	{
		FormatEx(buffer, sizeof(buffer), "%t", "Command Selection");
		menu.AddItem("0", buffer);
	}
	
	if(HasCommandAccess(client, MainMenuCommands[1]))
	{
		FormatEx(buffer, sizeof(buffer), "%t", "Command Queue List");
		menu.AddItem("1", buffer);
	}
	
	if(HasCommandAccess(client, MainMenuCommands[2]))
	{
		FormatEx(buffer, sizeof(buffer), "%t", "Command Music");
		menu.AddItem("2", buffer);
	}
	
	if(HasCommandAccess(client, MainMenuCommands[3]))
	{
		FormatEx(buffer, sizeof(buffer), "%t", "Command Voice");
		menu.AddItem("3", buffer);
	}
	
	if(Weapons_ConfigEnabled() && HasCommandAccess(client, MainMenuCommands[4]))
	{
		FormatEx(buffer, sizeof(buffer), "%t", "Command Weapon");
		menu.AddItem("4", buffer);
	}
	
	if(HasCommandAccess(client, MainMenuCommands[5]))
	{
		FormatEx(buffer, sizeof(buffer), "%t", "Command Hud");
		menu.AddItem("5", buffer);
	}
	
	if(Preference_HasDifficulties() && HasCommandAccess(client, MainMenuCommands[6]))
	{
		FormatEx(buffer, sizeof(buffer), "%t", "Command Difficulty");
		menu.AddItem("6", buffer);
	}
	
	if(Preference_CanToggle(client) && Preference_HasToggle(client))
	{
		FormatEx(buffer, sizeof(buffer), "%t (/ff2toggle)", Preference_IsToggledOff(client) ? "Enable Playing Boss" : "Disable Playing Boss");
		menu.AddItem("7", buffer);
	}
	
	menu.ExitButton = true;
	
	Forward_OnMenuPagePost(client, "menu.main", menu);
	
	Menu_FitPages(client, menu);
	
	if(!menu.ItemCount)
	{
		delete menu;
		PrintToChat(client, "[SM] %t", "No Access");
		return;
	}
	
	menu.Display(client, MENU_TIME_FOREVER);
}

/**
 * Puts a menu on one page, or on pages when it's too long for that. The game cuts off everything after
 * 511 bytes, also the buttons, and a Russian letter is two bytes. Use this after adding the items.
 *
 * @param client	Client index, for the language of the buttons
 * @param menu		Menu with an Exit button and no Back button
 */
void Menu_FitPages(int client, Menu menu)
{
	char buffer[512];
	menu.GetTitle(buffer, sizeof(buffer));
	int title = strlen(buffer) + 1;
	
	// Empty places are lines like " \n"
	FormatEx(buffer, sizeof(buffer), " \n \n \n->0. %T\n", "Exit", client);
	int space = sizeof(buffer) - 1 - title - strlen(buffer);
	
	// SourceMod only puts 7 items on a page by itself, but there is a key for 9
	int items = menu.ItemCount;
	if(items < 10 && GetLongestPage(menu, items) <= space)
	{
		if(items > 7)
		{
			menu.Pagination = MENU_NO_PAGINATION;
			menu.ExitButton = true;	// MENU_NO_PAGINATION turns it off
		}
		return;
	}
	
	FormatEx(buffer, sizeof(buffer), "->8. %T\n->9. %T\n", "Previous", client, "Next", client);
	space -= strlen(buffer);
	
	int size = 7;
	while(size > 1 && GetLongestPage(menu, size) > space)
	{
		size--;
	}
	menu.Pagination = size;
}

// Bytes of the longest page, with this many items on a page
static int GetLongestPage(Menu menu, int size)
{
	char info[2], buffer[256];
	int style, page, longest;
	int items = menu.ItemCount;
	for(int i; i < items; i++)
	{
		if(i % size == 0)
			page = size < 7 ? (7 - size) * strlen(" \n") : 0;
		
		menu.GetItem(i, info, sizeof(info), style, buffer, sizeof(buffer));
		page += strlen("->1. \n") + strlen(buffer);
		if(page > longest)
			longest = page;
	}
	return longest;
}

static int Menu_MainMenuH(Menu menu, MenuAction action, int client, int choice)
{
	switch(action)
	{
		case MenuAction_End:
		{
			delete menu;
		}
		case MenuAction_Select:
		{
			char buffer[16];
			menu.GetItem(choice, buffer, sizeof(buffer));
			int item = StringToInt(buffer);
			
			// Access can be taken away while the menu is open
			if(item >= 0 && item < sizeof(MainMenuCommands) && !HasCommandAccess(client, MainMenuCommands[item]))
			{
				Menu_MainMenu(client);
				return 0;
			}
			
			switch(item)
			{
				case 0:
				{
					Preference_BossMenu(client);
				}
				case 1:
				{
					QueueMenu(client);
				}
				case 2:
				{
					Music_MainMenu(client);
				}
				case 3:
				{
					Menu_VoiceToggle(client, 0);
					Menu_MainMenu(client);
				}
				case 4:
				{
					Weapons_ChangeMenu(client);
				}
				case 5:
				{
					Menu_HudToggle(client, 0);
					Menu_MainMenu(client);
				}
				case 6:
				{
					Preference_DifficultyMenu(client);
				}
				case 7:
				{
					Preference_ToggleMenu(client);
				}
			}
		}
	}
	return 0;
}

static Action Menu_VoiceToggle(int client, int args)
{
	if(!CanUseCommand(client, "ff2_voice"))
		return Plugin_Handled;
	
	if(client)
	{
		Client(client).NoVoice = !Client(client).NoVoice;
		FReplyToCommand(client, "%t", Client(client).NoVoice ? "Boss Voices Disabled" : "Boss Voices Enabled");
	}
	else
	{
		ReplyToCommand(client, "[SM] %t", "Command is in-game only");
	}
	return Plugin_Handled;
}

static Action Menu_QueueMenuCmd(int client, int args)
{
	if(!CanUseCommand(client, "ff2_queue"))
		return Plugin_Handled;
	
	if(GetCmdReplySource() == SM_REPLY_TO_CONSOLE)
	{
		int[] clients = new int[MaxClients];
		int amount = Preference_GetBossQueue(clients, MaxClients, 1);
		if(amount)
		{
			for(int i; i < amount; i++)
			{
				ReplyToCommand(client, "%s%N - %d", clients[i]==client ? " " : NULL_STRING, clients[i], Preference_GetFullQueuePoints(clients[i]));
			}
		}
		else
		{
			ReplyToCommand(client, "N/A");
		}
	}
	else
	{
		Menu_Command(client);
		QueueMenu(client);
	}
	return Plugin_Handled;
}

static void QueueMenu(int client)
{
	if(!Forward_OnMenuPagePre(client, "menu.queue"))
		return;
	
	Menu menu = new Menu(Menu_QueueMenuH);
	
	SetGlobalTransTarget(client);
	
	menu.SetTitle("%t", "Queue Menu");
	
	int[] clients = new int[MaxClients];
	int amount = Preference_GetBossQueue(clients, MaxClients, 1);
	
	char buffer[64];
	bool exitButton = Menu_BackButton(client);
	for(int i; exitButton ? i < 7 : i < 8; i++)
	{
		if(i < amount)
		{
			FormatEx(buffer, sizeof(buffer), "%N - %d", clients[i], Preference_GetFullQueuePoints(clients[i]));
			menu.AddItem(NULL_STRING, buffer, clients[i] == client ? ITEMDRAW_DEFAULT : ITEMDRAW_DISABLED);
		}
		else
		{
			menu.AddItem(NULL_STRING, buffer, ITEMDRAW_SPACER);
		}
	}
	
	if(exitButton)
	{
		FormatEx(buffer, sizeof(buffer), "%t", "Back");
		menu.AddItem(NULL_STRING, buffer, ITEMDRAW_DEFAULT);
	}
	
	FormatEx(buffer, sizeof(buffer), "%t", "Reset Queue Points", Client(client).Queue);
	menu.AddItem(NULL_STRING, buffer, (!Preference_IsInParty(client) && Client(client).Queue > 0 && Cvar[PrefToggle].BoolValue) ? ITEMDRAW_DEFAULT : ITEMDRAW_DISABLED);
	
	menu.Pagination = 0;
	menu.ExitButton = true;
	Forward_OnMenuPagePost(client, "menu.queue", menu);
	menu.Display(client, MENU_TIME_FOREVER);
}

static int Menu_QueueMenuH(Menu menu, MenuAction action, int client, int choice)
{
	switch(action)
	{
		case MenuAction_End:
		{
			delete menu;
		}
		case MenuAction_Select:
		{
			if(choice == 7)
			{
				Menu_MainMenu(client);
			}
			else if(choice == 8)
			{
				ResetQueueMenu(client);
			}
			else
			{
				QueueMenu(client);
			}
		}
	}
	return 0;
}

static void ResetQueueMenu(int client)
{
	if(!Forward_OnMenuPagePre(client, "menu.reset"))
		return;
	
	Menu menu = new Menu(ResetQueueMenuH);
	
	SetGlobalTransTarget(client);
	
	menu.SetTitle("%t", "Reset Queue Points Confirm");
	
	char buffer[16];
	
	FormatEx(buffer, sizeof(buffer), "%t", "Yes");
	menu.AddItem(NULL_STRING, buffer, Client(client).Queue > 0 ? ITEMDRAW_DEFAULT : ITEMDRAW_DISABLED);
	
	FormatEx(buffer, sizeof(buffer), "%t", "No");
	menu.AddItem(NULL_STRING, buffer);
	
	menu.ExitButton = true;
	Forward_OnMenuPagePost(client, "menu.reset", menu);
	menu.Display(client, MENU_TIME_FOREVER);
}

static int ResetQueueMenuH(Menu menu, MenuAction action, int client, int choice)
{
	switch(action)
	{
		case MenuAction_End:
		{
			delete menu;
		}
		case MenuAction_Select:
		{
			if(!choice && Client(client).Queue > 0)
				Client(client).Queue = 0;
			
			QueueMenu(client);
		}
	}
	return 0;
}

static Action Menu_HudToggle(int client, int args)
{
	if(!CanUseCommand(client, "ff2_hud"))
		return Plugin_Handled;
	
	if(client)
	{
		Client(client).NoDmgHud = !Client(client).NoDmgHud;
		FReplyToCommand(client, "%t", Client(client).NoDmgHud ? "Damage Hud Disabled" : "Damage Hud Enabled");
	}
	else
	{
		ReplyToCommand(client, "[SM] %t", "Command is in-game only");
	}
	return Plugin_Handled;
}

static Action Menu_AddPointsCmd(int client, int args)
{
	if(args == 2)
	{
		char name[MAX_TARGET_LENGTH];
		GetCmdArg(2, name, sizeof(name));
		int points = StringToInt(name);
		
		GetCmdArg(1, name, sizeof(name));
		
		bool lang;
		int matches;
		int[] target = new int[MaxClients];
		if((matches = ProcessTargetString(name, client, target, MaxClients, COMMAND_FILTER_CONNECTED, name, sizeof(name), lang)) > 0)
		{
			AddQueuePoints(client, points, target, matches, name, lang);
		}
		else
		{
			ReplyToTargetError(client, matches);
		}
	}
	else if(args || GetCmdReplySource() == SM_REPLY_TO_CONSOLE || GetFeatureStatus(FeatureType_Native, "AddTargetsToMenu") != FeatureStatus_Available)
	{
		ReplyToCommand(client, "[SM] Usage: ff2_addpoints <player> <points>");
	}
	else
	{
		AddPointsMenu(client);
	}
	return Plugin_Handled;
}

static void AddPointsMenu(int client, const char[] userid = NULL_STRING)
{
	int target = userid[0] ? GetClientOfUserId(StringToInt(userid)) : 0;
	if(target)
	{
		if(!Forward_OnMenuPagePre(client, "admin.queue.points"))
			return;
		
		Menu menu = new Menu(Menu_AddPointsActionH);
		
		menu.SetTitle("%T%N\n ", "Queue Menu", client, target);
		
		menu.AddItem(userid, "1000");
		menu.AddItem(userid, "100");
		menu.AddItem(userid, "50");
		menu.AddItem(userid, "10");
		menu.AddItem(userid, "-10");
		menu.AddItem(userid, "-50");
		menu.AddItem(userid, "-500");
		
		menu.ExitBackButton = true;
		Forward_OnMenuPagePost(client, "admin.queue.points", menu);
		menu.Display(client, MENU_TIME_FOREVER);
	}
	else
	{
		if(!Forward_OnMenuPagePre(client, "admin.queue.target"))
			return;
		
		Menu menu = new Menu(Menu_AddPointsTargetH);
		
		menu.SetTitle("%T", "Queue Menu", client);
		
		AddTargetsToMenu(menu, client);
		
		Forward_OnMenuPagePost(client, "admin.queue.target", menu);
		menu.Display(client, MENU_TIME_FOREVER);
	}
}

static int Menu_AddPointsTargetH(Menu menu, MenuAction action, int client, int choice)
{
	switch(action)
	{
		case MenuAction_End:
		{
			delete menu;
		}
		case MenuAction_Select:
		{
			char userid[12];
			menu.GetItem(choice, userid, sizeof(userid));
			AddPointsMenu(client, userid);
		}
	}
	return 0;
}

static int Menu_AddPointsActionH(Menu menu, MenuAction action, int client, int choice)
{
	switch(action)
	{
		case MenuAction_End:
		{
			delete menu;
		}
		case MenuAction_Cancel:
		{
			if(choice == MenuCancel_ExitBack)
				AddPointsMenu(client);
		}
		case MenuAction_Select:
		{
			char buffer[32];
			menu.GetItem(choice, buffer, sizeof(buffer));
			
			int target[1];
			target[0] = GetClientOfUserId(StringToInt(buffer));
			if(target[0])
			{
				int points;
				switch(choice)
				{
					case 0:
						points = 1000;
					
					case 1:
						points = 100;
					
					case 2:
						points = 50;
					
					case 3:
						points = 10;
					
					case 4:
						points = -10;
					
					case 5:
						points = -50;
					
					case 6:
						points = -500;
				}
				
				GetClientName(target[0], buffer, sizeof(buffer));
				AddQueuePoints(client, points, target, 1, buffer);
			}
			
			AddPointsMenu(client);
		}
	}
	return 0;
}

static void AddQueuePoints(int client, int points, int[] target, int matches, const char[] name, bool lang = false)
{
	for(int i; i < matches; i++)
	{
		Client(target[i]).Queue += points;
		if(points < 0)
		{
			LogAction(client, target[i], "\"%L\" removed %d queue points from \"%L\"", client, -points, target[i]);
		}
		else
		{
			LogAction(client, target[i], "\"%L\" added %d queue points to \"%L\"", client, points, target[i]);
		}
	}
	
	if(points < 0)
	{
		if(lang)
		{
			FShowActivity(client, "%t", "Remove Points From", -points, name);
		}
		else
		{
			FShowActivity(client, "%t", "Remove Points From", -points, "_s", name);
		}
	}
	else if(lang)
	{
		FShowActivity(client, "%t", "Add Points To", points, name);
	}
	else
	{
		FShowActivity(client, "%t", "Add Points To", points, "_s", name);
	}
}

/**
 * Sets the title of a menu with a long text below it. The game cuts off everything after 511 bytes,
 * also the buttons, so a text that is too long is split over pages. Use this after adding the other items.
 *
 * @param client	Client index, for the language of the buttons
 * @param menu		Menu to set the title of, with at most 6 items, and Back and Exit buttons
 * @param header	Text above the long text
 * @param text		The long text
 * @param page		Page of the text to show, starting at 0. Changes to the last page if there are less
 * @param next		If the menu gets a Next button after the last page as well
 *
 * @return			True if there is another page, and the menu needs a Next button
 */
bool Menu_SetLongTitle(int client, Menu menu, const char[] header, const char[] text, int &page, bool next)
{
	char buffer[512], info[2];
	int style;
	
	// Lines are like "->1. Text\n", and " \n" when empty
	int space = sizeof(buffer) - 1 - strlen(header) - strlen("\n \n");
	for(int i; i < 7; i++)
	{
		buffer[0] = 0;
		if(i < menu.ItemCount)
			menu.GetItem(i, info, sizeof(info), style, buffer, sizeof(buffer));
		
		space -= buffer[0] ? strlen("->1. \n") + strlen(buffer) : strlen(" \n");
	}
	
	FormatEx(buffer, sizeof(buffer), " \n->8. %T\n \n->0. %T\n", "Back", client, "Exit", client);
	space -= strlen(buffer);
	
	FormatEx(buffer, sizeof(buffer), "->7. %T", "Next", client);
	int button = strlen(buffer) - strlen(" ");
	if(next)
		space -= button;
	
	int length = strlen(text);
	if(length <= space)
	{
		page = 0;
		menu.SetTitle("%s%s\n ", header, text);
		return false;
	}
	
	if(!next)
		space -= button;
	
	if(space < 64)
		space = 64;
	
	int start, size;
	for(int i; ; i++)
	{
		size = GetTextPageSize(text[start], space);
		if(i == page || start + size >= length)
		{
			page = i;
			break;
		}
		
		start += size;
	}
	
	strcopy(buffer, size + 1, text[start]);
	TrimString(buffer);
	menu.SetTitle("%s%s\n ", header, buffer);
	return start + size < length;
}

// Ends a page after a line, otherwise after a word
static int GetTextPageSize(const char[] text, int space)
{
	int length = strlen(text);
	if(length <= space)
		return length;
	
	int line, word;
	for(int i; i < space; i++)
	{
		if(text[i] == '\n')
		{
			line = i + 1;
		}
		else if(text[i] == ' ')
		{
			word = i + 1;
		}
	}
	
	if(line > space / 2)
		return line;
	
	if(word > space / 2)
		return word;
	
	// Don't cut a character in half
	int size = space;
	while(size > 1 && (text[size] & 0xC0) == 0x80)
	{
		size--;
	}
	return size;
}
