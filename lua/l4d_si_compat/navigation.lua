-- Opt-in Hunter navigation for hosts that have independently admitted a NAV-only map.
-- Only the ordinary VJ chase schedule is extended; attack and movement authority stay with VJ.
local Navigation = {}
local scheduleName = "L4DSI_NAV_PURSUIT"
Navigation.ScheduleName = scheduleName

function Navigation.ClearSegment(start, goal, mins, maxs, filter)
	local offset = Vector(0, 0, 5)
	local trace = util.TraceHull({
		start = start + offset, endpos = goal + offset,
		mins = mins or Vector(-13, -13, 0), maxs = maxs or Vector(13, 13, 62),
		mask = filter and MASK_NPCSOLID or MASK_SOLID_BRUSHONLY, filter = filter
	})
	return not trace.Hit, trace
end

local function routeBetween(start, goal, clear)
	if start:DistToSqr(goal) > 900 * 900 then return end
	local first = navmesh.GetNearestNavArea(start, false, 96, true, true)
	local last = navmesh.GetNearestNavArea(goal, false, 96, true, true)
	if not IsValid(first) or not IsValid(last) then return end
	if not clear(start, first:GetCenter()) or not clear(last:GetCenter(), goal) then return end

	local queue = {{area = first, center = first:GetCenter(), depth = 1}}
	local visited = {[first:GetID()] = true}
	for index = 1, 128 do
		local entry = queue[index]
		if not entry then return end
		if entry.area == last then
			local route = {goal}
			while entry do
				table.insert(route, 1, entry.center)
				entry = entry.parent
			end
			return route
		end
		if entry.depth >= 12 then continue end
		for _, neighbor in ipairs(entry.area:GetAdjacentAreas()) do
			if #queue >= 128 then break end
			local id = neighbor:GetID()
			local center = neighbor:GetCenter()
			if not visited[id] and not neighbor:IsBlocked()
				and math.abs(center.z - entry.center.z) <= 25 and center:DistToSqr(entry.center) <= 240 * 240
				and clear(entry.center, center) then
				visited[id] = true
				queue[#queue + 1] = {area = neighbor, center = center, depth = entry.depth + 1, parent = entry}
			end
		end
	end
end

local function canPursue(actor, enemy)
	local navType = actor:GetNavType()
	return IsValid(enemy) and enemy:Health() > 0 and not actor.Dead and not actor.IsGhosted
		and not actor.HasEnemyIncapacitated and not actor.IsIncapacitating and not actor.VJ_IsBeingControlled
		and not actor.AttackType and not actor.Flinching and not actor.DisableChasingEnemy
		and actor.MovementType == VJ_MOVETYPE_GROUND and navType ~= NAV_JUMP and navType ~= NAV_CLIMB
		and actor:IsOnGround() and not GetConVar("ai_disabled"):GetBool()
end

function Navigation.Enable(actor)
	if not IsValid(actor) or actor:GetClass() ~= "npc_vj_l4d2_hunter" or actor.L4DSINavEnabled then return false end
	if not navmesh.IsLoaded() or not VJ_Nodegraph or VJ_Nodegraph:GetNodegraph().NodeCount ~= 0 then return false end
	local nativeChase = actor.SCHEDULE_ALERT_CHASE
	local nativeThink = actor.OnThinkActive
	local mins, maxs = actor:GetCollisionBounds()
	local route, goal, target, index, owned, ownedWaypoint
	local nextPlan = 0
	local function clear(from, to)
		return Navigation.ClearSegment(from, to, mins, maxs, {actor, actor:GetEnemy()})
	end

	local function clearRoute()
		if owned and actor.CurrentSchedule == owned then actor:StopCurrentSchedule() end
		route, goal, target, index, owned, ownedWaypoint = nil, nil, nil, nil, nil, nil
	end

	function actor:OnThinkActive()
		nativeThink(self)
		if route and (self:GetEnemy() ~= target or not canPursue(self, target)) then clearRoute() end
	end

	function actor:SCHEDULE_ALERT_CHASE(doLOSChase)
		local enemy, position = self:GetEnemy(), self:GetPos()
		local destination = IsValid(enemy) and self:GetEnemyLastKnownPos()
		if not destination or not canPursue(self, enemy) or clear(position, destination) then
			clearRoute()
			return nativeChase(self, doLOSChase)
		end

		if route and (enemy ~= target or goal:DistToSqr(destination) > 64 * 64) then clearRoute() end
		if not route then
			if CurTime() < nextPlan then return nativeChase(self, doLOSChase) end
			nextPlan = CurTime() + 1
			route = routeBetween(position, destination, clear)
			if not route then return nativeChase(self, doLOSChase) end
			index, goal, target = 1, destination, enemy
		end
		while route[index] and position:DistToSqr(route[index]) <= 15 * 15 do index = index + 1 end
		local waypoint = route[index]
		if not waypoint or (owned and self.CurrentSchedule ~= owned and owned.OnFailExecuted)
			or not clear(position, waypoint) then
			clearRoute()
			return nativeChase(self, doLOSChase)
		end
		if owned and self.CurrentSchedule == owned and ownedWaypoint == waypoint then return end

		self:SetLastPosition(waypoint)
		local requested
		self:SCHEDULE_GOTO_POSITION("TASK_RUN_PATH", function(schedule)
			schedule.Name = scheduleName
			schedule.CanBeInterrupted = true
			schedule.RunCode_OnFail = function()
				-- VJ invokes this during its failure processing. Leave cleanup to the next chase/think.
				nextPlan = CurTime() + 1
			end
			requested = schedule
		end)
		if requested and self.CurrentSchedule == requested then owned, ownedWaypoint = requested, waypoint end
	end

	actor.L4DSINavEnabled = true
	return true
end

return Navigation
