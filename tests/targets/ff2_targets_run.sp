// Scratch: "shocks" of rage_smite and "speed" of special_anchor
#include <sourcemod>
#include <sdktools>
#include <tf2>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>
#pragma semicolon 1
#pragma newdecls required

int Boss, Enemy, Phase, Frames, Case, Hits, Last;
float Until, Next;
bool Duck;
char Shocks[][] = {"(none)", "true", "false", ""};
char Speeds[][] = {"(none)", "175.0", "0", "null", "-1"};

void Say(const char[] format, any ...)
{
	char buffer[1024]; VFormat(buffer, sizeof(buffer), format, 2);
	char path[PLATFORM_MAX_PATH]; BuildPath(Path_SM, path, sizeof(path), "logs/targets.log");
	File file = OpenFile(path, "a"); file.WriteLine("%s", buffer); delete file;
	PrintToServer("[TEST] %s", buffer);
}

void Fresh()
{
	int team = GetClientTeam(Boss);
	FF2R_CreateBoss(Boss, FF2R_GetSpecialData(0), team);
	if(!IsPlayerAlive(Boss)) TF2_RespawnPlayer(Boss);
	if(!IsPlayerAlive(Enemy)) TF2_RespawnPlayer(Enemy);
}

public void OnGameFrame()
{
	if(++Frames < 300) return;
	float now = GetGameTime();
	if(Phase == 4 && IsClientInGame(Enemy))
	{
		int health = GetClientHealth(Enemy);
		if(health < Last) { Hits++; Say("  %.2f: -%d, speed %.0f", 9.0 - (Until - now), Last - health, GetEntPropFloat(Enemy, Prop_Send, "m_flMaxspeed")); }
		Last = health;
	}
	if(Phase == 7 && now >= Next)
	{
		Next = now + 0.5;
		Say("  %.1f: maxspeed %.0f ducked %d resist %d megaheal %d", 5.0 - (Until - now), GetEntPropFloat(Boss, Prop_Send, "m_flMaxspeed"), (GetEntityFlags(Boss) & FL_DUCKING) != 0, TF2_IsPlayerInCondition(Boss, TFCond_InHealRadius), TF2_IsPlayerInCondition(Boss, TFCond_MegaHeal));
	}
	if(now < Until) return;
	switch(Phase)
	{
		case 0:
		{
			ServerCommand("mp_waitingforplayers_cancel 1");
			for(int i; i < 6; i++) ServerCommand("bot -team %s -class soldier", i % 2 ? "red" : "blue");
			Until = now + 5.0; Phase = 1;
		}
		case 1:
		{
			if(GameRules_GetRoundState() != RoundState_Stalemate) return;
			Boss = Enemy = 0;
			for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && !IsClientSourceTV(c) && FF2R_GetBossData(c)) Boss = c;
			if(!Boss) return;
			for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && !IsClientSourceTV(c) && c != Boss && IsPlayerAlive(c) && GetClientTeam(c) != GetClientTeam(Boss)) Enemy = c;
			if(!Enemy) return;
			Until = now + 1.0; Phase = 2;
		}
		case 2:
		{
			if(Case >= sizeof(Shocks)) { Case = 0; Phase = 5; return; }
			Fresh(); Until = now + 1.0; Phase = 3;
		}
		case 3:
		{
			BossData boss = FF2R_GetBossData(Boss);
			if(Case) boss.GetAbility("rage_smite").SetString("shocks", Shocks[Case]);
			SetEntityHealth(Enemy, 3000); Last = 3000; Hits = 0;
			Say("SMITE shocks %s, max health %d", Shocks[Case], GetEntProp(Enemy, Prop_Data, "m_iMaxHealth"));
			FF2R_DoBossSlot(Boss, 1000, 1000);
			Until = now + 9.0; Phase = 4;
		}
		case 4: { Say("RESULT shocks %s: %d hits, %d damage", Shocks[Case], Hits, 3000 - Last); Case++; Phase = 2; }
		case 5:
		{
			if(Case >= sizeof(Speeds))
			{
				static const char Extras[][] = {"(none)", "", "65", "159"};
				for(int i; i < sizeof(Extras); i++)
				{
					Fresh();
					for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && c != Boss && IsPlayerAlive(c)) { TF2_AddCondition(c, view_as<TFCond>(16), 20.0); TF2_AddCondition(c, view_as<TFCond>(65), 20.0); }
					TF2_RemoveCondition(Boss, view_as<TFCond>(16)); TF2_RemoveCondition(Boss, view_as<TFCond>(65));
					if(i) FF2R_GetBossData(Boss).GetAbility("rage_steal_conditions").SetString("extra", Extras[i]);
					FF2R_DoBossSlot(Boss, 1001, 1001);
					Say("STEAL extra %s: boss has 16 %d, 65 %d", Extras[i], TF2_IsPlayerInCondition(Boss, view_as<TFCond>(16)), TF2_IsPlayerInCondition(Boss, view_as<TFCond>(65)));
				}
			 Say("DONE core"); Say("DONE abilities"); ServerCommand("quit"); Phase = 9; Until = now + 99.0; return; }
			Duck = false; Fresh(); Until = now + 1.5; Phase = 6;
		}
		case 6:
		{
			if(Case) FF2R_GetBossData(Boss).GetAbility("special_anchor").SetString("speed", Speeds[Case]);
			Say("ANCHOR speed %s", Speeds[Case]);
			Duck = true; Next = 0.0; Until = now + 5.0; Phase = 7;
		}
		case 7: { Case++; Phase = 5; }
	}
}

public Action OnPlayerRunCmd(int client, int &buttons, int &impulse, float vel[3], float angles[3])
{
	if(client != Boss || !Duck) return Plugin_Continue;
	buttons |= IN_DUCK;
	return Plugin_Changed;
}
