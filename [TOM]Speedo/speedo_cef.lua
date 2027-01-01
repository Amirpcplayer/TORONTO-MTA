-- [TOM] TORONTO Premium CEF Speedometer
-- CEF owns all visual design and animation. Lua only collects vehicle state
-- and composites the transparent browser surface into the game.

local screenW, screenH = guiGetScreenSize()
local speedoBrowser
local browserReady = false
local isHudVisible = false
local isPolling = false
local lastPayload
local BROWSER_W, BROWSER_H = 520, 320
local fuelSnapshotVehicle
local fuelSnapshotValue

local function clamp(value, minimum, maximum)
    value = tonumber(value) or minimum
    return math.max(minimum, math.min(maximum, value))
end

local function encodePayload(payload)
    local encoded = toJSON(payload, true)
    if type(encoded) ~= "string" then return nil end
    -- MTA serializes a root Lua table as a one-item JSON array.
    if encoded:sub(1, 1) == "[" and encoded:sub(-1) == "]" then
        encoded = encoded:sub(2, -2)
    end
    return encoded
end

local function getVehiclePayload()
    local vehicle = getPedOccupiedVehicle(localPlayer)
    local canDisplay = isElement(vehicle)
        and getPedOccupiedVehicleSeat(localPlayer) == 0
        and getElementData(localPlayer, "nowSpeedo") ~= false
        and getElementData(localPlayer, "disAll") ~= true
        and getElementData(localPlayer, "toronto:loadingScreen") ~= true

    if not canDisplay then
        return { visible = false }
    end

    local gear = getVehicleCurrentGear(vehicle) or 0
    local vx, vy, vz = getElementVelocity(vehicle)
    -- Keep sub-km/h precision; the shared helper floors to whole numbers.
    local speed = clamp(math.sqrt(vx * vx + vy * vy + vz * vz) * 160.9344, 0, 999)
    local rpm = clamp(getVehicleRPM(vehicle) or 0, 0, 10000)
    -- Vehicle element data is the only fuel source, independent of spawn origin.
    local rawFuel = fuelSnapshotVehicle == vehicle and fuelSnapshotValue or tonumber(getElementData(vehicle, "fuel"))
    local fuel = rawFuel ~= nil and clamp(rawFuel, 0, 100) or 0

    return {
        visible = true,
        speed = speed,
        maxSpeed = 240,
        rpm = rpm,
        maxRpm = 10000,
        fuel = fuel,
        gear = gear > 0 and tostring(gear) or (speed < 2 and "N" or "R"),
        engine = getVehicleEngineState(vehicle) == true,
        locked = isVehicleLocked(vehicle) == true,
        handbrake = getElementData(vehicle, "dasti") == true,
        lights = getVehicleOverrideLights(vehicle) == 2,
        vehicle = getVehicleName(vehicle) or "TORONTO MOTOR"
    }
end

local function pushVehicleData()
    if not browserReady or not isElement(speedoBrowser) then return end

    local payload = getVehiclePayload()
    isHudVisible = payload.visible == true
    local encoded = encodePayload(payload)
    if not encoded then
        outputDebugString("[TOM] Speedo: failed to encode CEF payload.", 2)
        return
    end

    if encoded ~= lastPayload then
        executeBrowserJavascript(speedoBrowser,
            "window.setSpeedoData && window.setSpeedoData(" .. encoded .. ");")
        lastPayload = encoded
    end
end

local function updateRefreshState()
    local vehicle = getPedOccupiedVehicle(localPlayer)
    local shouldPoll = isElement(vehicle)
        and getPedOccupiedVehicleSeat(localPlayer) == 0
        and getElementData(localPlayer, "nowSpeedo") ~= false
        and getElementData(localPlayer, "disAll") ~= true
        and getElementData(localPlayer, "toronto:loadingScreen") ~= true

    if shouldPoll then
        if not isPolling then
            isPolling = true
            lastPayload = nil
            pushVehicleData()
        end
    else
        isPolling = false
        if browserReady and isElement(speedoBrowser) and (isHudVisible or lastPayload ~= '{"visible":false}') then
            isHudVisible = false
            lastPayload = '{"visible":false}'
            executeBrowserJavascript(speedoBrowser,
                "window.setSpeedoData && window.setSpeedoData({visible:false});")
        end
    end
end

