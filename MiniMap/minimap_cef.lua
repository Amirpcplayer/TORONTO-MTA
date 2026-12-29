-- [TOM] CEF Minimap
-- CEF renders the complete UI; Lua only supplies live GTA world state.
-- The map texture is geographical data. All UI, markers and effects are vector/canvas.

local screenW, screenH = guiGetScreenSize()
local mapBrowser
local browserReady = false
local updateTimer
-- Feed the browser at 20 Hz; the canvas interpolates every frame at 60 FPS.
-- This avoids flooding CEF with 30+ Lua-to-JS calls per second.
local MAP_UPDATE_MS = 50
local OBJECT_REFRESH_MS = 1200
local cachedBlips, cachedAreas = {}, {}
local lastObjectRefresh = 0
local lastDimension, lastInterior
local minimapZoom = 1.0
local fullMapVisible = false
local f1PanelVisible = false

addEvent("onClientF1PanelVisibilityChange", true)
addEventHandler("onClientF1PanelVisibilityChange", root, function(isVisible)
    f1PanelVisible = isVisible == true
end)

addEventHandler("onClientPlayerMapShow", root, function()
    fullMapVisible = true
end)
addEventHandler("onClientPlayerMapHide", root, function()
    fullMapVisible = false
end)
local MIN_MINIMAP_ZOOM, MAX_MINIMAP_ZOOM = 0.65, 1.8

local function encodePayload(payload)
    local encoded = toJSON(payload, true)
    if type(encoded) ~= "string" then return nil end
    if encoded:sub(1, 1) == "[" and encoded:sub(-1) == "]" then
        encoded = encoded:sub(2, -2)
    end
    return encoded
end

local function refreshMapObjects(dimension, interior)
    local now = getTickCount()
    if now - lastObjectRefresh < OBJECT_REFRESH_MS
        and dimension == lastDimension and interior == lastInterior then
        return
    end
    lastObjectRefresh = now
    lastDimension, lastInterior = dimension, interior
    cachedBlips, cachedAreas = {}, {}

    for _, blip in ipairs(getElementsByType("blip")) do
        if isElement(blip)
            and getElementDimension(blip) == dimension
            and getElementInterior(blip) == interior
            and not getElementData(blip, "DoNotDrawOnMaximap") then
            local bx, by = getElementPosition(blip)
            local r, g, b, a = getBlipColor(blip)
            cachedBlips[#cachedBlips + 1] = {
                x = bx, y = by, icon = tonumber(getBlipIcon(blip)) or 0,
                size = tonumber(getBlipSize(blip)) or 2,
                r = r or 255, g = g or 255, b = b or 255, a = a or 255
            }
        end
    end

    for _, area in ipairs(getElementsByType("radararea")) do
        if isElement(area)
            and getElementData(area, "toronto:safeZone") == true
            and getElementDimension(area) == dimension
            and getElementInterior(area) == interior then
            local ax, ay = getElementPosition(area)
            local aw, ah = getRadarAreaSize(area)
            local r, g, b, a = getRadarAreaColor(area)
            cachedAreas[#cachedAreas + 1] = {
                x = ax, y = ay, w = aw, h = ah,
                r = r or 255, g = g or 80, b = b or 80, a = a or 100,
                flash = isRadarAreaFlashing(area)
            }
        end
    end
end

local function getPlayerHeading()
    -- North-up map: only the player arrow uses the ped's facing direction.
    return getPedRotation(localPlayer) or 0
end

local function changeMinimapZoom(amount)
    minimapZoom = math.max(MIN_MINIMAP_ZOOM, math.min(MAX_MINIMAP_ZOOM, minimapZoom + amount))
end

local function zoomMinimapIn()
    changeMinimapZoom(0.15)
end

local function zoomMinimapOut()
    changeMinimapZoom(-0.15)
end

