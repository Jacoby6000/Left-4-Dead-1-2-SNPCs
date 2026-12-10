local function run(ply, check, results, label, done)
	local origin = ply:GetPos()
	local moveType, renderMode = ply:GetMoveType(), ply:GetRenderMode()
	local originalGravity, noDraw = ply:GetGravity(), ply:GetNoDraw()
	local originalColor = ply:GetColor()
	local gravity, color = 0.65, Color(126, 182, 218)
	local weapon = ply:GetWeapon("weapon_pistol")
	local observerMode, observerTarget = ply:GetObserverMode(), ply:GetObserverTarget()
	local fov = ply:GetFOV()
	local hold = label ~= "early release"
	local clip = IsValid(weapon) and weapon:Clip1()
	local reserve = IsValid(weapon) and ply:GetAmmoCount(weapon:GetPrimaryAmmoType())
	ply:SetGravity(gravity)
	ply:SetColor(color)
	local actor, shot, drag, camera

	check("Smoker launches an owned tongue through VJ range execution: " .. label, function()
		assert(ply:LookupBone("ValveBiped.Bip01_Pelvis"), "Stock player model lacks Smoker target bone")
		local start
		for yaw = 0, 315, 45 do
			local point = origin + Angle(0, yaw, 0):Forward() * 220
			local ground = util.TraceLine({start = point + Vector(0, 0, 48), endpos = point - Vector(0, 0, 24), filter = ply, mask = MASK_SOLID})
			if not ground.HitWorld or ground.HitNormal.z < 0.9 then continue end
			local aim = util.TraceLine({start = ground.HitPos + Vector(0, 0, 55), endpos = ply:WorldSpaceCenter(), filter = ply, mask = MASK_SOLID})
			if not aim.Hit then start = ground.HitPos + Vector(0, 0, 2) break end
		end
		assert(start, "No clear tongue path near stock-map spawn")
		actor = ents.Create("npc_vj_l4d2_smoker")
		assert(IsValid(actor), "Smoker factory missing")
		actor:SetPos(start)
		actor:SetAngles(Angle(0, (origin - start):Angle().y, 0))
		actor:Spawn()
		assert(not actor.IsGhosted, "Smoker fixture spawned ghosted")
		actor:AddEntityRelationship(ply, D_HT, 99)
		actor:SetEnemy(ply)
		actor:ExecuteRangeAttack()
		for _, candidate in ipairs(ents.FindByClass("obj_vj_l4d2_tongue")) do
			if candidate:GetOwner() == actor then shot = candidate break end
		end
		assert(IsValid(shot) and IsValid(shot:GetPhysicsObject()), "Tongue or physics object missing")
		assert(isvector(shot.StartPos), "Tongue initialization did not complete")
	end)

	timer.Simple(hold and 2 or 0.8, function()
		local pinned = IsValid(actor) and actor.pIncapacitatedEnemy == ply
		check("Smoker tongue collision grabs the real player: " .. label, function()
			assert(pinned and actor.HasEnemyIncapacitated, "No grab from the live tongue collision")
			drag = actor.pEnemyObj
			camera = actor.Camera
			assert(IsValid(drag), "No drag anchor following tongue impact")
		end)
		if pinned then
			if hold then
				check("Smoker sustained restraint keeps the original pistol entity: " .. label, function()
					assert(ply:GetNoDraw(), "Delayed restraint did not activate")
					assert(IsValid(weapon) and ply:GetWeapon("weapon_pistol") == weapon, "Sustained restraint replaced or removed the original pistol")
				end)
			end
			check("Smoker releases its grab: " .. label, function()
				if label == "actor removal" then actor:Remove() else actor:DismountSmoker() end
			end)
		end
		timer.Simple(hold and 0.25 or 2, function()
			check("Smoker restores the victim: " .. label, function()
				assert(pinned and (not IsValid(actor) or actor.pIncapacitatedEnemy ~= ply) and not IsValid(drag), "Grab or drag anchor survived release")
				assert(not IsValid(camera), "Pin camera survived release")
				assert(ply:GetMoveType() == moveType and math.abs(ply:GetGravity() - gravity) < 0.001, "Player movement or gravity changed")
				assert(ply:GetNoDraw() == noDraw and ply:GetColor() == color and ply:GetRenderMode() == renderMode, "Delayed restraint changed released player rendering")
				assert(ply:GetObserverMode() == observerMode and ply:GetObserverTarget() == observerTarget and ply:GetFOV() == fov, "Observer state or FOV changed")
				assert(IsValid(weapon) and ply:GetWeapon("weapon_pistol") == weapon, "Pin replaced the survivor's weapon")
				assert(weapon:Clip1() == clip and ply:GetAmmoCount(weapon:GetPrimaryAmmoType()) == reserve, "Pin altered pistol ammo")
			end)
			results[label] = {pinned = pinned, retainedPistol = IsValid(weapon) and ply:GetWeapon("weapon_pistol") == weapon}
			SafeRemoveEntity(shot)
			SafeRemoveEntity(actor)
			ply:SetPos(origin)
			ply:SetGravity(originalGravity)
			ply:SetColor(originalColor)
			timer.Simple(0.25, done)
		end)
	end)
end

return function(ply, check, report, done)
	report.smoker = {}
	run(ply, check, report.smoker, "early release", function()
		run(ply, check, report.smoker, "sustained dismount", function()
			run(ply, check, report.smoker, "actor removal", done)
		end)
	end)
end
