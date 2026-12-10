local function clearSegment(start, goal)
	local offset = Vector(0, 0, 5)
	local trace = util.TraceHull({
		start = start + offset, endpos = goal + offset,
		mins = Vector(-13, -13, 0), maxs = Vector(13, 13, 62),
		mask = MASK_SOLID_BRUSHONLY
	})
	return not trace.Hit
end

local function findRoute(origin)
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
		if not clearSegment(start, start) then continue end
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
				if visited[id] or math.abs(goal.z - last.z) > 25 or last:DistToSqr(goal) > 240 * 240 or not clearSegment(last, goal) then continue end
				visited[id] = true
				local path = {unpack(entry.centers)}
				path[#path + 1] = goal
				queue[#queue + 1] = {area = neighbor, centers = path}
				local distance = start:Distance(goal)
				if distance >= 100 and distance <= 240 and clearSegment(start, goal) then direct = direct or goal end
				if direct and #path >= 4 and distance >= 160 and distance <= 550 and not clearSegment(start, goal) then
					return start, direct, goal, path
				end
			end
		end
	end
end

return function(ply, check, report, done)
	local start, direct, around, route
	check("Park has a NAV route around a brush obstruction", function()
		assert(game.GetMap() == "c5m2_park", "Navigation fixture requires Park")
		local graph = VJ_Nodegraph:GetNodegraph()
		report.navigation = {nativeNodes = graph.NodeCount, navAreas = navmesh.GetNavAreaCount()}
		assert(graph.NodeCount == 0 and report.navigation.navAreas > 0, "Expected loaded NAV with an empty native nodegraph")
		start, direct, around, route = findRoute(ply:GetPos())
		assert(start, "No bounded, clear-adjacency NAV route around a brush obstruction")
		report.navigation.start = tostring(start)
		report.navigation.direct = tostring(direct)
		report.navigation.around = tostring(around)
		local centers = {}
		for _, point in ipairs(route) do centers[#centers + 1] = tostring(point) end
		report.navigation.navRoute = centers
	end)
	if not start then done() return end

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
