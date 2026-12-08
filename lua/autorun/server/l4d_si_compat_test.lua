-- Consumed opt-in marker: production loads no test driver.
local request = "l4d_si_compat_runtime_request.txt"
if not file.Exists(request, "DATA") then return end
local value = file.Read(request, "DATA")
file.Delete(request)
if value ~= "baseline-v1" or not game.SinglePlayer() then return end
AddCSLuaFile("l4d_si_compat_dev/runtime_client.lua")
include("l4d_si_compat_dev/runtime.lua")
