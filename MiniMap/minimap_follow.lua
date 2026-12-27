-- [4L] Follow Minimap
-- A north-up radar replacement is intentionally not used: the map follows the
-- player's heading, keeping the player marker centered like a top-down camera.

local SCREEN_W, SCREEN_H = guiGetScreenSize()

local MAP_FILE = "map.png"
local PLAYER_ICON = "images/2.png"

local MAP_WORLD_SIZE = 6000
local MAP_HALF_WORLD = MAP_WORLD_SIZE / 2

local RADAR_SIZE = 224
local RADAR_RANGE = 1120 -- visible world width/height in GTA units
local MAP_SCALE = RADAR_SIZE / RADAR_RANGE

local radarRT
local radarX, radarY
local lastScreenW, lastScreenH

local function createRadar()
    if isElement(radarRT) then
        destroyElement(radarRT)
    end

    radarRT = dxCreateRenderTarget(RADAR_SIZE, RADAR_SIZE, true)
    if not radarRT then
        outputDebugString("[4L MiniMap] Failed to create minimap render target.", 1)
        return false
    end

    SCREEN_W, SCREEN_H = guiGetScreenSize()
    lastScreenW, lastScreenH = SCREEN_W, SCREEN_H

    -- Keep it at the lower-left, just above the HUD clock.
    radarX = math.floor(SCREEN_W * 0.022)
    radarY = math.floor(SCREEN_H - RADAR_SIZE - math.max(48, SCREEN_H * 0.045))
    return true
end

local function rotatePoint(x, y, angle)
    local rad = math.rad(angle)
    local c, s = math.cos(rad), math.sin(rad)
    return x * c - y * s, x * s + y * c
end

local function getRadarPoint(worldX, worldY, playerX, playerY, angle)
    local dx = (worldX - playerX) * MAP_SCALE
    -- World Y grows south-to-north opposite to screen Y.
    local dy = -(worldY - playerY) * MAP_SCALE
    local rx, ry = rotatePoint(dx, dy, angle)
    return RADAR_SIZE / 2 + rx, RADAR_SIZE / 2 + ry
end

local function drawMapTexture(playerX, playerY, angle)
    -- map.png uses the same -3000..3000 world bounds as Radar.lua.
    -- Rotate the whole map around the player's position, not around the map
    -- image center, so the player remains exactly in the center of the radar.
    local imageSize = MAP_WORLD_SIZE * MAP_SCALE
    local imageCenterOffsetX = -playerX * MAP_SCALE
    local imageCenterOffsetY = playerY * MAP_SCALE
    local rotatedX, rotatedY = rotatePoint(imageCenterOffsetX, imageCenterOffsetY, angle)

    local imageCenterX = RADAR_SIZE / 2 + rotatedX
    local imageCenterY = RADAR_SIZE / 2 + rotatedY

    dxDrawImage(
        imageCenterX - imageSize / 2,
        imageCenterY - imageSize / 2,
        imageSize,
        imageSize,
        MAP_FILE,
        angle,
        0,
        0,
        tocolor(255, 255, 255, 235),
        false
    )
end

local function drawRadarBlips(playerX, playerY, angle)
    local myDimension = getElementDimension(localPlayer)
    local myInterior = getElementInterior(localPlayer)

    for _, blip in ipairs(getElementsByType("blip")) do
        if isElement(blip)
            and getElementDimension(blip) == myDimension
            and getElementInterior(blip) == myInterior
            and not getElementData(blip, "DoNotDrawOnMaximap") then

            local bx, by = getElementPosition(blip)
            local px, py = getRadarPoint(bx, by, playerX, playerY, angle)

            local icon = tonumber(getBlipIcon(blip)) or 0
            local size = icon ~= 0 and 17 or math.max(5, (tonumber(getBlipSize(blip)) or 2) * 3.2)
            local r, g, b, a = getBlipColor(blip)

            if icon ~= 0 then
                r, g, b = 255, 255, 255
            end

            local texture = "images/" .. tostring(icon) .. ".png"
            dxDrawImage(px - size / 2, py - size / 2, size, size, texture, 0, 0, 0,
                tocolor(r or 255, g or 255, b or 255, a or 255), false)
        end
    end
end

local function drawPlayerMarker()
    -- The map rotates with the player, so the marker itself stays pointing up.
    local markerSize = 23
    dxDrawImage(
        RADAR_SIZE / 2 - markerSize / 2,
        RADAR_SIZE / 2 - markerSize / 2,
        markerSize,
        markerSize,
        PLAYER_ICON,
        0,
        0,
        0,
        tocolor(255, 255, 255, 255),
        false
    )
end

local function renderFollowRadar()
    if not isElement(radarRT) then
        if not createRadar() then return end
    end

    local sw, sh = guiGetScreenSize()
    if sw ~= lastScreenW or sh ~= lastScreenH then
        if not createRadar() then return end
    end

    if isPlayerMapVisible and isPlayerMapVisible() then
        return -- F11 fullscreen map owns the screen while it is open.
    end

    if isChatBoxInputActive() or isConsoleActive() then
        -- Keep the minimap visible; this condition is intentionally not a hide.
    end

    local playerX, playerY = getElementPosition(localPlayer)
    local heading = getPedRotation(localPlayer) or 0
    local mapRotation = -heading

    dxSetRenderTarget(radarRT, true)
    dxSetBlendMode("blend")

    -- Subtle dark base behind map edges and missing map pixels.
    dxDrawRectangle(0, 0, RADAR_SIZE, RADAR_SIZE, tocolor(5, 15, 25, 238), false)

    drawMapTexture(playerX, playerY, mapRotation)
    drawRadarBlips(playerX, playerY, mapRotation)
    drawPlayerMarker()

    dxSetRenderTarget()
    dxSetBlendMode("blend")

    -- Shadow, glass backing, map and thin cyan frame to match the [4L] HUD.
    dxDrawRectangle(radarX - 5, radarY - 5, RADAR_SIZE + 10, RADAR_SIZE + 10,
        tocolor(0, 0, 0, 115), false)
    dxDrawRectangle(radarX - 3, radarY - 3, RADAR_SIZE + 6, RADAR_SIZE + 6,
        tocolor(7, 22, 34, 235), false)
    dxDrawImage(radarX, radarY, RADAR_SIZE, RADAR_SIZE, radarRT, 0, 0, 0,
        tocolor(255, 255, 255, 255), false)

    -- Two fine frame lines create the restrained cyan HUD edge.
    dxDrawRectangle(radarX - 3, radarY - 3, RADAR_SIZE + 6, 1, tocolor(115, 228, 255, 185), false)
    dxDrawRectangle(radarX - 3, radarY + RADAR_SIZE + 2, RADAR_SIZE + 6, 1, tocolor(39, 140, 183, 155), false)
    dxDrawRectangle(radarX - 3, radarY - 3, 1, RADAR_SIZE + 6, tocolor(115, 228, 255, 115), false)
    dxDrawRectangle(radarX + RADAR_SIZE + 2, radarY - 3, 1, RADAR_SIZE + 6, tocolor(115, 228, 255, 115), false)
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    createRadar()
end)

addEventHandler("onClientRestore", root, function()
    createRadar()
end)

addEventHandler("onClientRender", root, renderFollowRadar)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isElement(radarRT) then
        destroyElement(radarRT)
    end
end)
