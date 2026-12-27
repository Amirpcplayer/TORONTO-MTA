-- [4L]Hud - Stage 2 diagnostic client.
-- Cached player data is refreshed twice per second. Render only draws cached values.
-- No custom fonts, images, browser, player scans, or native HUD manipulation.

local screenW, screenH = guiGetScreenSize()
local state = {
    loggedIn = false,
    disabled = false,
    name = "",
    money = 0,
    ping = 0,
    health = 100,
    armor = 0
}

local function cleanName(value)
    return tostring(value or ""):gsub("#%x%x%x%x%x%x", "")
end

local function refreshHudState()
    if not isElement(localPlayer) then return end

    local logged = getElementData(localPlayer, "loggedIn")
    state.loggedIn = logged == true or logged == 1 or logged == "1" or logged == "true"

    local disabled = getElementData(localPlayer, "disAll")
    state.disabled = disabled == true or disabled == 1 or disabled == "1" or disabled == "true"

    state.name = cleanName(getPlayerName(localPlayer))
    state.money = tonumber(getPlayerMoney(localPlayer)) or 0
    state.ping = tonumber(getPlayerPing(localPlayer)) or 0
    state.health = math.max(0, math.min(100, tonumber(getElementHealth(localPlayer)) or 0))
    state.armor = math.max(0, math.min(100, tonumber(getPedArmor(localPlayer)) or 0))
end

local function drawBar(x, y, w, value, r, g, b)
    dxDrawRectangle(x, y, w, 6, tocolor(255, 255, 255, 35), true)
    if value > 0 then
        dxDrawRectangle(x, y, w * value / 100, 6, tocolor(r, g, b, 255), true)
    end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    screenW, screenH = guiGetScreenSize()
    refreshHudState()
    setTimer(refreshHudState, 500, 0)
    outputDebugString("[4L]Hud stage 2 loaded: cached basic player stats.", 3)
end)

addEventHandler("onClientRender", root, function()
    if not state.loggedIn or state.disabled then return end

    local x, y, w, h = screenW - 286, 22, 260, 154
    dxDrawRectangle(x, y, w, h, tocolor(7, 13, 20, 230), true)
    dxDrawRectangle(x, y, w, 2, tocolor(121, 201, 232, 230), true)

    dxDrawText("PLAYER STATUS", x + 13, y + 9, x + w - 13, y + 28,
        tocolor(184, 203, 214, 255), 1, "default-bold", "left", "center",
        false, false, true, false)
    dxDrawText(state.name, x + 13, y + 35, x + w - 13, y + 58,
        tocolor(237, 245, 250, 255), 1, "default-bold", "left", "center",
        true, false, true, false)

    dxDrawText("$" .. tostring(state.money), x + 13, y + 66, x + 125, y + 86,
        tocolor(121, 214, 165, 255), 1, "default-bold", "left", "center",
        false, false, true, false)
    dxDrawText("PING  " .. tostring(state.ping) .. " ms", x + 130, y + 66, x + w - 13, y + 86,
        tocolor(144, 200, 220, 255), 1, "default", "right", "center",
        false, false, true, false)

    dxDrawText("HEALTH  " .. tostring(math.floor(state.health + 0.5)) .. "%",
        x + 13, y + 94, x + w - 13, y + 108,
        tocolor(237, 245, 250, 255), 1, "default", "left", "center",
        false, false, true, false)
    drawBar(x + 13, y + 110, w - 26, state.health, 220, 91, 105)

    dxDrawText("ARMOR  " .. tostring(math.floor(state.armor + 0.5)) .. "%",
        x + 13, y + 121, x + w - 13, y + 135,
        tocolor(237, 245, 250, 255), 1, "default", "left", "center",
        false, false, true, false)
    drawBar(x + 13, y + 139, w - 26, state.armor, 83, 177, 211)
end)

addEventHandler("onClientScreenSizeChange", root, function()
    screenW, screenH = guiGetScreenSize()
end)
