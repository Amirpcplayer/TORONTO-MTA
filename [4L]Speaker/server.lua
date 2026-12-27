local isSpeaker = false
local accSys = exports["[4L]Accounts"]

function print ( player, message, r, g, b )
	outputChatBox ( message, player, r, g, b,true )
end

-----------------------------------------------------
--[[local speakermarker = createMarker(-20.6513671875,-56.716796875,1002.546875, 'cylinder', 1.5, 255, 255, 0, 50, thePlayer)
 
function tts (thePlyaer)
	setElementInterior(speakermarker,6)
end
addEventHandler("onResourceStart", root, tts)
-----------------------------------------------------
addEventHandler("onMarkerHit",speakermarker,
function(hitElement,matchingDimension)
	if (hitElement and getElementType(hitElement)) == "player" then
		triggerClientEvent ( hitElement, "BiadPanelSpeaker", hitElement)
	else
	    exports["[4L]Notification"]:addNotification(hitElement, "Error" , 'info')
	end
end)
-----------------------------------------------------
function BefroshSpeaker(root, thePlayer)
	if accSys:GetPlayerData(thePlayer,"pGold") >= 4999 then
	local kamkong = tonumber(accSys:GetPlayerData(source,"pGold"))
	local speakerss = tonumber(accSys:GetPlayerData(source,"pSpeaker"))
	local mohkamkari = accSys:SetPlayerData(source,"pGold", kamkong - 5000)
	if (mohkamkari) then
	accSys:SetPlayerData(source,"pSpeaker", speakerss + 1)
	exports["[4L]Notification"]:addNotification(source, "Shoma Ba Movafaghiat Speaker Kharidid!" , 'success')
	exports["[4L]Notification"]:addNotification(source, "CMD Estefade Az Speaker /speaker" , 'info')
	else
	    exports["[4L]Notification"]:addNotification(hitElement, "Shoma Gold Kafi Nadarid" , 'error')
	end
	else
	    exports["[4L]Notification"]:addNotification(hitElement, "Shoma Gold Kafi Nadarid" , 'error')
	end
end
addEvent("BefroshSpeaker",true)
addEventHandler("BefroshSpeaker", root, BefroshSpeaker)]]
-----------------------------------------------------

speakerBox = { }
-- Speaker subscription is mandatory for every player, including staff.
-- pSpeakerExpire stores the Unix timestamp at which the subscription ends.
local function hasActiveSpeakerSubscription(player, notify)
    if not isElement(player) or getElementType(player) ~= "player" then return false end
    local expiryValue = accSys:GetPlayerData(player, "pSpeakerExpire")
    if expiryValue == false or expiryValue == nil then
        outputDebugString("[4L]Speaker: pSpeakerExpire is missing; import database/updates/005_speaker_subscription_expiry.sql into the Accounts database.", 1)
        if notify then
            exports["[4L]Notification"]:addNotification(player, "Tanzimate database-ye Speaker kamel nist. Migration 005 ra rooye database asli ejra konid.", "error")
        end
        return false
    end
    local expiresAt = tonumber(expiryValue) or 0
    if expiresAt > os.time() then return true end

    local legacyDays = tonumber(accSys:GetPlayerData(player, "pSpeaker")) or 0
    if legacyDays > 0 then accSys:SetPlayerData(player, "pSpeaker", 0) end

    if notify then
        if expiresAt > 0 then
            exports["[4L]Notification"]:addNotification(player, "Moddat Speaker Shoma Be Payan Resid!","error")
        else
            exports["[4L]Notification"]:addNotification(player, "Baraye Estefade Az Speaker Bayad Aval An Ra Kharidari Konid!","error")
        end
    end
    return false
end

local function removePlayerSpeaker(player, message)
    if isElement(speakerBox[player]) then
        destroyElement(speakerBox[player])
        speakerBox[player] = nil
        triggerClientEvent(root, "onPlayerDestroySpeakerBox", root, player)
        if isElement(player) then
            removeEventHandler("onPlayerQuit", player, destroySpeakersOnPlayerQuit)
            if message then print(player, message, 255, 0, 0) end
        end
    end
end

addCommandHandler("speaker", function(thePlayer)
    if not hasActiveSpeakerSubscription(thePlayer, true) then return end
    local isSpeaker = isElement(speakerBox[thePlayer]) and true or false
    triggerClientEvent(thePlayer, "onPlayerViewSpeakerManagment", thePlayer, isSpeaker)
end)

