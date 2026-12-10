-- Consumed opt-in marker: production loads no test driver.
local request = "l4d_si_compat_runtime_request.txt"
if not file.Exists(request, "DATA") then return end
local value = file.Read(request, "DATA")
file.Delete(request)
if not game.SinglePlayer() then return end
local fixtures = {
	["baseline-v1"] = false, ["smoker-v1"] = "smoker", ["charger-v1"] = "charger",
	["jockey-v1"] = "jockey", ["effects-v1"] = "effects", ["navigation-v1"] = "navigation",
	["spitter-v1"] = "spitter", ["pursuit-v1"] = "navigation"
}
local fixture = fixtures[value]
if fixture == nil then return end
AddCSLuaFile("l4d_si_compat_dev/runtime_client.lua")
local start = include("l4d_si_compat_dev/runtime.lua")
start(value, fixture)
