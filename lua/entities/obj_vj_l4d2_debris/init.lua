AddCSLuaFile("shared.lua")
include("shared.lua")
/*-----------------------------------------------
	*** Copyright (c) 2018-2021 by Hirasmous, All rights reserved. *** 
	No parts of this code or any of its contents may be reproduced, copied, modified or adapted,
	without the prior written consent of the author, unless otherwise indicated for stand-alone materials.
-----------------------------------------------*/
--------------------------------------------------*/
ENT.Model = {"models/props_debris/concrete_chunk01a.mdl"} -- The models it should spawn with | Picks a random one from the table} -- The models it should spawn with | Picks a random one from the table
ENT.PhysicsInitType = SOLID_VPHYSICS
ENT.MoveType = MOVETYPE_VPHYSICS -- Move type, recommended to keep it as it is
ENT.MoveCollideType = COLLISION_GROUP_PROJECTILE -- Move type | Some examples: MOVECOLLIDE_FLY_BOUNCE, MOVECOLLIDE_FLY_SLIDE
ENT.CollisionGroupType = COLLISION_GROUP_PROJECTILE -- Collision type, recommended to keep it as it is
ENT.SolidType = SOLID_CUSTOM -- Solid type, recommended to keep it as it is
ENT.ShouldSetOwner = true -- Should it set a owner?
ENT.DoesDirectDamage = true -- Should it do a direct damage when it hits something?
ENT.DirectDamage = 35 -- How much damage should it do when it hits something
ENT.DirectDamageType = DMG_CRUSH  -- Damage type
ENT.ShakeWorldOnDeath = true -- Should the world shake when the projectile hits something?
ENT.ShakeWorldOnDeathAmplitude = 16 -- How much the screen will shake | From 1 to 16, 1 = really low 16 = really high
ENT.ShakeWorldOnDeathRadius = 3000 -- How far the screen shake goes, in world units
ENT.ShakeWorldOnDeathtDuration = 1 -- How long the screen shake will last, in seconds
ENT.ShakeWorldOnDeathFrequency = 200 -- The frequency
ENT.DecalTbl_DeathDecals = {"ManhackCut"}
ENT.SoundTbl_Idle = {"HulkZombie.Throw.FlyLoop"}
ENT.SoundTbl_OnCollide = {"player/tank/hit/thrown_projectile_hit_01.mp3"}
ENT.MassAmount = 5
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:GetMassAmount()
	return self.MassAmount
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:SetMassAmount(mass)
	self.MassAmount = mass
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:CustomPhysicsObjectOnInitialize(phys)
	phys:SetBuoyancyRatio(2)
	phys:EnableDrag(false)	
    phys:EnableGravity(true) 
    phys:SetMass(self:GetMassAmount())                     
    phys:Wake() 
    phys:AddAngleVelocity( Vector( math.random(-200,-120,110)))
end
---------------------------------------------------------------------------------------------------------------------------------------------
function ENT:CustomOnInitialize()
	ParticleEffectAttach("tank_rock_throw_rock", PATTACH_ABSORIGIN_FOLLOW, self, 0)
end
---------------------------------------------------------------------------------------------------------------------------------------------
local chunkModels = {
	"models/props_debris/concrete_chunk02a.mdl", "models/props_debris/concrete_chunk08a.mdl",
	"models/props_debris/concrete_chunk09a.mdl", "models/props_debris/concrete_chunk02a.mdl",
	"models/props_debris/concrete_chunk02a.mdl"
}

function ENT:DeathEffects(data)
	local position = self:GetPos()
	local up = self:GetUp()
	ParticleEffect("tank_rock_throw_impact", data and data.HitPos or position, angle_zero)
	-- VJ calls this hook during impact. Spawn the replacement physics objects afterward.
	timer.Simple(0, function()
		for _, model in ipairs(chunkModels) do
			local chunk = ents.Create("prop_physics")
			if not IsValid(chunk) then continue end
			chunk:SetModel(model)
			chunk:SetPos(position)
			chunk:Spawn()
			chunk:SetCollisionGroup(COLLISION_GROUP_NONE)
			local phys = chunk:GetPhysicsObject()
			if IsValid(phys) then phys:SetVelocity(up * 100 + VectorRand() * 150) end
			SafeRemoveEntityDelayed(chunk, 10)
		end
	end)
end
/*-----------------------------------------------
	*** Copyright (c) 2018-2021 by Hirasmous, All rights reserved. *** 
	No parts of this code or any of its contents may be reproduced, copied, modified or adapted,
	without the prior written consent of the author, unless otherwise indicated for stand-alone materials.
-----------------------------------------------*/