-- Dedicated request event avoids collisions with legacy speaker resources/events.
addEvent("4L:Speaker:create", true)
addEventHandler("4L:Speaker:create", root, function(url)
    local thePlayer = client
    if not isElement(thePlayer) or getElementType(thePlayer) ~= "player" then return end
    outputDebugString("[4L]Speaker: create request received from "..getPlayerName(thePlayer), 3)

    local function fail(reason)
        outputDebugString("[4L]Speaker: create failed for "..getPlayerName(thePlayer)..": "..tostring(reason), 2)
        triggerClientEvent(thePlayer, "speaker:result", resourceRoot, false, tostring(reason))
    end

    if not hasActiveSpeakerSubscription(thePlayer, true) then
        fail("Speaker subscription-et faal nist.")
        return
    end
    if type(url) ~= "string" or url == "" or #url > 2048 then
        fail("Link-e music motabar nist.")
        return
    end

    local x, y, z = getElementPosition(thePlayer)
    local rotation = getElementRotation(thePlayer)
    local dimension, interior = getElementDimension(thePlayer), getElementInterior(thePlayer)
    local vehicle = getPedOccupiedVehicle(thePlayer)
    local attachToVehicle = isElement(vehicle)

    -- getGroundPosition is client-side only in MTA and cannot be called here.
    -- A grounded player's element Z is already the floor-level reference; keep
    -- the speaker's model offset when placing it on foot. Vehicle placement is
    -- handled by attachElements below.
    local newSpeaker = createObject(2229, x, y, z - 0.85, 0, 0, rotation)
    if not isElement(newSpeaker) then
        fail("Object 2229 ijad nashod. Object limit/resource errors ra check kon.")
        return
    end

    setElementDimension(newSpeaker, dimension)
    setElementInterior(newSpeaker, interior)
    setObjectScale(newSpeaker, 0.85)
    if attachToVehicle then
        local attached = attachElements(newSpeaker, vehicle, -0.7, -1.5, -0.5, 0, 90, 0)
        if not attached then
            destroyElement(newSpeaker)
            fail("Attach kardan Speaker be mashin fail shod.")
            return
        end
    end

    local previousSpeaker = speakerBox[thePlayer]
    speakerBox[thePlayer] = newSpeaker
    if isElement(previousSpeaker) then destroyElement(previousSpeaker) end

    triggerClientEvent(root, "onPlayerDestroySpeakerBox", root, thePlayer)
    print(thePlayer, "#ff0000[Speaker] #ffb90aIjad Shode!", 0, 255, 0)
    addEventHandler("onPlayerQuit", thePlayer, destroySpeakersOnPlayerQuit)
    triggerClientEvent(root, "onPlayerStartSpeakerBoxSound", root, thePlayer, url, attachToVehicle, dimension, newSpeaker)
    triggerClientEvent(thePlayer, "speaker:result", resourceRoot, true, "SPEAKER_CREATED")
    outputDebugString("[4L]Speaker: object "..tostring(newSpeaker).." created for "..getPlayerName(thePlayer), 3)
end)

addEvent("onPlayerDestroySpeakerBox", true)
addEventHandler("onPlayerDestroySpeakerBox", root, function()
    local thePlayer = client
    if not isElement(thePlayer) or not hasActiveSpeakerSubscription(thePlayer, true) then return end
    if isElement(speakerBox[thePlayer]) then
        removePlayerSpeaker(thePlayer, "#ff0000[Speaker] #ffffffHazf Shod")
    else
        print(thePlayer, "#ff0000[Speaker] #ffffffGhablan Bardashte Shode!", 255, 255, 0)
        triggerClientEvent(thePlayer, "speaker:result", resourceRoot, false, "Hich speaker-i baraye hazf vojood nadarad.")
    end
end)

addEvent("onPlayerChangeSpeakerBoxVolume", true)
addEventHandler("onPlayerChangeSpeakerBoxVolume", root, function(to)
    local thePlayer = client
    if not isElement(thePlayer) or not hasActiveSpeakerSubscription(thePlayer, true) then return end
    local volume = tonumber(to)
    if not volume or volume < 0 or volume > 1 or not isElement(speakerBox[thePlayer]) then return end
    triggerClientEvent(root, "onPlayerChangeSpeakerBoxVolumeC", root, thePlayer, volume)
end)

setTimer(function()
    for player, object in pairs(speakerBox) do
        if not isElement(player) or not isElement(object) then
            speakerBox[player] = nil
        elseif not hasActiveSpeakerSubscription(player, false) then
            removePlayerSpeaker(player, "#ff0000[Speaker] #ffffffModdat kharid Speaker be payan resid.")
        end
    end
end, 60000, 0)

function destroySpeakersOnPlayerQuit()
    if isElement(speakerBox[source]) then
        destroyElement(speakerBox[source])
        speakerBox[source] = nil
        triggerClientEvent(root, "onPlayerDestroySpeakerBox", root, source)
    end
end