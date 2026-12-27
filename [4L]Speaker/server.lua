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

addEvent("onPlayerPlaceSpeakerBox", true)
addEventHandler("onPlayerPlaceSpeakerBox", root, function(url, isCar)
    local thePlayer = client
    if not isElement(thePlayer) then return end
    if not hasActiveSpeakerSubscription(thePlayer, true) then
        triggerClientEvent(thePlayer, "speaker:result", resourceRoot, false, "Speaker subscription-et faal nist.")
        return
    end
    if type(url) ~= "string" or url == "" or #url > 2048 then
        triggerClientEvent(thePlayer, "speaker:result", resourceRoot, false, "Link-e music motabar nist.")
        return
    end
    if isCar ~= true and isCar ~= false then isCar = false end
    if isCar and not isPedInVehicle(thePlayer) then
        exports["[4L]Notification"]:addNotification(thePlayer, "Baraye Speaker Mashini Bayad Savar Khodro Bashid!","error")
        triggerClientEvent(thePlayer, "speaker:result", resourceRoot, false, "Baraye Sakht-e Speaker Mashini bayad savar khodro bashi.")
        return
    end

    local x, y, z = getElementPosition(thePlayer)
    local rx = select(1, getElementRotation(thePlayer))
    local dimension, interior = getElementDimension(thePlayer), getElementInterior(thePlayer)
    local vehicle = getPedOccupiedVehicle(thePlayer)
    local attachToVehicle = isElement(vehicle) and isCar == true

    -- On foot: place the speaker at the ground position and leave it there.
    -- In any occupied vehicle (car, bike, bicycle, helicopter, etc.): attach it to that vehicle.
    if not attachToVehicle then
        isCar = false
        local groundZ = getGroundPosition(x, y, z + 1)
        if type(groundZ) == "number" and groundZ > -1000 then
            z = groundZ
        end
    end

    local newSpeaker = createObject(2229, x, y, z-0.85, 0, 0, rx)
    if not isElement(newSpeaker) then
        exports["[4L]Notification"]:addNotification(thePlayer, "Sakht Speaker ba moshkel movajeh shod.", "error")
        triggerClientEvent(thePlayer, "speaker:result", resourceRoot, false, "Sakht-e Speaker fail shod.")
        return
    end

    local previousSpeaker = speakerBox[thePlayer]
    speakerBox[thePlayer] = newSpeaker
    if isElement(previousSpeaker) then destroyElement(previousSpeaker) end
    triggerClientEvent(root, "onPlayerDestroySpeakerBox", root, thePlayer)
    setElementDimension(newSpeaker, dimension)
    setElementInterior(newSpeaker, interior)
    setObjectScale(newSpeaker, 0.85)

    if attachToVehicle then
        attachElements(newSpeaker, vehicle, -0.7, -1.5, -0.5, 0, 90, 0)
    end

    print(thePlayer, "#ff0000[Speaker] #ffb90aIjad Shode!", 0, 255, 0)
    addEventHandler("onPlayerQuit", thePlayer, destroySpeakersOnPlayerQuit)
    triggerClientEvent(root, "onPlayerStartSpeakerBoxSound", root, thePlayer, url, isCar, dimension, newSpeaker)
    triggerClientEvent(thePlayer, "speaker:result", resourceRoot, true, "SPEAKER_CREATED")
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