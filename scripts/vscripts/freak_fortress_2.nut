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
	local bFound = hStart != null && hGoal != null
	if(bFound && hStart != hGoal)
	{
		// Arena doors can stay marked as blocked after they open, so look through them when there's no other way
		local iTeam = activator.GetTeam()
		bFound = NavMesh.GetNavAreasFromBuildPath(hStart, hGoal, vecGoal, 0.0, iTeam, false, tAreas)
		if(!bFound)
		{
			tAreas = {}
			bFound = NavMesh.GetNavAreasFromBuildPath(hStart, hGoal, vecGoal, 0.0, iTeam, true, tAreas)
		}
	}

	if(!bFound)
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
		local vecStep = iHow < 4 ? hLast.ComputeClosestPointInPortal(hArea, iHow, vecFrom) : hArea.GetCenter()
		strPath += format("%.0f %.0f %.0f ", vecStep.x, vecStep.y, hArea.GetZ(vecStep))
		vecFrom = vecStep
		hLast = hArea
		iCount++
	}

	_FF2_CallPawn("botpath", {type = 3, path = strPath})
}