local function collectMapData()
    if not isElement(localPlayer) then return nil end
    local x, y, z = getElementPosition(localPlayer)
    local dimension, interior = getElementDimension(localPlayer), getElementInterior(localPlayer)
    -- Never expose the custom minimap to guests; the server sets loggedIn=true only after successful authentication.
    local visible = getElementData(localPlayer, "loggedIn") == true
        and getElementData(localPlayer, "loginPanelActive") ~= true
        and getElementData(localPlayer, "toronto:loadingScreen") ~= true
        and not isPedDead(localPlayer)
    if type(isPlayerMapVisible) == "function" and isPlayerMapVisible() then visible = false end

    local payload = {
        visible = visible, x = x, y = y, z = z,
        rotation = getPlayerHeading(),
        zoom = minimapZoom,
        dimension = dimension, interior = interior, range = 650,
        blips = {}, areas = {}
    }
    if not visible then return payload end
    refreshMapObjects(dimension, interior)
    payload.blips, payload.areas = cachedBlips, cachedAreas
    return payload
end

local function pushMapData()
    if not browserReady or not isElement(mapBrowser) then return end
    local payload = collectMapData()
    if not payload then return end
    local encoded = encodePayload(payload)
    if not encoded then
        outputDebugString("[4L MiniMap] Failed to encode CEF map payload.", 2)
        return
    end
    executeBrowserJavascript(mapBrowser,
        "window.setMiniMapData && window.setMiniMapData(" .. encoded .. ");")
end

local function createMapBrowser()
    screenW, screenH = guiGetScreenSize()
    browserReady = false
    if isElement(mapBrowser) then destroyElement(mapBrowser) end
    mapBrowser = createBrowser(440, 250, true, true)
    if not mapBrowser then
        outputDebugString("[4L MiniMap] CEF browser creation failed.", 1)
        return false
    end

    addEventHandler("onClientBrowserCreated", mapBrowser, function()
        if source ~= mapBrowser then return end
        if not loadBrowserURL(mapBrowser, "http://mta/local/ui/index.html") then
            outputDebugString("[4L MiniMap] Failed to load ui/index.html.", 1)
        end
    end)
    addEventHandler("onClientBrowserDocumentReady", mapBrowser, function()
        if source ~= mapBrowser then return end
        browserReady = true
        pushMapData()
        outputDebugString("[4L MiniMap] CEF vector minimap is ready.", 3)
    end)
    addEventHandler("onClientBrowserLoadingFailed", mapBrowser, function(url, code, description)
        outputDebugString("[4L MiniMap] CEF load failed (" .. tostring(code) .. "): " ..
            tostring(description) .. " | " .. tostring(url), 1)
    end)
    return true
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    setPlayerHudComponentVisible("radar", false)
    -- Numpad + / - and the main keyboard + (= with Shift) / - keys.
    bindKey("num_add", "down", zoomMinimapIn)
    bindKey("=", "down", zoomMinimapIn)
    bindKey("num_sub", "down", zoomMinimapOut)
    bindKey("-", "down", zoomMinimapOut)
    createMapBrowser()
    if isTimer(updateTimer) then killTimer(updateTimer) end
    updateTimer = setTimer(pushMapData, MAP_UPDATE_MS, 0)
end)

addEventHandler("onClientRender", root, function()
    -- Native radar is disabled once when this resource starts; avoid writing
    -- the same HUD visibility state on every rendered frame.
    if getElementData(localPlayer, "loggedIn") == true
        and getElementData(localPlayer, "loginPanelActive") ~= true
        and getElementData(localPlayer, "toronto:loadingScreen") ~= true
        and not fullMapVisible and not f1PanelVisible and browserReady and isElement(mapBrowser) then
        local sw, sh = guiGetScreenSize()
        dxDrawImage(20, sh - 270, 440, 250, mapBrowser, 0, 0, 0, tocolor(255, 255, 255, 255), true)
    end
end)

addEventHandler("onClientScreenSizeChange", root, function()
    local sw, sh = guiGetScreenSize()
    if sw ~= screenW or sh ~= screenH then createMapBrowser() end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    unbindKey("num_add", "down", zoomMinimapIn)
    unbindKey("=", "down", zoomMinimapIn)
    unbindKey("num_sub", "down", zoomMinimapOut)
    unbindKey("-", "down", zoomMinimapOut)
    if isTimer(updateTimer) then killTimer(updateTimer) end
    if isElement(mapBrowser) then destroyElement(mapBrowser) end
    mapBrowser = nil
    browserReady = false
end)
