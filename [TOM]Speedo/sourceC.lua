-- [TOM] Speedo vehicle controls and shared vehicle helpers.
-- HUD rendering is handled exclusively by the CEF interface in speedo_cef.lua.

local EngineOn = false

function getElementSpeed(element, unit)
    if not isElement(element) then return false end
    local x, y, z = getElementVelocity(element)
    local speed = math.sqrt(x * x + y * y + z * z) * 100
    if unit == "mph" or unit == 1 or unit == "1" then
        return math.floor(speed)
    end
    return math.floor(speed * 1.609344)
end

function getVehicleRPM(vehicle)
    if not isElement(vehicle) or not getVehicleEngineState(vehicle) then return 0 end
    local gear = getVehicleCurrentGear(vehicle)
    local speed = getElementSpeed(vehicle, "kmh") or 0
    local rpm
    if gear > 0 then
        rpm = math.floor((speed / gear) * 144 + 0.5)
    else
        rpm = math.floor(speed * 100 + 0.5)
    end
    return math.max(650, math.min(9900, rpm))
end

function math.round(number, decimals, method)
    decimals = decimals or 0
    local factor = 10 ^ decimals
    if method == "ceil" or method == "floor" then
        return math[method](number * factor) / factor
    end
    return tonumber(("%." .. decimals .. "f"):format(number))
end

addEvent("EngineOn", true)
addEventHandler("EngineOn", root, function()
    EngineOn = true
end)

addEvent("EngineOff", true)
addEventHandler("EngineOff", root, function()
    EngineOn = false
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    setElementData(localPlayer, "nowSpeedo", true)
    setElementData(localPlayer, "toronto:premiumSpeedo", true, false)
end)

-- Seat belt toggle (N).
bindKey("n", "down", function()
    if not isPedInVehicle(localPlayer) then return end
    local vehicle = getPedOccupiedVehicle(localPlayer)
    if not isElement(vehicle) or getElementModel(vehicle) == 481 then return end

    if getElementData(localPlayer, "kamarband") == true then
        triggerServerEvent("beband", localPlayer)
    else
        triggerServerEvent("bazkon", localPlayer)
    end
end)

addEvent("PlayKamarbandClose", true)
addEventHandler("PlayKamarbandClose", root, function()
    local sound = playSound("sound/belt_close.mp3", false)
    if sound then setSoundVolume(sound, 1) end
end)

addEvent("PlayKamarbandOpen", true)
addEventHandler("PlayKamarbandOpen", root, function()
    local sound = playSound("sound/belt_open.mp3", false)
    if sound then setSoundVolume(sound, 1) end
end)

-- Handbrake toggle (3).
bindKey("3", "down", function()
    if not isPedInVehicle(localPlayer) then return end
    if getPedOccupiedVehicleSeat(localPlayer) ~= 0 then return end
    triggerServerEvent("Dasti", localPlayer)
end)

addEvent("PlayFalse", true)
addEventHandler("PlayFalse", root, function()
    local sound = playSound("sound/brake_false.mp3", false)
    if sound then setSoundVolume(sound, 1) end
end)

addEvent("PlayTrue", true)
addEventHandler("PlayTrue", root, function()
    local sound = playSound("sound/brake_true.mp3", false)
    if sound then setSoundVolume(sound, 1) end
end)

addEventHandler("onClientVehicleExit", root, function(player, seat)
    if player == localPlayer and seat == 0 and type(setCruiseControlState) == "function" then
        setCruiseControlState(false)
    end
end)

local fuelOperationSound

addEvent("fillsoundstart", true)
addEventHandler("fillsoundstart", root, function(player)
    if player ~= localPlayer or isElement(fuelOperationSound) then return end
    fuelOperationSound = playSound("sound/fuel_operation.mp3", true)
    if fuelOperationSound then setSoundVolume(fuelOperationSound, 2) end
end)

addEvent("fillsoundstop", true)
addEventHandler("fillsoundstop", root, function(player)
    if player ~= localPlayer then return end
    if isElement(fuelOperationSound) then
        stopSound(fuelOperationSound)
    end
    fuelOperationSound = nil
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isElement(fuelOperationSound) then
        stopSound(fuelOperationSound)
    end
    if isElement(localPlayer) then
        removeElementData(localPlayer, "toronto:premiumSpeedo")
    end
end)
