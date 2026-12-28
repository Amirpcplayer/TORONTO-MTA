local isSpeaker = false
local accSys = exports["[TOM]Accounts"]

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
	    exports["[TOM]Notification"]:addNotification(hitElement, "Error" , 'info')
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
	exports["[TOM]Notification"]:addNotification(source, "Shoma Ba Movafaghiat Speaker Kharidid!" , 'success')
	exports["[TOM]Notification"]:addNotification(source, "CMD Estefade Az Speaker /speaker" , 'info')
	else
	    exports["[TOM]Notification"]:addNotification(hitElement, "Shoma Gold Kafi Nadarid" , 'error')
	end
	else
	    exports["[TOM]Notification"]:addNotification(hitElement, "Shoma Gold Kafi Nadarid" , 'error')
	end
end
addEvent("BefroshSpeaker",true)
addEventHandler("BefroshSpeaker", root, BefroshSpeaker)]]
-----------------------------------------------------

speakerBox = { } -- Physical speaker objects placed on foot.
local speakerVehicle = { } -- Vehicle speakers are audio-only; no physical object is created.

local function hasPlayerSpeaker(player)
    return isElement(speakerBox[player]) or isElement(speakerVehicle[player])
end
-- Speaker subscription is mandatory for every player, including staff.
-- pSpeakerExpire stores the Unix timestamp at which the subscription ends.
local function hasActiveSpeakerSubscription(player, notify)
    if not isElement(player) or getElementType(player) ~= "player" then return false end
    local expiryValue = accSys:GetPlayerData(player, "pSpeakerExpire")
    if expiryValue == false or expiryValue == nil then
        outputDebugString("[TOM]Speaker: pSpeakerExpire is missing; import database/updates/005_speaker_subscription_expiry.sql into the Accounts database.", 1)
        if notify then
            exports["[TOM]Notification"]:addNotification(player, "Tanzimate database-ye Speaker kamel nist. Migration 005 ra rooye database asli ejra konid.", "error")
        end
        return false
    end
    local expiresAt = tonumber(expiryValue) or 0
    if expiresAt > os.time() then return true end

    local legacyDays = tonumber(accSys:GetPlayerData(player, "pSpeaker")) or 0
    if legacyDays > 0 then accSys:SetPlayerData(player, "pSpeaker", 0) end

    if notify then
        if expiresAt > 0 then
            exports["[TOM]Notification"]:addNotification(player, "Moddat Speaker Shoma Be Payan Resid!","error")
        else
            exports["[TOM]Notification"]:addNotification(player, "Baraye Estefade Az Speaker Bayad Aval An Ra Kharidari Konid!","error")
        end
    end
    return false
end

local function removePlayerSpeaker(player, message)
    local hadSpeaker = false
    if isElement(speakerBox[player]) then
        destroyElement(speakerBox[player])
        hadSpeaker = true
    end
    speakerBox[player] = nil
    if isElement(speakerVehicle[player]) then hadSpeaker = true end
    speakerVehicle[player] = nil
    if hadSpeaker then
        triggerClientEvent(root, "onPlayerDestroySpeakerBox", root, player)
        if isElement(player) then
            removeEventHandler("onPlayerQuit", player, destroySpeakersOnPlayerQuit)
            if message then print(player, message, 255, 0, 0) end
        end
    end
end

addCommandHandler("speaker", function(thePlayer)
    if not hasActiveSpeakerSubscription(thePlayer, true) then return end
    local isSpeaker = hasPlayerSpeaker(thePlayer)
    triggerClientEvent(thePlayer, "onPlayerViewSpeakerManagment", thePlayer, isSpeaker)
end)

-- Dedicated request event avoids collisions with legacy speaker resources/events.
addEvent("4L:Speaker:create", true)
addEventHandler("4L:Speaker:create", root, function(url)
    local thePlayer = client
    if not isElement(thePlayer) or getElementType(thePlayer) ~= "player" then return end
    outputDebugString("[TOM]Speaker: create request received from "..getPlayerName(thePlayer), 3)

    local function fail(reason)
        outputDebugString("[TOM]Speaker: create failed for "..getPlayerName(thePlayer)..": "..tostring(reason), 2)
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

    -- Replace any previous speaker before creating the new mode.
    removePlayerSpeaker(thePlayer)

    local newSpeaker = nil
    if attachToVehicle then
        -- Vehicle mode is intentionally audio-only: do not create an object,
        -- do not attach a physical prop, and let the 3D sound follow the vehicle.
        speakerVehicle[thePlayer] = vehicle
    else
        -- Compact physical speaker model for on-foot placement.
        newSpeaker = createObject(2232, x, y, z - 0.72, 0, 0, rotation)
        if not isElement(newSpeaker) then
            fail("Object 2232 ijad nashod. Object limit/resource errors ra check kon.")
            return
        end
        setElementDimension(newSpeaker, dimension)
        setElementInterior(newSpeaker, interior)
        -- Keep the speaker visible, but make it non-solid so players can walk through it.
        setElementCollisionsEnabled(newSpeaker, false)
        setObjectScale(newSpeaker, 0.40)
        speakerBox[thePlayer] = newSpeaker
    end

    print(thePlayer, "#ff0000[Speaker] #ffb90aIjad Shode!", 0, 255, 0)
    addEventHandler("onPlayerQuit", thePlayer, destroySpeakersOnPlayerQuit)
    triggerClientEvent(root, "onPlayerStartSpeakerBoxSound", root, thePlayer, url, attachToVehicle, dimension, newSpeaker or false)
    triggerClientEvent(thePlayer, "speaker:result", resourceRoot, true, "SPEAKER_CREATED")
    outputDebugString("[TOM]Speaker: object "..tostring(newSpeaker).." created for "..getPlayerName(thePlayer), 3)
end)

addEvent("onPlayerDestroySpeakerBox", true)
addEventHandler("onPlayerDestroySpeakerBox", root, function()
    local thePlayer = client
    if not isElement(thePlayer) or not hasActiveSpeakerSubscription(thePlayer, true) then return end
    if hasPlayerSpeaker(thePlayer) then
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
    if not volume or volume < 0 or volume > 1 or not hasPlayerSpeaker(thePlayer) then return end
    triggerClientEvent(root, "onPlayerChangeSpeakerBoxVolumeC", root, thePlayer, volume)
end)

setTimer(function()
    -- Iterate players rather than speakerBox so audio-only vehicle speakers
    -- are also checked for expiry and destroyed vehicles.
    for _, player in ipairs(getElementsByType("player")) do
        if speakerVehicle[player] and not isElement(speakerVehicle[player]) then
            -- If the vehicle is destroyed, stop its audio-only speaker.
            removePlayerSpeaker(player)
        elseif hasPlayerSpeaker(player) and not hasActiveSpeakerSubscription(player, false) then
            removePlayerSpeaker(player, "#ff0000[Speaker] #ffffffModdat kharid Speaker be payan resid.")
        end
    end
end, 60000, 0)

function destroySpeakersOnPlayerQuit()
    removePlayerSpeaker(source)
end