local function run(ply, check, report, method, done)
	local origin = ply:GetPos()
	local originalColor = ply:GetColor()
	local color = Color(103, 145, 189)
	local hunter, camera, weapon
	local moveType = ply:GetMoveType()
	local collision = ply:GetCustomCollisionCheck()
	local observerMode = ply:GetObserverMode()
	local observerTarget = ply:GetObserverTarget()
	local noDraw = ply:GetNoDraw()
	local clip, reserve
	ply:SetColor(color)

	check("Hunter enters the VJ pounce path before " .. method, function()
		weapon = ply:GetWeapon("weapon_pistol")
		assert(IsValid(weapon), "Sandbox pistol fixture missing")
		clip = weapon:Clip1()
		reserve = ply:GetAmmoCount(weapon:GetPrimaryAmmoType())
		local spawnPos
		for yaw = 0, 315, 45 do
			local offset = Angle(0, yaw, 0):Forward() * 70
			local trace = util.TraceHull({
				start = origin + offset + Vector(0, 0, 4),
				endpos = origin + offset + Vector(0, 0, 4),
				mins = Vector(-16, -16, 0),
				maxs = Vector(16, 16, 70),
				filter = ply
			})
			if not trace.Hit then spawnPos = trace.StartPos break end
		end
		assert(spawnPos, "No clear Hunter fixture near stock-map spawn")
		hunter = ents.Create("npc_vj_l4d2_hunter")
		assert(IsValid(hunter), "Hunter factory missing")
		hunter:SetPos(spawnPos)
		hunter:Spawn()
		assert(not hunter.IsGhosted, "Hunter fixture spawned ghosted")
		hunter:AddEntityRelationship(ply, D_HT, 99)
		hunter:SetEnemy(ply)
		hunter:OnLeapAttack("PostInit", ply)
	end)

	timer.Simple(2.5, function()
		local pinned = IsValid(hunter) and hunter.pIncapacitatedEnemy == ply
		check("Hunter pounce pins the real player before " .. method, function()
			assert(pinned and hunter.HasEnemyIncapacitated and ply:GetParent() == hunter, "No player pin from pounce")
			camera = hunter.Camera
			assert(IsValid(camera), "Pin camera missing")
		end)
		if pinned then
			if method == "removal" then hunter:Remove() else hunter:DismountHunter() end
		end
		timer.Simple(0.25, function()
			local restoredColor = ply:GetColor()
			local state = {
				pinned = pinned,
				keptWeaponEntity = IsValid(weapon) and ply:GetWeapon("weapon_pistol") == weapon,
				keptColor = restoredColor == color,
				cameraRemoved = not IsValid(camera)
			}
			report.hunter[method] = state
			check("Hunter " .. method .. " preserves weapons and clips", function()
				assert(pinned and state.keptWeaponEntity, "Pin replaced the original pistol entity")
				assert(weapon:Clip1() == clip and ply:GetAmmoCount(weapon:GetPrimaryAmmoType()) == reserve, "Pin altered pistol ammo")
			end)
			check("Hunter " .. method .. " restores player state", function()
				assert(pinned and ply:Alive() and not IsValid(ply:GetParent()), "Release did not detach the live player")
				assert(state.keptColor and ply:GetNoDraw() == noDraw, "Release changed player rendering")
				assert(ply:GetMoveType() == moveType and ply:GetCustomCollisionCheck() == collision, "Release changed movement or collision")
				assert(ply:GetObserverMode() == observerMode and ply:GetObserverTarget() == observerTarget, "Release left an observer override")
			end)
			check("Hunter " .. method .. " removes its pin camera", function()
				assert(pinned and state.cameraRemoved, "Pin camera survived release")
			end)
			if IsValid(hunter) then hunter:Remove() end
			ply:SetPos(origin)
			ply:SetColor(originalColor)
			done()
		end)
	end)
end

return function(ply, check, report, done)
	report.hunter = {}
	run(ply, check, report, "dismount", function()
		run(ply, check, report, "removal", done)
	end)
end