local function createSpeedoBrowser()
    screenW, screenH = guiGetScreenSize()
    browserReady = false
    if isElement(speedoBrowser) then destroyElement(speedoBrowser) end

    speedoBrowser = createBrowser(BROWSER_W, BROWSER_H, true, true)
    if not speedoBrowser then
        outputDebugString("[TOM] Speedo: CEF browser creation failed.", 1)
        return false
    end

    addEventHandler("onClientBrowserCreated", speedoBrowser, function()
        if source ~= speedoBrowser then return end
        if not loadBrowserURL(speedoBrowser, "http://mta/local/ui/index.html") then
            outputDebugString("[TOM] Speedo: failed to load ui/index.html.", 1)
        end
    end)

    addEventHandler("onClientBrowserDocumentReady", speedoBrowser, function()
        if source ~= speedoBrowser then return end
        browserReady = true
        lastPayload = nil
        updateRefreshState()
        outputDebugString("[TOM] Speedo: premium CEF interface is ready.", 3)
    end)

    addEventHandler("onClientBrowserLoadingFailed", speedoBrowser, function(url, code, description)
        outputDebugString("[TOM] Speedo: CEF load failed (" .. tostring(code) .. "): " ..
            tostring(description) .. " | " .. tostring(url), 1)
    end)
    return true
end

local function drawSpeedo()
    if not browserReady or not isHudVisible or not isElement(speedoBrowser) then return end

    screenW, screenH = guiGetScreenSize()
    local scale = clamp(screenH / 900, 0.76, 1.12)
    local width = math.floor(BROWSER_W * scale)
    local height = math.floor(BROWSER_H * scale)
    local margin = math.floor(22 * scale)
    local x = math.max(4, screenW - width - margin)
    local y = math.max(4, screenH - height - margin)

    -- This only composites the CEF browser texture. All shapes, gradients,
    -- glow, depth and motion are implemented in HTML/CSS/JavaScript.
    dxDrawImage(x, y, width, height, speedoBrowser, 0, 0, 0,
        tocolor(255, 255, 255, 255), true)
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    createSpeedoBrowser()
    updateRefreshState()
end)

addEventHandler("onClientVehicleEnter", root, function(player, seat)
    if player == localPlayer and seat == 0 then
        updateRefreshState()
        -- Read the active vehicle's own fuel data immediately on entry.
        pushVehicleData()
    end
end)

addEventHandler("onClientVehicleExit", root, function(player, seat)
    if player == localPlayer and seat == 0 then
        fuelSnapshotVehicle = nil
        fuelSnapshotValue = nil
        updateRefreshState()
    end
end)

addEventHandler("onClientElementDataChange", localPlayer, function(dataName)
    if dataName == "nowSpeedo" or dataName == "disAll" or dataName == "toronto:loadingScreen" then
        updateRefreshState()
    end
end)

-- Fuel can arrive through synced element data shortly after entering a vehicle.
-- Push it to CEF immediately when the vehicle data becomes available instead of
-- waiting for the next periodic HUD refresh.
addEventHandler("onClientElementDataChange", root, function(dataName)
    if dataName ~= "fuel" then return end
    local vehicle = getPedOccupiedVehicle(localPlayer)
    if source == vehicle and getPedOccupiedVehicleSeat(localPlayer) == 0 then
        -- Replicated data becomes the live source once it arrives.
        fuelSnapshotVehicle = nil
        fuelSnapshotValue = nil
        pushVehicleData()
    end
end)

-- Use the authoritative server snapshot instead of waiting for client replication.
addEvent("TOM:Speedo:fuelSync", true)
addEventHandler("TOM:Speedo:fuelSync", resourceRoot, function(vehicle, fuel)
    if not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" then return end
    if getPedOccupiedVehicle(localPlayer) ~= vehicle or getPedOccupiedVehicleSeat(localPlayer) ~= 0 then return end
    fuelSnapshotVehicle = vehicle
    fuelSnapshotValue = clamp(fuel, 0, 100)
    pushVehicleData()
end)

addEventHandler("onClientPreRender", root, function()
    if isPolling then pushVehicleData() end
end)

addEventHandler("onClientRender", root, drawSpeedo)

addEventHandler("onClientScreenSizeChange", root, function()
    screenW, screenH = guiGetScreenSize()
end)

addEventHandler("onClientRestore", root, function()
    updateRefreshState()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    isPolling = false
    fuelSnapshotVehicle = nil
    fuelSnapshotValue = nil
    if isElement(speedoBrowser) then destroyElement(speedoBrowser) end
    speedoBrowser = nil
    browserReady = false
    isHudVisible = false
end)
