SCRIPT_VERSION <- 4
/*
	VScript script for calling special functions for Freak Fortress 2: Rewrite
*/

function _FF2_GetAttribute(strName)
{
	local flDefault = -999.9;
	local flResult = ("GetCustomAttribute" in activator) ? activator.GetCustomAttribute(strName, flDefault) : activator.GetAttribute(strName, flDefault)

	if(flResult == flDefault)
	{
		local m = activator.GetScriptScope()
		if(m == null || !("ff2attributes" in m) || !(strName in m.ff2attributes))
			return

		flResult = m.ff2attributes[strName]
	}

	_FF2_CallPawn("returning", {returnfloat = flResult})
}

function _FF2_SetAttribute(strName, flValue)
{
	if("AddCustomAttribute" in activator)
	{
		activator.AddCustomAttribute(strName, flValue, -1.0)
	}
	else
	{
		activator.AddAttribute(strName, flValue, -1.0)
	}

	activator.ValidateScriptScope()
	local m = activator.GetScriptScope()
	if(!("ff2attributes" in m))
		m.ff2attributes <- {}

	m.ff2attributes[strName] <- flValue
}

function _FF2_RemoveAttribute(strName)
{
	if("RemoveCustomAttribute" in activator)
	{
		activator.RemoveCustomAttribute(strName)
	}
	else
	{
		activator.RemoveAttribute(strName)
	}

	local m = activator.GetScriptScope()
	if(m != null && ("ff2attributes" in m) && (strName in m.ff2attributes))
		delete m.ff2attributes[strName]
}

function _FF2_RemoveAllAttributes(bRemove)
{
	local bCustom = ("RemoveCustomAttribute" in activator)

	local m = activator.GetScriptScope()
	if(m != null && ("ff2attributes" in m))
	{
		if(bRemove)
		{
			foreach(strName, flValue in m.ff2attributes)
			{
				if(bCustom)
				{
					activator.RemoveCustomAttribute(strName)
				}
				else
				{
					activator.RemoveAttribute(strName)
				}
			}
		}

		delete m.ff2attributes
	}
}

function _FF2_CallPawn(strEvent, tTable)
{
	tTable.id <- "freak_fortress_2"
	tTable.event <- strEvent
	SendGlobalGameEvent("tf_map_time_remaining", tTable)
}

// The nearest point on the edge between two areas that isn't too close to a corner
function _FF2_BotStep(hFrom, hTo, iDir, vecFrom)
{
	local vecMin = hFrom.GetCorner(0)
	local vecMax = hFrom.GetCorner(2)
	local vecMin2 = hTo.GetCorner(0)
	local vecMax2 = hTo.GetCorner(2)
	local strAcross = iDir == 0 || iDir == 2 ? "x" : "y"
	local flMin = (vecMin[strAcross] > vecMin2[strAcross] ? vecMin[strAcross] : vecMin2[strAcross]) + 40.0
	local flMax = (vecMax[strAcross] < vecMax2[strAcross] ? vecMax[strAcross] : vecMax2[strAcross]) - 40.0
	local flValue = vecFrom[strAcross]

	if(flMin > flMax)
		flValue = (flMin + flMax) / 2.0
	else if(flValue < flMin)
		flValue = flMin
	else if(flValue > flMax)
		flValue = flMax

	if(iDir == 0)
		return Vector(flValue, vecMin.y, 0.0)
	if(iDir == 1)
		return Vector(vecMax.x, flValue, 0.0)
	if(iDir == 2)
		return Vector(flValue, vecMax.y, 0.0)
	return Vector(vecMin.x, flValue, 0.0)
}

_FF2_BotDangers <- []
_FF2_BotDangersAt <- -1.0

// The areas in which the map hurts players a lot, such as pits, by trigger
function _FF2_GetBotDangers()
{
	// The entities are new after a round restart
	if(_FF2_BotDangersAt >= 0.0 && Time() >= _FF2_BotDangersAt && Time() < _FF2_BotDangersAt + 5.0)
		return _FF2_BotDangers

	_FF2_BotDangersAt = Time()
	_FF2_BotDangers.clear()

	local hTrigger = null
	while((hTrigger = Entities.FindByClassname(hTrigger, "trigger_hurt")) != null)
	{
		if(NetProps.GetPropFloat(hTrigger, "m_flDamage") < 20.0)
			continue

		local tAreas = {}
		NavMesh.GetNavAreasOverlappingEntityExtent(hTrigger, tAreas)
		if(tAreas.len() > 0)
			_FF2_BotDangers.append({trigger = hTrigger, areas = tAreas})
	}

	return _FF2_BotDangers
}

