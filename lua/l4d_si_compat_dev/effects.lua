local function spawnFacingPlayer(class, ply, distance)
	local origin = ply:GetPos()
	for yaw = 0, 315, 45 do
		local point = origin + Angle(0, yaw, 0):Forward() * distance + Vector(0, 0, 4)
		local hull = util.TraceHull({
			start = point, endpos = point, filter = ply,
			mins = Vector(-24, -24, 0), maxs = Vector(24, 24, 86), mask = MASK_SOLID
		})
		local sight = util.TraceLine({start = point + Vector(0, 0, 45), endpos = ply:WorldSpaceCenter(), filter = ply, mask = MASK_SOLID})
		if not hull.Hit and not sight.Hit then
			local actor = ents.Create(class)
			assert(IsValid(actor), "Missing fixture actor: " .. class)
			actor:SetPos(point)
			actor:SetAngles(Angle(0, (origin - point):Angle().y, 0))
			actor:Spawn()
			assert(not actor.IsGhosted, "Fixture actor spawned ghosted")
			return actor
		end
	end
	error("No clear stock-map fixture for " .. class)
end

local function hasVictim(residue, ply)
	if not IsValid(residue) then return false end
	for _, record in ipairs(residue.PukeVictims or {}) do
		if record[1] == ply then return true end
	end
	return false
end

return function(ply, check, report, done)
	local boomer, tank, rock, rockOrigin
	local initialProps = {}
	for _, prop in ipairs(ents.FindByClass("prop_physics")) do initialProps[prop] = true end
	check("Boomer VJ range attack marks the real player", function()
		boomer = spawnFacingPlayer("npc_vj_l4d2_boomer", ply, 120)
		boomer:AddEntityRelationship(ply, D_HT, 99)
		boomer:SetEnemy(ply)
		boomer:ExecuteRangeAttack()
		assert(table.HasValue(boomer.tblPukedVictims, ply), "Boomer did not mark its visible victim")
	end)
	timer.Simple(1.2, function()
		local rangedBile = IsValid(boomer) and boomer.BileSmoke
		check("Boomer vomit leaves a residue entity", function()
			assert(hasVictim(rangedBile, ply), "Ranged bile residue missing the victim")
			assert(table.HasValue(boomer.tblPukedVictims, ply), "Residue mutated the Boomer's target list")
		end)
		check("Boomer death creates fresh bile residue", function()
			assert(IsValid(boomer), "No living Boomer for death fixture")
			boomer:TakeDamage(boomer:Health() + 100, ply, ply)
			for _, bile in ipairs(ents.FindByClass("obj_vj_l4d2_bile_smoke")) do
				if bile ~= rangedBile and hasVictim(bile, ply) then return end
			end
			error("No new victim-marked death residue")
		end)
		SafeRemoveEntity(boomer)

		check("Tank executes its real VJ rock throw", function()
			tank = spawnFacingPlayer("npc_vj_l4d2_tank", ply, 300)
			tank:AddEntityRelationship(ply, D_HT, 99)
			tank:SetEnemy(ply)
			tank:ExecuteRangeAttack()
			for _, candidate in ipairs(ents.FindByClass("obj_vj_l4d2_debris")) do
				if candidate:GetOwner() == tank then rock = candidate break end
			end
			assert(IsValid(rock) and IsValid(rock:GetPhysicsObject()), "No owned physics rock")
			rockOrigin = rock:GetPos()
			rock:CallOnRemove("L4DSI.RockTravelProbe", function(projectile)
				report.rockTravel = math.max(report.rockTravel or 0, projectile:GetPos():Distance(rockOrigin))
			end)
		end)
		timer.Simple(0.1, function()
			if IsValid(rock) and rockOrigin then
				report.rockTravel = rock:GetPos():Distance(rockOrigin)
			end
			timer.Simple(2, function()
				local chunks = {}
				for _, prop in ipairs(ents.FindByClass("prop_physics")) do
					if not initialProps[prop] and string.StartWith(prop:GetModel(), "models/props_debris/concrete_chunk") then
						chunks[#chunks + 1] = prop
					end
				end
				check("Tank rock travels between launch and impact", function()
					assert((report.rockTravel or 0) > 10, "Rock did not travel after its launch")
				end)
				check("Tank rock impact removes the projectile and produces five chunks", function()
					assert(not IsValid(rock) and #chunks == 5, "Expected a spent rock and five impact chunks; saw " .. #chunks)
				end)
				SafeRemoveEntity(rock)
				SafeRemoveEntity(tank)
				local witch
				check("Witch contact triggers aggression and resets", function()
					witch = spawnFacingPlayer("npc_vj_l4d2_witch_w", ply, 100)
					witch:OnTouch(ply)
					assert(witch.bTriggered and witch.pTargetEntity == ply, "Witch did not react to player contact")
					witch:SetEnemy(ply)
					witch:DisableAggression()
					assert(not witch.bTriggered and not IsValid(witch.pTargetEntity) and not IsValid(witch:GetEnemy()), "Witch remained aggro after reset")
				end)
				SafeRemoveEntity(witch)
				timer.Simple(10.5, function()
					check("Boomer residue and Tank impact chunks expire", function()
						assert(#ents.FindByClass("obj_vj_l4d2_bile_smoke") == 0, "Bile residue outlived its lifetime")
						for _, chunk in ipairs(chunks) do assert(not IsValid(chunk), "Rock chunk outlived its lifetime") end
					end)
					done()
				end)
			end)
		end)
	end)
end
