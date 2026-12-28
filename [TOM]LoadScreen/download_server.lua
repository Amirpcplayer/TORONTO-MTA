-- TORONTO download overlay test stream.
-- Sends 20 MiB of non-compressible payload through the real MTA connection.
-- The client measures its displayed MB/s from the bytes actually received.

local TOTAL_BYTES = 20 * 1024 * 1024
local CHUNK_BYTES = 16 * 1024
local INTERVAL_MS = 50
local activeSession = nil
local lastTestAt = {}

local function makePayload(size)
	local bytes = {}
	for i = 1, size do
		bytes[i] = string.char(math.random(0, 255))
	end
	return table.concat(bytes)
end

addEventHandler("onResourceStart", resourceRoot, function()
	math.randomseed(getTickCount() + getRealTime().timestamp)
end)

addCommandHandler("testlogin", function(player)
	if not isElement(player) or getElementType(player) ~= "player" then return end
	if getElementData(player, "loggedIn") ~= true then
		outputChatBox("[TORONTO] You must log in before running /testlogin.", player, 255, 90, 90)
		return
	end
	if activeSession then
		outputChatBox("[TORONTO] A download test is already running.", player, 255, 190, 70)
		return
	end

	local now = getTickCount()
	if lastTestAt[player] and now - lastTestAt[player] < 120000 then
		outputChatBox("[TORONTO] Please wait before starting another test.", player, 255, 190, 70)
		return
	end
	lastTestAt[player] = now

	local session = {player = player, sent = 0}
	activeSession = session
	triggerClientEvent(player, "toronto:testDownloadStart", resourceRoot, TOTAL_BYTES)
	outputChatBox("[TORONTO] Starting a real 20 MB connection test...", player, 80, 190, 255)

	session.timer = setTimer(function()
		if activeSession ~= session then return end
		if not isElement(player) then
			if isTimer(session.timer) then killTimer(session.timer) end
			activeSession = nil
			return
		end

		local amount = math.min(CHUNK_BYTES, TOTAL_BYTES - session.sent)
		if amount <= 0 then
			if isTimer(session.timer) then killTimer(session.timer) end
			triggerClientEvent(player, "toronto:testDownloadComplete", resourceRoot)
			outputChatBox("[TORONTO] 20 MB test completed.", player, 80, 220, 130)
			activeSession = nil
			return
		end

		local payload = makePayload(amount)
		if triggerClientEvent(player, "toronto:testDownloadChunk", resourceRoot, payload) then
			session.sent = session.sent + amount
		else
			if isTimer(session.timer) then killTimer(session.timer) end
			activeSession = nil
		end

		if session.sent >= TOTAL_BYTES then
			if isTimer(session.timer) then killTimer(session.timer) end
			triggerClientEvent(player, "toronto:testDownloadComplete", resourceRoot)
			outputChatBox("[TORONTO] 20 MB test completed.", player, 80, 220, 130)
			activeSession = nil
		end
	end, INTERVAL_MS, 0)
end)

addEventHandler("onPlayerQuit", root, function()
	lastTestAt[source] = nil
	if activeSession and activeSession.player == source then
		if isTimer(activeSession.timer) then killTimer(activeSession.timer) end
		activeSession = nil
	end
end)
