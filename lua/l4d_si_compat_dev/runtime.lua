if not SERVER or not game.SinglePlayer() then return end
util.AddNetworkString("l4d_si_compat.runtime")
util.AddNetworkString("l4d_si_compat.runtime_result")
local report = {complete = false, map = game.GetMap(), version = VERSIONSTR, tests = {}, actors = {}, client = nil}
local finished = false
local testSpitter = include("l4d_si_compat_dev/spitter.lua")
local testHunter = include("l4d_si_compat_dev/hunter.lua")
local function check(name, callback)
	local ok, err = xpcall(callback, debug.traceback)
	report.tests[#report.tests + 1] = {name = name, passed = ok, error = not ok and tostring(err) or nil}
	print("[L4D SI COMPAT TEST] " .. name .. ": " .. (ok and "PASS" or tostring(err)))
end
local function finish()
	if finished then return end
	finished = true
	report.complete = true
	file.Write("l4d_si_compat_runtime_pending.json", util.TableToJSON(report, true))
	file.Rename("l4d_si_compat_runtime_pending.json", "l4d_si_compat_runtime_results.json")
end
net.Receive("l4d_si_compat.runtime_result", function(length, ply)
	if ply ~= player.GetAll()[1] or length > 8192 then return end
	report.client = util.JSONToTable(net.ReadString())
end)
local classes = {"npc_vj_l4d2_boomer", "npc_vj_l4d2_boomette", "npc_vj_l4d2_hunter", "npc_vj_l4d_hunter", "npc_vj_l4d2_smoker", "npc_vj_l4d2_charger", "npc_vj_l4d2_jockey", "npc_vj_l4d2_spitter", "npc_vj_l4d2_tank", "npc_vj_l4d2_witch_s", "npc_vj_l4d2_witch_w"}
local function actor(index, ply)
	local class = classes[index]
	if not class then
		net.Start("l4d_si_compat.runtime") net.Send(ply)
		timer.Simple(1, function()
			check("client realm and dependency initialized", function() assert(report.client and report.client.vj and report.client.player and report.client.hunter and report.client.hunter_variant, "Client baseline/variant entrypoint missing") end)
			testSpitter(ply, check, report, function()
				testHunter(ply, check, report, finish)
			end)
		end)
		return
	end
	local entity
	check(class .. " constructs on stock map", function()
		entity = ents.Create(class)
		assert(IsValid(entity), "Entity factory missing")
		entity:SetPos(ply:GetPos() + Vector(250,0,16))
		entity:Spawn() entity:Activate()
		assert(entity:IsNPC(), "Expected native NPC provider")
		report.actors[class] = {model = entity:GetModel(), health = entity:Health(), base = entity.Base}
	end)
	if class == "npc_vj_l4d2_hunter" or class == "npc_vj_l4d_hunter" then
		check(class .. " inherited initialization executes", function() assert(IsValid(entity) and isnumber(entity.nextBacteria), "Hunter initialization sentinel missing") end)
	end
	timer.Simple(2, function()
		if IsValid(entity) then entity:Remove() end
		timer.Simple(0.2, function()
			check(class .. " removal completes", function() assert(not IsValid(entity), "Entity remained after bounded removal") end)
			actor(index + 1, ply)
		end)
	end)
end
return function(scenario, fixture)
	report.scenario = scenario
	hook.Add("InitPostEntity", "L4DSICompatBaseline", function()
		if scenario == "pursuit-v1" then RunConsoleCommand("ai_ignoreplayers", "0") end
		timer.Simple(8, function()
			local ply = player.GetAll()[1]
			check("pinned VJ Base and real player available", function()
				assert(VJ and IsValid(ply), "VJ Base/player unavailable")
				local usesAI = scenario == "navigation-v1" or scenario == "pursuit-v1"
				assert(GetConVar("ai_disabled"):GetBool() ~= usesAI, "Unexpected ordinary AI scheduling state")
			end)
			if not IsValid(ply) then finish() return end
			ply:SetMaxHealth(10000) ply:SetHealth(10000)
			if fixture then
				local test = include("l4d_si_compat_dev/" .. fixture .. ".lua")
				test(ply, check, report, finish)
			else
				ply:SendLua('include("l4d_si_compat_dev/runtime_client.lua")')
				actor(1, ply)
			end
		end)
	end)
	timer.Simple(75, function() if not finished then check("bounded fixture deadline", function() error("Fixture did not complete") end) finish() end end)
end
