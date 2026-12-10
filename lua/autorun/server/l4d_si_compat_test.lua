-- Consumed opt-in marker: production loads no test driver.
local request = "l4d_si_compat_runtime_request.txt"
if not file.Exists(request, "DATA") then return end
local value = file.Read(request, "DATA")
file.Delete(request)
if not game.SinglePlayer() or (value ~= "baseline-v1" and value ~= "smoker-v1") then return end
AddCSLuaFile("l4d_si_compat_dev/runtime_client.lua")
local start = include("l4d_si_compat_dev/runtime.lua")
start(value)
