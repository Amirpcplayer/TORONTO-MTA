-- [4L] Perspective Follow Minimap
-- Pseudo-3D angled radar: the player stays near the lower center while the
-- world rotates with the player's heading and narrows toward the horizon.

local SCREEN_W, SCREEN_H = guiGetScreenSize()
local MAP_FILE = "map.png"
local PLAYER_ICON = "images/2.png"
local SHADER_FILE = "minimap_perspective.fx"

local MAP_WORLD_SIZE = 6000
local RADAR_W, RADAR_H = 320, 190
local RADAR_RANGE = 1600
local MAP_SCALE = RADAR_W / RADAR_RANGE
local PLAYER_ANCHOR_X = RADAR_W * 0.5
local PLAYER_ANCHOR_Y = RADAR_H * 0.76

local radarRT, perspectiveShader
local radarX, radarY
local lastScreenW, lastScreenH

local function createRadar()
    if isElement(radarRT) then destroyElement(radarRT) end
    radarRT = dxCreateRenderTarget(RADAR_W, RADAR_H, true)
    if not radarRT then
        outputDebugString("[4L MiniMap] Failed to create perspective minimap render target.", 1)
        return false
    end

    if isElement(perspectiveShader) then destroyElement(perspectiveShader) end
    perspectiveShader = dxCreateShader(SHADER_FILE)
    if not perspectiveShader then
        outputDebugString("[4L MiniMap] Perspective shader could not be created; check shader support.", 2)
        return false
    end
    dxSetShaderValue(perspectiveShader, "gTexture", radarRT)

    SCREEN_W, SCREEN_H = guiGetScreenSize()
    lastScreenW, lastScreenH = SCREEN_W, SCREEN_H
    local scale = math.min(1.15, SCREEN_W / 1600, SCREEN_H / 900)
    local drawW, drawH = RADAR_W * scale, RADAR_H * scale
    radarX = math.floor(SCREEN_W * 0.022)
    radarY = math.floor(SCREEN_H - drawH - math.max(54, SCREEN_H * 0.055))
    return true
end

local function rotatePoint(x, y, angle)
    local rad = math.rad(angle)
    local c, s = math.cos(rad), math.sin(rad)
    return x * c - y * s, x * s + y * c
end

local function getRadarPoint(worldX, worldY, playerX, playerY, angle)
    local dx = (worldX - playerX) * MAP_SCALE
    local dy = -(worldY - playerY) * MAP_SCALE
    local rx, ry = rotatePoint(dx, dy, angle)
    return PLAYER_ANCHOR_X + rx, PLAYER_ANCHOR_Y + ry
end

local function drawMapTexture(playerX, playerY, angle)
    local imageSize = MAP_WORLD_SIZE * MAP_SCALE
    local offsetX, offsetY = rotatePoint(-playerX * MAP_SCALE, playerY * MAP_SCALE, angle)
    local centerX = PLAYER_ANCHOR_X + offsetX
    local centerY = PLAYER_ANCHOR_Y + offsetY

    dxDrawImage(centerX - imageSize / 2, centerY - imageSize / 2,
        imageSize, imageSize, MAP_FILE, angle, 0, 0,
        tocolor(225, 238, 245, 245), false)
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
            if px > -24 and px < RADAR_W + 24 and py > -24 and py < RADAR_H + 24 then
                local icon = tonumber(getBlipIcon(blip)) or 0
                local size = icon ~= 0 and 17 or math.max(5, (tonumber(getBlipSize(blip)) or 2) * 3.2)
                local r, g, b, a = getBlipColor(blip)
                if icon ~= 0 then r, g, b = 255, 255, 255 end
                dxDrawImage(px - size / 2, py - size / 2, size, size,
                    "images/" .. tostring(icon) .. ".png", 0, 0, 0,
                    tocolor(r or 255, g or 255, b or 255, a or 255), false)
            end
        end
    end
end

local function drawPlayerMarker(x, y, w, h)
    local scale = w / RADAR_W
    local markerSize = math.max(19, 22 * scale)
    dxDrawImage(x + w * 0.5 - markerSize * 0.5,
        y + h * PLAYER_ANCHOR_Y / RADAR_H - markerSize * 0.5,
        markerSize, markerSize, PLAYER_ICON, 0, 0, 0,
        tocolor(255, 255, 255, 255), false)
end

local function renderFollowRadar()
    if not isElement(radarRT) or not isElement(perspectiveShader) then
        if not createRadar() then return end
    end

    local sw, sh = guiGetScreenSize()
    if sw ~= lastScreenW or sh ~= lastScreenH then
        if not createRadar() then return end
    end
    if isPlayerMapVisible and isPlayerMapVisible() then return end
    if not isElement(localPlayer) or isPedDead(localPlayer) then return end

    local playerX, playerY = getElementPosition(localPlayer)
    local mapRotation = getPedRotation(localPlayer) or 0

    dxSetRenderTarget(radarRT, true)
    dxSetBlendMode("blend")
    dxDrawRectangle(0, 0, RADAR_W, RADAR_H, tocolor(4, 13, 22, 248), false)
    drawMapTexture(playerX, playerY, mapRotation)
    drawRadarBlips(playerX, playerY, mapRotation)
    dxSetRenderTarget()
    dxSetBlendMode("blend")

    local scale = math.min(1.15, sw / 1600, sh / 900)
    local drawW, drawH = RADAR_W * scale, RADAR_H * scale
    local frame = math.max(2, 2.5 * scale)

    dxDrawRectangle(radarX - 7 * scale, radarY - 7 * scale,
        drawW + 14 * scale, drawH + 14 * scale, tocolor(0, 0, 0, 125), false)
    dxDrawRectangle(radarX - 4 * scale, radarY - 4 * scale,
        drawW + 8 * scale, drawH + 8 * scale, tocolor(5, 18, 29, 238), false)
    dxDrawImage(radarX, radarY, drawW, drawH, perspectiveShader, 0, 0, 0,
        tocolor(255, 255, 255, 255), false)

    drawPlayerMarker(radarX, radarY, drawW, drawH)

    dxDrawRectangle(radarX - 4 * scale, radarY - 4 * scale,
        drawW + 8 * scale, frame, tocolor(115, 228, 255, 195), false)
    dxDrawRectangle(radarX - 4 * scale, radarY + drawH + 4 * scale - frame,
        drawW + 8 * scale, frame, tocolor(39, 140, 183, 175), false)
    dxDrawRectangle(radarX - 4 * scale, radarY - 4 * scale,
        frame, drawH + 8 * scale, tocolor(115, 228, 255, 130), false)
    dxDrawRectangle(radarX + drawW + 4 * scale - frame, radarY - 4 * scale,
        frame, drawH + 8 * scale, tocolor(115, 228, 255, 130), false)
end

addEventHandler("onClientResourceStart", resourceRoot, createRadar)
addEventHandler("onClientRestore", root, createRadar)
addEventHandler("onClientRender", root, renderFollowRadar)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isElement(radarRT) then destroyElement(radarRT) end
    if isElement(perspectiveShader) then destroyElement(perspectiveShader) end
end)
