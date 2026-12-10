return function(ply, check, report, done)
	local origin = ply:GetPos()
	local color = ply:GetColor()
	local tint = Color(118, 166, 201)
	local weapon = ply:GetWeapon("weapon_pistol")
	local moveType = ply:GetMoveType()
	local noDraw = ply:GetNoDraw()
	local observerMode, observerTarget, fov = ply:GetObserverMode(), ply:GetObserverTarget(), ply:GetFOV()
	local collision = ply:GetCustomCollisionCheck()
	local clip = IsValid(weapon) and weapon:Clip1()
	local reserve = IsValid(weapon) and ply:GetAmmoCount(weapon:GetPrimaryAmmoType())
	local actor, camera
	ply:SetColor(tint)

	check("Charger starts its charge and executes the VJ leap contact", function()
		local start
		for yaw = 0, 315, 45 do
			local point = origin + Angle(0, yaw, 0):Forward() * 75 + Vector(0, 0, 4)
			local hull = util.TraceHull({
				start = point, endpos = point, filter = ply,
				mins = Vector(-22, -22, 0), maxs = Vector(22, 22, 80), mask = MASK_SOLID
			})
			if not hull.Hit then start = point break end
		end
		assert(start, "No clear Charger fixture near the stock-map spawn")
		actor = ents.Create("npc_vj_l4d2_charger")
		assert(IsValid(actor), "Charger factory missing")
		actor:SetPos(start)
		actor:SetAngles(Angle(0, (origin - start):Angle().y, 0))
		actor:Spawn()
		assert(not actor.IsGhosted, "Charger fixture spawned ghosted")
		actor:AddEntityRelationship(ply, D_HT, 99)
		actor:SetEnemy(ply)
		actor:ChargeAttack()
		actor:OnLeapAttack("PostInit", ply)
		actor:ExecuteLeapAttack()
	end)

	timer.Simple(0.5, function()
		local pinned = IsValid(actor) and actor.pIncapacitatedEnemy == ply
		check("Charger contact captures the real player", function()
			assert(pinned and actor.HasEnemyIncapacitated and ply:GetParent() == actor, "Charger contact did not capture the player")
			camera = actor.Camera
			assert(IsValid(camera), "Charger pin camera missing")
		end)
		if IsValid(actor) then actor:Remove() end
		timer.Simple(0.25, function()
			local evidence = {
				pinned = pinned,
				keptWeapon = IsValid(weapon) and ply:GetWeapon("weapon_pistol") == weapon,
				keptTint = ply:GetColor() == tint,
				cameraRemoved = not IsValid(camera)
			}
			report.charger = evidence
			check("Charger removal restores the captured player", function()
				assert(pinned and ply:Alive() and not IsValid(ply:GetParent()), "Charger removal did not release the live player")
				assert(ply:GetMoveType() == moveType and ply:GetNoDraw() == noDraw and ply:GetCustomCollisionCheck() == collision, "Release left a movement, visibility or collision override")
				assert(evidence.keptWeapon and evidence.keptTint and evidence.cameraRemoved, "Release replaced weapon/state or retained its camera")
				assert(weapon:Clip1() == clip and ply:GetAmmoCount(weapon:GetPrimaryAmmoType()) == reserve, "Pin altered pistol ammo")
				assert(ply:GetObserverMode() == observerMode and ply:GetObserverTarget() == observerTarget and ply:GetFOV() == fov, "Release left an observer override")
			end)
			ply:SetPos(origin)
			ply:SetColor(color)
		end)
		-- The upstream leap path also schedules a delayed reset at eight seconds.
		timer.Simple(8.25, done)
	end)
end
