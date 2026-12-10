local function run(ply, check, report, method, done)
	local origin = ply:GetPos()
	local health, maxHealth = ply:Health(), ply:GetMaxHealth()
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
			if method == "removal" then
				hunter:Remove()
			elseif method == "actor death" then
				local world = game.GetWorld()
				local damage = DamageInfo()
				damage:SetAttacker(world)
				damage:SetInflictor(world)
				damage:SetDamageType(DMG_BULLET)
				damage:SetDamage(hunter:Health() + 100)
				hunter:TakeDamageInfo(damage)
			elseif method == "victim death" then
				ply:Kill()
			else
				hunter:DismountHunter()
			end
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
			if method == "actor death" then
				check("Fatal damage kills the pinning Hunter", function()
					assert(not IsValid(hunter) or hunter.Dead, "Hunter survived fatal damage")
				end)
			end
			if method == "victim death" then
				check("Victim death detaches the player and frees the living Hunter", function()
					assert(pinned and not ply:Alive() and not IsValid(ply:GetParent()), "Dead victim remained attached")
					assert(IsValid(hunter) and not hunter.Dead and not hunter.HunterPin and not hunter.HasEnemyIncapacitated,
						"Victim death left the Hunter in its pin state")
					local callbacks = hook.GetTable().StartCommand or {}
					assert(not callbacks[hunter], "Victim death left the Hunter's input hook active")
				end)
			else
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
			end
			check("Hunter " .. method .. " removes its pin camera", function()
				assert(pinned and state.cameraRemoved, "Pin camera survived release")
			end)
			if IsValid(hunter) then hunter:Remove() end
			if method == "victim death" then
				if not ply:Alive() then
					ply:Spawn()
					ply:SetMaxHealth(maxHealth)
					ply:SetHealth(health)
				end
				check("Respawn after a fatal pin has no Hunter camera or parent", function()
					assert(pinned and ply:Alive() and not IsValid(ply:GetParent()), "Respawn inherited the Hunter parent")
					assert(ply:GetObserverMode() == observerMode and ply:GetObserverTarget() == observerTarget,
						"Respawn inherited the Hunter observer state")
				end)
			end
			ply:SetPos(origin)
			ply:SetColor(originalColor)
			done()
		end)
	end)
end

local function concurrentPounces(ply, check, done)
	local first, second
	local firstPounce, secondPounce
	check("two Hunter variants register distinct pounce timers and input hooks", function()
		first = ents.Create("npc_vj_l4d2_hunter")
		second = ents.Create("npc_vj_l4d_hunter")
		assert(IsValid(first) and IsValid(second), "Concurrent Hunter fixtures missing")
		first:SetPos(ply:GetPos() + Vector(200, 0, 8))
		second:SetPos(ply:GetPos() + Vector(0, 200, 8))
		first:Spawn()
		second:Spawn()
		for _, actor in ipairs({first, second}) do
			actor.CheckEnemyTimer = 0
			actor:OnLeapAttack("PostInit", ply)
		end
		firstPounce, secondPounce = first.HunterPounce, second.HunterPounce
		assert(firstPounce.targetTimer ~= secondPounce.targetTimer and firstPounce.landTimer ~= secondPounce.landTimer, "Hunter timer names collided")
		local callbacks = hook.GetTable().KeyPress
		assert(callbacks and callbacks[first] and callbacks[second], "Hunter controller hook overwritten")
	end)
	timer.Simple(0.25, function()
		check("cancelling one Hunter leaves the other pounce active", function()
			assert(firstPounce and secondPounce and timer.Exists(firstPounce.targetTimer) and timer.Exists(secondPounce.targetTimer), "Both target timers must run first")
			first:DismountHunter()
			assert(first.HunterPounce == nil and second.HunterPounce == secondPounce and timer.Exists(secondPounce.targetTimer), "Pounce cancellation affected another Hunter")
			first:Remove()
		end)
		timer.Simple(0.1, function()
			check("removed Hunter leaves no active input hook or target timer", function()
				assert(firstPounce and not timer.Exists(firstPounce.targetTimer), "Target timer survived cancellation")
				local callbacks = hook.GetTable().KeyPress
				assert(callbacks and not callbacks[first] and callbacks[second], "Actor removal disturbed controller hook ownership")
			end)
			SafeRemoveEntity(first)
			SafeRemoveEntity(second)
			done()
		end)
	end)
end

return function(ply, check, report, done)
	report.hunter = {}
	local methods = {"dismount", "removal", "actor death", "victim death"}
	local function nextMethod(index)
		local method = methods[index]
		if not method then return concurrentPounces(ply, check, done) end
		run(ply, check, report, method, function()
			nextMethod(index + 1)
		end)
	end
	nextMethod(1)
end
