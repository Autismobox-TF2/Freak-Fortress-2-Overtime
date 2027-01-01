// Scratch: real abilities in the slots of rage_target_each
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <tf2>
#include <tf2_stocks>
#include <cfgmap>
#include <ff2r>
#pragma semicolon 1
#pragma newdecls required
#define MAXTF2PLAYERS MAXPLAYERS+1
#include "freak_fortress_2/parts.sp"
int Phase, Frames, Case, Boss, Marked;
float Until;
float Hurt[MAXTF2PLAYERS]; int Hits[MAXTF2PLAYERS];
int Slots[] = { 100, 120, 130, 140, 150, 180, 181, 182, 160, 170 };
void Say(const char[] format, any ...)
{
	char buffer[1024]; VFormat(buffer, sizeof(buffer), format, 2);
	PrintToServer("[TEST] %s", buffer);
}
public void OnClientPutInServer(int client) { SDKHook(client, SDKHook_OnTakeDamageAlivePost, Damage); }
public void Damage(int victim, int attacker, int inflictor, float damage, int type, int weapon, const float force[3], const float pos[3], int custom) { Hurt[victim] += damage; Hits[victim]++; }
void Report(const char[] when)
{
	char text[700];
	for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && (Hits[c] || (GetEntityFlags(c) & FL_FROZEN) || GetEntityMoveType(c) == MOVETYPE_NONE) && GetClientTeam(c) > 1)
		Format(text, sizeof(text), "%s | %d: %d hits %.0f%s%s", text, c, Hits[c], Hurt[c], (GetEntityFlags(c) & FL_FROZEN) || GetEntityMoveType(c) == MOVETYPE_NONE ? " frozen" : "", IsPlayerAlive(c) ? "" : " dead");
	BossData boss = FF2R_GetBossData(Boss);
	Say("  %s: boss %d %s, rage %.0f, target %s%s", when, Boss, boss ? "is boss" : "is no boss", boss ? boss.GetCharge(0) : -1.0, boss && GetClientOfUserId(boss.GetInt("target userid")) == Marked ? "same" : "CHANGED", text);
}
public void OnGameFrame()
{
	if(++Frames < 300 || GetGameTime() < Until) return;
	switch(Phase)
	{
		case 0:
		{
			ServerCommand("mp_waitingforplayers_cancel 1");
			for(int i; i < 10; i++) ServerCommand("bot -team %s -class soldier", i % 2 ? "red" : "blue");
			Until = GetGameTime() + 5.0; Phase = 1;
		}
		case 1:
		{
			if(GameRules_GetRoundState() != RoundState_Stalemate) return;
			Boss = 0;
			for(int c = 1; c <= MaxClients; c++) if(IsClientInGame(c) && IsPlayerAlive(c) && FF2R_GetBossData(c)) Boss = c;
			if(!Boss) return;
			Until = GetGameTime() + 1.0; Phase = 2;
		}
		case 2:
		{
			if(Case >= sizeof(Slots)) { Say("DONE core"); Say("DONE abilities"); Phase = 9; ServerCommand("quit"); return; }
			int at; Marked = 0;
			for(int c = 1; c <= MaxClients; c++)
			{
				Hurt[c] = 0.0; Hits[c] = 0;
				if(!IsClientInGame(c) || !IsPlayerAlive(c) || c == Boss) continue;
				float pos[3]; pos[0] = -300.0 + 150.0 * (at % 5); pos[1] = -500.0 - 200.0 * (at / 5); pos[2] = 1.0; 
				if(at == 1) { pos[0] = -300.0; pos[1] = -450.0; }	// Close to the first one
				TeleportEntity(c, pos); SetEntityHealth(c, 2000); Marked = at == 8 ? c : Marked ? Marked : 0; at++;
			}
			float pos[3] = {-300.0, -350.0, 1.0}; TeleportEntity(Boss, pos);
			BossData boss = FF2R_GetBossData(Boss);
			boss.SetInt("target userid", Marked ? GetClientUserId(Marked) : 0);
			boss.SetCharge(0, 10.0);
			Say("SLOT %d, %d enemies, target %d", Slots[Case], at, Marked);
			int real = Slots[Case] == 181 || Slots[Case] == 182 ? 185 : Slots[Case];
			FF2R_DoBossSlot(Boss, real);
			if(real == 185)	// The closest one dies or leaves during the wait, and everyone else stays
			{
				int players[MAXTF2PLAYERS]; GetGroupWithin(Boss, Group_Nearest, NO_LIMIT, 0.0, players);
				Say("  %d %s", players[0], Slots[Case] == 181 ? "dies" : "leaves");
				if(Slots[Case] == 181) ForcePlayerSuicide(players[0]); else KickClient(players[0]);
			}
			Report("at once");
			Until = GetGameTime() + 0.2; Phase = 3;
		}
		case 3: { Report("0.2 s later"); Until = GetGameTime() + 1.5; Phase = 4; }
		case 4: { Report("1.7 s later"); Phase = Slots[Case] == 160 || Slots[Case] == 170 ? 5 : 2; Until = GetGameTime() + (Phase == 5 ? 8.0 : 0.5); Case++; if(Phase == 5 && Case >= sizeof(Slots)) Phase = 2; }
		case 5: Phase = 1;
	}
}
