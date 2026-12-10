return function(ply, check, report, done)
	local origin, color = ply:GetPos(), ply:GetColor()
	local tint = Color(155, 130, 209)
	local weapon = ply:GetWeapon("weapon_pistol")
	local mins, maxs = ply:GetCollisionBounds()
	local moveType, collision = ply:GetMoveType(), ply:GetCustomCollisionCheck()
	local noDraw, fov = ply:GetNoDraw(), ply:GetFOV()
	local observerMode, observerTarget = ply:GetObserverMode(), ply:GetObserverTarget()
	local clip = IsValid(weapon) and weapon:Clip1()
	local reserve = IsValid(weapon) and ply:GetAmmoCount(weapon:GetPrimaryAmmoType())
	local actor, navigator, camera, jump
	ply:SetColor(tint)

	check("Jockey starts its pounce animation on the stock map", function()
		assert(ply:LookupBone("ValveBiped.Bip01_Pelvis"), "Stock player model lacks Jockey target bone")
		local start
		for yaw = 0, 315, 45 do
			local point = origin + Angle(0, yaw, 0):Forward() * 45 + Vector(0, 0, 4)
			local hull = util.TraceHull({
				start = point, endpos = point, filter = ply,
				mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 64), mask = MASK_SOLID
			})
			if not hull.Hit then start = point break end
		end
		assert(start, "No clear Jockey fixture near stock-map spawn")
		actor = ents.Create("npc_vj_l4d2_jockey")
		assert(IsValid(actor), "Jockey factory missing")
		actor:SetPos(start)
		actor:SetAngles(Angle(0, (origin - start):Angle().y, 0))
		actor:Spawn()
		actor:AddEntityRelationship(ply, D_HT, 99)
		actor:SetEnemy(ply)
		actor:OnLeapAttack("PostInit", ply)
		jump = actor:LookupSequence("Jump")
		assert(jump >= 0, "Jockey has no Jump animation sequence")
	end)

	timer.Simple(0.15, function()
		check("Jockey enters its real rider-selection branch", function()
			assert(IsValid(actor) and jump and jump >= 0, "Jockey fixture was not initialized")
			-- Let model initialization settle before staging the leap animation.
			actor:ResetSequence(jump)
			assert(actor:GetSequence() == jump, "Jockey did not enter its Jump sequence")
			actor:CustomOnThink()
		end)
	end)
	timer.Simple(0.65, function()
		local pinned = IsValid(actor) and actor.pIncapacitatedEnemy == ply
		check("Jockey pounce rides the real player", function()
			assert(pinned and actor.HasEnemyIncapacitated, "Jockey pounce did not ride the player")
			navigator = actor.pNavigator
			camera = actor.Camera
			assert(IsValid(navigator) and ply:GetParent() == navigator, "Ridden player has no navigator")
		end)
		if IsValid(actor) then actor:Remove() end
		timer.Simple(0.25, function()
			local currentMins, currentMaxs = ply:GetCollisionBounds()
			local evidence = {
				pinned = pinned,
				keptWeapon = IsValid(weapon) and ply:GetWeapon("weapon_pistol") == weapon,
				keptTint = ply:GetColor() == tint,
				cameraRemoved = not IsValid(camera),
				navigatorRemoved = not IsValid(navigator)
			}
			report.jockey = evidence
			check("Jockey removal restores the ridden player", function()
				assert(pinned and ply:Alive() and not IsValid(ply:GetParent()), "Jockey removal did not detach the live player")
				assert(evidence.keptWeapon and evidence.keptTint, "Jockey release replaced weapon or tint")
				assert(evidence.cameraRemoved and evidence.navigatorRemoved, "Jockey helpers survived release")
				assert(currentMins == mins and currentMaxs == maxs and ply:GetCustomCollisionCheck() == collision and ply:GetMoveType() == moveType, "Jockey release left collision or movement overrides")
				assert(weapon:Clip1() == clip and ply:GetAmmoCount(weapon:GetPrimaryAmmoType()) == reserve, "Ride altered pistol ammo")
				assert(ply:GetObserverMode() == observerMode and ply:GetObserverTarget() == observerTarget and ply:GetFOV() == fov and ply:GetNoDraw() == noDraw, "Ride left a visibility or observer override")
			end)
			ply:SetPos(origin)
			ply:SetColor(color)
			done()
		end)
	end)
end
