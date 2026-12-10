return function(ply, check, report, done)
	local actor, projectile
	local launchPosition
	local projectileClass = "obj_vj_l4d2_spit"
	local puddleClass = "obj_vj_l4d2_acidpuddle"
	local origin = ply:GetPos()
	local health = ply:Health()
	local function puddles()
		local owned = {}
		for _, puddle in ipairs(ents.FindByClass(puddleClass)) do
			if puddle:GetOwner() == actor then owned[#owned + 1] = puddle end
		end
		return owned
	end

	check("Spitter VJ range execution launches owned physics projectile", function()
		local spawnPos
		for yaw = 0, 315, 45 do
			local offset = Angle(0, yaw, 0):Forward() * 260
			local probe = util.TraceLine({
				start = origin + offset + Vector(0, 0, 64),
				endpos = origin + offset - Vector(0, 0, 24),
				filter = ply,
				mask = MASK_SOLID
			})
			if probe.HitWorld and probe.HitNormal.z > 0.9 then
				local sight = util.TraceLine({
					start = probe.HitPos + Vector(0, 0, 55),
					endpos = ply:WorldSpaceCenter(),
					filter = ply,
					mask = MASK_SOLID
				})
				if not sight.Hit then
					spawnPos = probe.HitPos + Vector(0, 0, 2)
					break
				end
			end
		end
		assert(spawnPos, "No clear Spitter fixture near stock-map spawn")
		actor = ents.Create("npc_vj_l4d2_spitter")
		assert(IsValid(actor), "Spitter factory missing")
		actor:SetPos(spawnPos)
		actor:SetAngles(Angle(0, (origin - spawnPos):Angle().y, 0))
		actor:Spawn()
		assert(not actor.IsGhosted, "Spitter fixture spawned ghosted")
		actor:SetEnemy(ply)
		actor:ExecuteRangeAttack()
		for _, candidate in ipairs(ents.FindByClass(projectileClass)) do
			if candidate:GetOwner() == actor then projectile = candidate break end
		end
		assert(IsValid(projectile) and IsValid(projectile:GetPhysicsObject()), "Owned spit projectile or physics missing")
		launchPosition = projectile:GetPos()
		assert(actor.IsTakingCover and actor:GetNW2Int("SpitT") > CurTime(), "Spit cooldown/cover callback did not run")
	end)

	timer.Simple(3, function()
		check("Spitter impact produces owned acid", function()
			local acid = puddles()
			local travel = IsValid(projectile) and launchPosition and projectile:GetPos():Distance(launchPosition) or 0
			report.spitter = {puddlesAtThreeSeconds = #acid, healthAfterImpact = ply:Health(), projectileTravel = travel}
			assert(#acid > 0, "No puddles following projectile flight")
			assert(travel > 4, "Spit did not travel before impact")
			ply:SetPos(acid[1]:GetPos() + Vector(0, 0, 4))
		end)
		local afterImpact = ply:Health()
		timer.Simple(3, function()
			check("Spitter acid damages a real player", function()
				report.spitter.healthAfterAcid = ply:Health()
				assert(ply:Health() < afterImpact, "Acid did not damage player")
			end)
			ply:SetPos(origin)
			ply:SetHealth(health)
		end)
	end)

	timer.Simple(16, function()
		check("Spitter projectile and puddles expire", function()
			assert(#puddles() == 0, "Acid puddles outlived the fixture deadline")
			assert(not IsValid(projectile), "Spent projectile outlived the fixture deadline")
		end)
		for _, puddle in ipairs(puddles()) do puddle:Remove() end
		if IsValid(projectile) then projectile:Remove() end
		local deathProjectile
		check("Spitter death creates its smaller acid projectile", function()
			assert(IsValid(actor), "No Spitter for death fixture")
			actor:TakeDamage(actor:Health() + 100, ply, ply)
			for _, candidate in ipairs(ents.FindByClass(projectileClass)) do
				if candidate.AcidCount == 8 then deathProjectile = candidate break end
			end
			assert(IsValid(deathProjectile), "Death acid projectile missing")
		end)
		timer.Simple(6, function()
			check("Spitter death acid reaches the floor", function()
				local count = #ents.FindByClass(puddleClass)
				report.spitter.deathPuddles = count
				assert(count == 8, "Expected eight death acid puddles, got " .. count)
			end)
		end)
		timer.Simple(11, function()
			check("Spitter death acid expires", function()
				assert(not IsValid(deathProjectile) and #ents.FindByClass(puddleClass) == 0, "Death acid outlived the fixture deadline")
			end)
			if IsValid(deathProjectile) then deathProjectile:Remove() end
			for _, puddle in ipairs(ents.FindByClass(puddleClass)) do puddle:Remove() end
			if IsValid(actor) then actor:Remove() end
			done()
		end)
	end)
end
