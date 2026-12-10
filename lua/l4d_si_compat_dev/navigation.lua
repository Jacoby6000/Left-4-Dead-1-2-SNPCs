local Navigation = include("l4d_si_compat/navigation.lua")
local clearSegment = Navigation.ClearSegment
local pursuitAnchors = {
	c5m2_park = Vector(-7725, -950, -256),
	c1m4_atrium = Vector(-4800, -2575, 0),
	c2m5_concert = Vector(-1037.5, 2100, -256)
}

local function occludesStandingView(start, goal)
	local function blocked(startHeight, goalHeight)
		local trace = util.TraceLine({start = start + Vector(0, 0, startHeight),
			endpos = goal + Vector(0, 0, goalHeight), mask = MASK_SOLID_BRUSHONLY})
		return trace.HitWorld and not trace.StartSolid
	end
	return blocked(58, 40) and blocked(68, 68)
end

local function findRoute(origin, requireOcclusion, ply)
	local function traversable(start, goal)
		if not requireOcclusion then return clearSegment(start, goal) end
		return clearSegment(start, goal, nil, nil, {ply})
	end
	local nearby = {}
	for _, area in ipairs(navmesh.GetAllNavAreas()) do
		local distance = origin:DistToSqr(area:GetCenter())
		if distance <= 1800 * 1800 then nearby[#nearby + 1] = {area = area, distance = distance} end
	end
	table.sort(nearby, function(a, b) return a.distance < b.distance end)
	for i, candidate in ipairs(nearby) do
		if i > 160 then break end
		local area = candidate.area
		local start = area:GetCenter()
		if not traversable(start, start) then continue end
		local queue = {{area = area, centers = {start}}}
		local visited = {[area:GetID()] = true}
		local direct
		for index = 1, 90 do
			local entry = queue[index]
			if not entry then break end
			if #entry.centers >= 10 then continue end
			local last = entry.centers[#entry.centers]
			for _, neighbor in ipairs(entry.area:GetAdjacentAreas()) do
				local id = neighbor:GetID()
				local goal = neighbor:GetCenter()
				if visited[id] or math.abs(goal.z - last.z) > 25 or last:DistToSqr(goal) > 240 * 240 or not traversable(last, goal) then continue end
				visited[id] = true
				local path = {unpack(entry.centers)}
				path[#path + 1] = goal
				queue[#queue + 1] = {area = neighbor, centers = path}
				local distance = start:Distance(goal)
				if distance >= 100 and distance <= 240 and traversable(start, goal) then direct = direct or goal end
				if direct and #path >= 4 and distance >= 160 and distance <= 550 and not clearSegment(start, goal)
					and (not requireOcclusion or occludesStandingView(start, goal)) then
					return start, direct, goal, path
				end
			end
		end
	end
end

return function(ply, check, report, done)
	local start, direct, around, route
	check("The mounted map has a NAV route around a brush obstruction", function()
		local graph = VJ_Nodegraph:GetNodegraph()
		report.navigation = {nativeNodes = graph.NodeCount, navAreas = navmesh.GetNavAreaCount()}
		assert(graph.NodeCount == 0 and report.navigation.navAreas > 0, "Expected loaded NAV with an empty native nodegraph")
		local pursuit = report.scenario == "pursuit-v1"
		local origin = pursuit and pursuitAnchors[game.GetMap()] or ply:GetPos()
		start, direct, around, route = findRoute(origin, pursuit, ply)
		assert(start, "No bounded, clear-adjacency NAV route around a brush obstruction")
		report.navigation.start = tostring(start)
		report.navigation.direct = tostring(direct)
		report.navigation.around = tostring(around)
		local centers = {}
		for _, point in ipairs(route) do centers[#centers + 1] = tostring(point) end
		report.navigation.navRoute = centers
	end)
	if not start then done() return end

	if report.scenario == "pursuit-v1" then
		local actor
		local origin, health = ply:GetPos(), ply:Health()
		local best, usedAdapter, movement = start:Distance(around), false, 0
		local hit, pinned, foundEnemy = false, false, false
		local schedules, decisions = {}, {}
		local function spawnPursuer()
			-- A Sandbox spawn on a mounted L4D2 map can already be dead before the fixture starts.
			if not ply:Alive() then
				ply:Spawn()
				ply:SetMaxHealth(10000)
				ply:SetHealth(10000)
			end
			ply:SetPos(around + Vector(0, 0, 4))
			assert(ply:Alive() and not GetConVar("ai_ignoreplayers"):GetBool() and not VJ_CVAR_IGNOREPLAYERS,
				string.format("Target unavailable: alive %s, ai_ignoreplayers %s, VJ ignore %s",
					tostring(ply:Alive()), GetConVar("ai_ignoreplayers"):GetString(), tostring(VJ_CVAR_IGNOREPLAYERS)))
			actor = ents.Create("npc_vj_l4d2_hunter")
			assert(IsValid(actor), "Hunter factory missing")
			actor:SetPos(start + Vector(0, 0, 4))
			actor:SetAngles(Angle(0, (around - start):Angle().y, 0))
			actor:Spawn()
			actor.DisableWandering = true
			assert(not actor:Visible(ply), "Player is visible from the initial Hunter position")
			assert(Navigation.Enable(actor), "Hunter navigation opt-in failed")
		end
		local function seedEnemy()
			assert(IsValid(actor) and ply:Alive(), "No live pursuit pair")
			assert(actor:IsOnGround(), "Hunter fixture did not settle before enemy acquisition")
			actor:ForceSetEnemy(ply, true)
			assert(actor:GetEnemy() == ply, "VJ did not accept the real player as enemy")
		end
		check("Opt the Hunter into NAV pursuit with the player out of sight", spawnPursuer)
		if IsValid(actor) then
			local original = actor.SCHEDULE_GOTO_POSITION
			function actor:SCHEDULE_GOTO_POSITION(task, configure)
				if #schedules < 24 then
					local mins, maxs = self:GetCollisionBounds()
					local goal = self:GetLastPosition()
					local _, trace = clearSegment(self:GetPos(), goal, mins, maxs, {self, ply})
					schedules[#schedules + 1] = {goal = tostring(goal), blocked = trace.Hit, blocker = IsValid(trace.Entity) and trace.Entity:GetClass()}
				end
				return original(self, task, configure)
			end
			local chase = actor.SCHEDULE_ALERT_CHASE
			function actor:SCHEDULE_ALERT_CHASE(los)
				if #decisions < 24 then
					decisions[#decisions + 1] = {position = tostring(self:GetPos()), grounded = self:IsOnGround(),
						enemyKnown = self:GetEnemy() == ply, unreachable = self:IsUnreachable(ply)}
				end
				return chase(self, los)
			end
		end
		timer.Simple(0.25, function() check("Seed enemy memory after the Hunter settles", seedEnemy) end)
		hook.Add("PostEntityTakeDamage", "L4DSI.PursuitDamage", function(victim, damage, took)
			if took and victim == ply and damage:GetAttacker() == actor then hit = true end
		end)
		timer.Create("L4DSI.ObservedPursuit", 0.05, 280, function()
			if not IsValid(actor) then return end
			usedAdapter = usedAdapter or actor.CurrentScheduleName == Navigation.ScheduleName
			foundEnemy = foundEnemy or actor:Visible(ply)
			best = math.min(best, actor:GetPos():Distance(around))
			movement = math.max(movement, actor:GetPos():Distance(start))
			pinned = pinned or actor.pIncapacitatedEnemy == ply
		end)
		timer.Simple(14.1, function()
			hook.Remove("PostEntityTakeDamage", "L4DSI.PursuitDamage")
			report.navigation.pursuit = {minimumDistance = best, maxMovement = movement, scheduleDestinations = schedules, chaseDecisions = decisions,
				usedAdapter = usedAdapter, foundEnemy = foundEnemy, hit = hit, pinned = pinned,
				lastSchedule = IsValid(actor) and actor.CurrentScheduleName, retainedEnemy = IsValid(actor) and actor:GetEnemy() == ply}
			check("Hunter autonomously follows NAV until it can see the occluded player", function()
				assert(usedAdapter and foundEnemy and best < start:Distance(around), string.format("NAV schedule %s, visibility %s, closest %.1f",
					tostring(usedAdapter), tostring(foundEnemy), best))
			end)
			check("Hunter returns to native combat after the detour", function()
				assert(hit or pinned, "The Hunter neither damaged nor pinned the real player")
			end)
			SafeRemoveEntity(actor)
			timer.Simple(0.25, function()
				check("Start an independent Hunter for pursuit cancellation", spawnPursuer)
				timer.Simple(0.25, function() check("Seed the cancellation Hunter's enemy memory", seedEnemy) end)
				local cancelledAt, releasedAt, restarted
				timer.Create("L4DSI.CancelObservedPursuit", 0.05, 80, function()
					if not IsValid(actor) then return end
					local pursuing = actor.CurrentScheduleName == Navigation.ScheduleName
					if not cancelledAt and pursuing then
						cancelledAt = CurTime()
						actor.DisableChasingEnemy = true
					elseif cancelledAt and not pursuing then
						releasedAt = releasedAt or CurTime()
					elseif releasedAt and pursuing then
						restarted = true
					end
				end)
				timer.Simple(4.1, function()
					report.navigation.cancelled = cancelledAt ~= nil
					report.navigation.cancelDelay = releasedAt and releasedAt - cancelledAt
					check("Disabling chase relinquishes the NAV schedule", function()
						assert(cancelledAt and IsValid(actor), "No active NAV schedule to cancel")
						assert(releasedAt and releasedAt - cancelledAt <= 0.35 and not restarted, "Cancelled NAV schedule did not stop promptly or restarted")
					end)
					SafeRemoveEntity(actor)
					timer.Simple(0.25, function()
						ply:SetPos(origin)
						ply:SetHealth(health)
						done()
					end)
				end)
			end)
		end)
		return
	end

	local function drive(label, goal, after, waypoints)
		local actor
		local waypoint = 2
		local function setGoal(point)
			actor:SetLastPosition(point)
			actor:SCHEDULE_GOTO_POSITION("TASK_RUN_PATH")
		end
		check("VJ Hunter requests the native schedule: " .. label, function()
			actor = ents.Create("npc_vj_l4d2_hunter")
			assert(IsValid(actor), "Hunter factory missing")
			actor:SetPos(start + Vector(0, 0, 4))
			actor:SetAngles(Angle(0, (goal - start):Angle().y, 0))
			actor:Spawn()
			actor.DisableWandering = true
			assert(not actor.IsGhosted, "Navigation fixture spawned a ghosted actor")
			setGoal(waypoints and waypoints[waypoint] or goal)
		end)
		local best = start:Distance(goal)
		local maxMovement = 0
		local timerName = "L4DSI.Navigation." .. label
		timer.Create(timerName, 0.1, 100, function()
			if not IsValid(actor) then return end
			local position = actor:GetPos()
			best = math.min(best, position:Distance(goal))
			maxMovement = math.max(maxMovement, position:Distance(start))
			if waypoints and waypoint < #waypoints and position:DistToSqr(waypoints[waypoint]) <= 15 * 15 then
				waypoint = waypoint + 1
				setGoal(waypoints[waypoint])
			end
		end)
		timer.Simple(10.1, function()
			timer.Remove(timerName)
			local result = {minimumDistance = best, maxMovement = maxMovement, goalReached = best <= 45}
			if waypoints then result.waypoint = waypoint end
			report.navigation[label] = result
			check("VJ Hunter reaches goal: " .. label, function()
				assert(result.goalReached, string.format("Minimum distance %.1f, moved at most %.1f", best, maxMovement))
			end)
			SafeRemoveEntity(actor)
			timer.Simple(0.25, after)
		end)
	end

	drive("visible", direct, function()
		drive("aroundBrush", around, function()
			drive("stagedWaypoints", around, done, route)
		end)
	end)
end
