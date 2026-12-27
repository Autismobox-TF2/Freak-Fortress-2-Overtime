/*
	"special_danmaku_changes": other weapon attributes for the players while this boss is there

	void DanmakuChanges_PluginStart()
	void DanmakuChanges_LibraryAdded(const char[] name)
	void DanmakuChanges_LibraryRemoved(const char[] name)
	void DanmakuChanges_BossCreated(int client, BossData boss, bool setup)
	void DanmakuChanges_BossRemoved(int client)
	void DanmakuChanges_EntityCreated(int entity, const char[] classname)
*/

#pragma semicolon 1
#pragma newdecls required

static int CurrentWeaponChanger;
static bool ShowWeaponChanges[MAXTF2PLAYERS];

// The weapon changes of FF2R itself, but with the boss's list
#include "freak_fortress_2/core/weapons.sp"

void DanmakuChanges_PluginStart()
{
	Weapons_PluginStart();
	
	HookEvent("post_inventory_application", OnChangedInventory, EventHookMode_Post);
	HookEvent("teamplay_round_start", OnChangedRoundSetup, EventHookMode_Post);
}

void DanmakuChanges_LibraryAdded(const char[] name)
{
	Weapons_LibraryAdded(name);
}

void DanmakuChanges_LibraryRemoved(const char[] name)
{
	Weapons_LibraryRemoved(name);
}

void DanmakuChanges_EntityCreated(int entity, const char[] classname)
{
	Weapons_EntityCreated(entity, classname);
}

void DanmakuChanges_BossCreated(int client, BossData boss, bool setup)
{
	if(!setup && !CurrentWeaponChanger)
	{
		AbilityData ability = boss.GetAbility("special_danmaku_changes");
		if(ability.IsMyPlugin())
		{
			CurrentWeaponChanger = client;

			for(int target = 1; target <= MaxClients; target++)
			{
				if(client != target && IsClientInGame(target) && IsPlayerAlive(target) && !FF2R_GetBossData(target) && !FF2R_GetClientMinion(target))
				{
					ShowWeaponChanges[target] = true;
					TF2_RemoveAllItems(target);
					
					int entity, i;
					while(TF2U_GetWearable(client, entity, i))
					{
						TF2Tools_RemoveWearable(client, entity);
					}

					TF2Tools_RegeneratePlayer(target);
				}
			}
		}
	}
}

void DanmakuChanges_BossRemoved(int client)
{
	if(CurrentWeaponChanger == client)
		CurrentWeaponChanger = 0;
}

static void OnChangedRoundSetup(Event event, const char[] name, bool dontBroadcast)
{
	for(int client = 1; client <= MaxClients; client++)
	{
		ShowWeaponChanges[client] = false;
	}
}

static void OnChangedInventory(Event event, const char[] name, bool dontBroadcast)
{
	int userid = event.GetInt("userid");
	int client = GetClientOfUserId(userid);
	if(client)
	{
		if(ShowWeaponChanges[client])
		{
			ShowWeaponChanges[client] = false;

			DataPack pack;
			CreateDataTimer(2.4, ShowWeaponChangeTimer, pack, TIMER_FLAG_NO_MAPCHANGE|TIMER_REPEAT);
			pack.WriteCell(userid);
			pack.WriteCell(0);
		}
	}
}

static Action ShowWeaponChangeTimer(Handle timer, DataPack pack)
{
	pack.Reset();
	int client = GetClientOfUserId(pack.ReadCell());
	if(client)
	{
		int slot = pack.ReadCell();

		int weapon = TF2U_GetPlayerLoadoutEntity(client, slot);
		if(weapon != -1)
			Weapons_ShowChanges(client, weapon);
		
		if(slot < 3)
			GivePlayerAmmo(client, 999, slot + 1, true);
		
		if(slot < 6)
		{
			pack.Position--;
			pack.WriteCell(slot + 1, false);
			return Plugin_Continue;
		}
	}

	return Plugin_Stop;
}

bool Weapons_ConfigEnabled()
{
	return CurrentWeaponChanger != 0;
}

ConfigMap FindMatchingLoadout()
{
	return FF2R_GetBossData(CurrentWeaponChanger).GetAbility("special_danmaku_changes");
}

void PrintSayText2(int client, int author, bool chat = true, const char[] message, const char[] param1 = NULL_STRING, const char[] param2 = NULL_STRING, const char[] param3 = NULL_STRING, const char[] param4 = NULL_STRING)
{
	BfWrite bf = view_as<BfWrite>(StartMessageOne("SayText2", client, USERMSG_RELIABLE|USERMSG_BLOCKHOOKS)); 
	
	bf.WriteByte(author);
	bf.WriteByte(chat);
	
	bf.WriteString(message); 
	
	bf.WriteString(param1); 
	bf.WriteString(param2); 
	bf.WriteString(param3);
	bf.WriteString(param4);
	
	EndMessage();
}
