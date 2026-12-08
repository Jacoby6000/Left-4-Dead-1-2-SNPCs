if not CLIENT then return end
net.Receive("l4d_si_compat.runtime", function()
	net.Start("l4d_si_compat.runtime_result")
	net.WriteString(util.TableToJSON({vj = VJ ~= nil, player = IsValid(LocalPlayer()), hunter = scripted_ents.GetStored("npc_vj_l4d2_hunter") ~= nil}))
	net.SendToServer()
end)
