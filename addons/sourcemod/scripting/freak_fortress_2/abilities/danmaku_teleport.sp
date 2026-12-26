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

					if(TryTeleport(client, ability))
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

// From sarysa
static bool TryTeleport(int client, ConfigData ability)
{
	float size = GetEntPropFloat(client, Prop_Send, "m_flModelScale");
	float startPos[3], endPos[3], testPos[3], tmpPos[3];
	int team = GetClientTeam(client);
	GetClientEyePosition(client, startPos);
	GetClientEyeAngles(client, tmpPos);
	TR_TraceRayFilter(startPos, tmpPos, MASK_PLAYERSOLID, RayType_Infinite, TraceRay_TeamPlayers, team);
	TR_GetEndPosition(endPos);

	// don't even try if the distance is less than 82
	float distance = GetVectorDistance(startPos, endPos);
	if(distance < 82.0)
		return false;
	
	float maxDist = ability.GetFloat("distance", 9999.9);
	
	if(maxDist > (distance - 1.0))
		maxDist = distance - 1.0;	// shave just a tiny bit off the end position so our point isn't directly on top of a wall
	
	ConstrainDistance(startPos, endPos, distance, maxDist);
		
	float mins[3] = {-24.0, -24.0, 0.0};
	float maxs[3] = {24.0, 24.0, 82.0};
	ScaleVector(mins, size);
	ScaleVector(maxs, size);
	
	// now for the tests. I go 1 extra on the standard mins/maxs on purpose.
	bool found = false;
	for(int x; x < 3; x++)
	{
		if(found)
			break;

		float xOffset;
		if(x == 1)
		{
			xOffset = 12.5 * size;
		}
		else if(x != 0)
		{
			xOffset = 25.0 * size;
		}
		
		if(endPos[0] < startPos[0])
		{
			testPos[0] = endPos[0] + xOffset;
		}
		else if(endPos[0] > startPos[0])
		{
			testPos[0] = endPos[0] - xOffset;
		}
		else if(xOffset != 0.0)
		{
			break; // super rare but not impossible, no sense wasting on unnecessary tests
		}
	
		for(int y; y < 3; y++)
		{
			if(found)
				break;

			float yOffset;
			if(y == 1)
			{
				yOffset = 12.5 * size;
			}
			else if(y != 0)
			{
				yOffset = 25.0 * size;
			}

			if(endPos[1] < startPos[1])
			{
				testPos[1] = endPos[1] + yOffset;
			}
			else if(endPos[1] > startPos[1])
			{
				testPos[1] = endPos[1] - yOffset;
			}
			else if(yOffset != 0.0)
			{
				break; // super rare but not impossible, no sense wasting on unnecessary tests
			}
		
			for(int z; z < 3; z++)
			{
				if(found)
					break;

				float zOffset;
				if(z == 1)
				{
					zOffset = 41.5 * size;
				}
				else if(z != 0)
				{
					zOffset = 83.0 * size;
				}

				if(endPos[2] < startPos[2])
				{
					testPos[2] = endPos[2] + zOffset;
				}
				else if(endPos[2] > startPos[2])
				{
					testPos[2] = endPos[2] - zOffset;
				}
				else if(zOffset != 0.0)
				{
					break; // super rare but not impossible, no sense wasting on unnecessary tests
				}

				// before we test this position, ensure it has line of sight from the point our player looked from
				// this ensures the player can't teleport through walls
				Handle trace = TR_TraceRayFilterEx(endPos, testPos, MASK_PLAYERSOLID, RayType_EndPoint, TraceRay_WallsOnly);
				TR_GetEndPosition(tmpPos, trace);
				delete trace;

				if(testPos[0] != tmpPos[0] || testPos[1] != tmpPos[1] || testPos[2] != tmpPos[2])
					continue;
				
				// isspotstuck
				trace = TR_TraceHullFilterEx(testPos, testPos, mins, maxs, MASK_PLAYERSOLID, TraceRay_TeamPlayers, team);
				found = !TR_DidHit(trace);
				delete trace;
			}
		}
	}
	
	if(!found)
		return false;
	
	TeleportEntity(client, testPos, _, ability.GetBool("preserve") ? NULL_VECTOR : {0.0, 0.0, 0.0});
	FF2R_EmitBossSoundToAll("sound_danmaku_teleport", client);

	char buffer[64];
	if(ability.GetString("oldparticle", buffer, sizeof(buffer)))
		ParticleEffectAt(startPos, buffer);
	
	if(ability.GetString("newparticle", buffer, sizeof(buffer)))
		ParticleEffectAt(testPos, buffer);
	
	// empty clip?
	if(ability.GetBool("emptyclip"))
	{
		int weapon = GetEntPropEnt(client, Prop_Send, "m_hActiveWeapon");
		if(weapon != -1)
		{
			int clip = GetEntProp(weapon, Prop_Send, "m_iClip1");
			if(clip > 0)
			{
				int type = GetEntProp(weapon, Prop_Send, "m_iPrimaryAmmoType");
				if(type >= 0)
					SetEntProp(client, Prop_Data, "m_iAmmo", GetEntProp(client, Prop_Data, "m_iAmmo", _, type) + clip, _, type);
				
				SetEntProp(weapon, Prop_Send, "m_iClip1", 0);
			}
		}
	}
	
	// attack delay?
	float delay = ability.GetFloat("delay");
	if(delay > 0.0)
	{
		delay += GetGameTime();
		
		float current = GetEntPropFloat(client, Prop_Send, "m_flNextAttack");
		if(delay > current)
			SetEntPropFloat(client, Prop_Send, "m_flNextAttack", delay);
	}
		
	return true;
}

static void ConstrainDistance(const float startPoint[3], float endPoint[3], float distance, float maxDistance)
{
	float constrainFactor = maxDistance / distance;

	for(int i; i < 3; i++)
	{
		endPoint[i] = ((endPoint[i] - startPoint[i]) * constrainFactor) + startPoint[i];
	}
}

static int ParticleEffectAt(const float position[3], const char[] effectName, float duration = 0.1)
{
	int particle = CreateEntityByName("info_particle_system");
	if(particle != -1)
	{
		TeleportEntity(particle, position);
		DispatchKeyValue(particle, "effect_name", effectName);
		DispatchSpawn(particle);
		ActivateEntity(particle);
		AcceptEntityInput(particle, "start");

		if(duration > 0.0)
		{
			char buffer[64];
			FormatEx(buffer, sizeof(buffer), "OnUser1 !self:Kill::%.1f:1", duration);
			SetVariantString(buffer);
			AcceptEntityInput(particle, "AddOutput");
			AcceptEntityInput(particle, "FireUser1");
		}
	}

	return particle;
}

static bool TraceRay_TeamPlayers(int entity, int mask, any data)
{
	if(entity > 0 && entity <= MaxClients)
		return GetClientTeam(entity) != data;
	
	return IsValidEntity(entity);
}

static bool TraceRay_WallsOnly(int entity, int mask)
{
	return false;
}