// If a trigger can hurt a team now
function _FF2_IsBotDanger(hTrigger, iTeam)
{
	if(!hTrigger.IsValid() || NetProps.GetPropBool(hTrigger, "m_bDisabled"))
		return false

	local hFilter = NetProps.GetPropEntity(hTrigger, "m_hFilter")
	if(hFilter == null)
		return true

	// Other filters are for special cases
	if(hFilter.GetClassname() != "filter_activator_tfteam")
		return false

	return (hFilter.GetTeam() == iTeam) != NetProps.GetPropBool(hFilter, "m_bNegated")
}

// Finds the areas between two areas, around places where the map hurts players
function _FF2_BotAreas(hStart, hGoal, vecGoal, iTeam, tAreas)
{
	local iBlocked = 1	// TF_NAV_BLOCKED
	local aMarked = []
	local bResult = true
	local bInside = false

	foreach(tDanger in _FF2_GetBotDangers())
	{
		if(!_FF2_IsBotDanger(tDanger.trigger, iTeam))
			continue

		foreach(hArea in tDanger.areas)
		{
			if(hArea == hGoal)
				bResult = false
			else if(hArea == hStart)
				bInside = true
			else if(!hArea.HasAttributeTF(iBlocked))
				aMarked.append(hArea)
		}
	}

	// TF2's own bots use the same areas, so only mark them for this search
	if(bInside)
		aMarked.clear()

	if(bResult)
	{
		foreach(hArea in aMarked)
			hArea.SetAttributeTF(iBlocked)

		bResult = NavMesh.GetNavAreasFromBuildPath(hStart, hGoal, vecGoal, 0.0, iTeam, false, tAreas)

		foreach(hArea in aMarked)
			hArea.ClearAttributeTF(iBlocked)
	}

	return bResult
}

// Finds the way from a bot (the activator) to a position over the navigation mesh
// "type" is 0 if it isn't a TFBot, 1 without a navigation mesh, 2 if there's no way, 3 if there is
function _FF2_BotPath(flX, flY, flZ)
{
	if(!activator.IsBotOfType(1337))
	{
		_FF2_CallPawn("botpath", {type = 0, path = ""})
		return
	}

	if(NavMesh.GetNavAreaCount() < 1)
	{
		_FF2_CallPawn("botpath", {type = 1, path = ""})
		return
	}

	local vecGoal = Vector(flX, flY, flZ)
	local vecFrom = activator.GetOrigin()
	local hStart = activator.GetLastKnownArea()
	if(hStart == null)
		hStart = NavMesh.GetNearestNavArea(vecFrom, 512.0, false, true)

	local hGoal = NavMesh.GetNearestNavArea(vecGoal, 512.0, false, true)
	local tAreas = {}
	if(hStart == null || hGoal == null || (hStart != hGoal && !_FF2_BotAreas(hStart, hGoal, vecGoal, activator.GetTeam(), tAreas)))
	{
		_FF2_CallPawn("botpath", {type = 2, path = ""})
		return
	}

	// The areas go from the goal back to the bot, only the first few steps are needed
	local strPath = ""
	local hLast = hStart
	local iCount = 0
	for(local i = tAreas.len() - 1; i >= 0 && iCount < 8; i--)
	{
		local hArea = tAreas["area" + i]
		local iHow = hArea.GetParentHow()
		local vecStep = iHow < 4 ? _FF2_BotStep(hLast, hArea, iHow, vecFrom) : hArea.GetCenter()
		strPath += format("%.0f %.0f %.0f ", vecStep.x, vecStep.y, hArea.GetZ(vecStep))
		vecFrom = vecStep
		hLast = hArea
		iCount++
	}

	_FF2_CallPawn("botpath", {type = 3, path = strPath})
}
