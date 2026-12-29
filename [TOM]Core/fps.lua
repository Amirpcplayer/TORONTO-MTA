local function updateFPS(msSinceLastFrame)
fps = (1 / msSinceLastFrame) * 1000
end
addEventHandler("onClientPreRender", root, updateFPS)

addCommandHandler("fps",
function (thePlayer, command)
	local networkStats = getNetworkStats() or {}
	local ping = getPlayerPing(getLocalPlayer()) or 0
	local packetLoss = tonumber(networkStats.packetlossLastSecond) or 0
	exports["[TOM]Notification"]:addNotification(
		"FPS: "..math.ceil(fps).."/"..getFPSLimit().." | Ping: "..ping.."ms | Packet Loss: "..string.format("%.1f",packetLoss).."%",
		"info"
	)
end)
--| Max FPS: ("..getFPSLimit()..")