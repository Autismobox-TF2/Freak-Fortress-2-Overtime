/*
	"rage_danmaku_teleport": teleport charges that the boss uses with a button

	void DanmakuTeleport_PluginStart()
	void DanmakuTeleport_Rage(int client, AbilityData ability)
	void DanmakuTeleport_BossRemoved(int client)
	void DanmakuTeleport_RunCmdPost(int client, int buttons)
*/

#pragma semicolon 1
#pragma newdecls required

static Handle SyncHudTele;
static int PointTeleports[MAXTF2PLAYERS];

void DanmakuTeleport_PluginStart()
{
	SyncHudTele = CreateHudSynchronizer();
}

void DanmakuTeleport_Rage(int client, AbilityData ability)
{
	if(!PointTeleports[client])
	{
		AbilityData cfg = FF2R_GetBossData(client).GetAbility("special_mobility");
		if(cfg)
		{
			cfg.SetBool("incooldown", true);
			cfg.SetFloat("delayfor", GetGameTime() + 9999.9);
		}
	}

	if(ability.GetBool("add", true))
	{
		PointTeleports[client] += ability.GetInt("charges", 1);
	}
	else
	{
		PointTeleports[client] = ability.GetInt("charges", 1);
	}
}

void DanmakuTeleport_BossRemoved(int client)
{
	PointTeleports[client] = 0;
}

void DanmakuTeleport_RunCmdPost(int client, int buttons)
{
	if(PointTeleports[client])
	{
		BossData boss = FF2R_GetBossData(client);
		AbilityData ability;
		if(boss && (ability = boss.GetAbility("rage_danmaku_teleport")))
		{
			if(IsPlayerAlive(client))
			{
				bool hud;
				int holding = ability.GetInt("_holding");
				int button = ability.GetInt("button", 11);
				float gameTime = GetGameTime();

				if(holding)
				{
					if(!(buttons & (1 << button)))
					{
						holding = 0;
						ability.SetInt("_holding", 0);
					}
				}
				else if(buttons & (1 << button))
				{
					hud = true;

					if(TeleportToLook(client, ability, "sound_danmaku_teleport"))
					{
						holding = 1;

						PointTeleports[client]--;
						if(PointTeleports[client] < 1)
						{
							AbilityData cfg = boss.GetAbility("special_mobility");
							if(cfg)
							{
								cfg.SetBool("incooldown", true);
								cfg.SetFloat("delayfor", GetGameTime() + 1.0);
							}
						}
					}
					else
					{
						holding = 2;
						ClientCommand(client, "playgamesound common/wpn_denyselect.wav");
					}

					ability.SetInt("_holding", holding);
				}
				
				if(!(buttons & IN_SCORE) && (hud || ability.GetFloat("hudin") < gameTime) && GameRules_GetRoundState() != RoundState_TeamWin)
				{
					if(PointTeleports[client])
					{
						ability.SetFloat("hudin", gameTime + 0.09);
						
						SetGlobalTransTarget(client);
						
						char help[32];
						if(holding)
						{
							strcopy(help, sizeof(help), "Boss Mobility Release");
						}
						else
						{
							FormatEx(help, sizeof(help), "Boss Click %d", button);
						}

						SetHudTextParams(-1.0, 0.88, 0.1, 255, holding ? 64 : 255, holding ? 64 : 255, 255);

						if(holding == 2)
						{
							ShowSyncHudText(client, SyncHudTele, "%t%t", "Danmaku Teleport Stuck", help);
						}
						else
						{
							ShowSyncHudText(client, SyncHudTele, "%t%t", holding ? "Danmaku Teleport Not Ready" : "Danmaku Teleport Ready", PointTeleports[client], help);
						}
					}
					else
					{
						ClearSyncHud(client, SyncHudTele);
					}
				}
			}
		}
	}
}
