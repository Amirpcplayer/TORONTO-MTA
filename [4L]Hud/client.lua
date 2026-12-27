-- [4L]Hud - Native DX implementation.
-- The HUD is drawn directly by MTA's DX renderer; it does not depend on CEF,
-- browser textures, GUI focus, or a JavaScript bridge.

local sx, sy = guiGetScreenSize()
local shopPanelOpen = false
local nativeVisibility = {}
local fontSmall, fontNormal, fontLarge
local lastStateLog = ""

local nativeComponents = {
    "ammo", "armour", "clock", "health", "money", "weapon",
    "wanted", "area_name", "vehicle_name", "breath", "radio"
}

local weaponNames = {
    [0]="Unarmed",[1]="Brass Knuckles",[2]="Golf Club",[3]="Nightstick",
    [4]="Knife",[5]="Baseball Bat",[6]="Shovel",[7]="Pool Cue",
    [8]="Katana",[9]="Chainsaw",[22]="Pistol",[23]="Silenced Pistol",
    [24]="Desert Eagle",[25]="Shotgun",[26]="Sawn-off Shotgun",
    [27]="Combat Shotgun",[28]="Uzi",[29]="MP5",[30]="AK-47",
    [31]="M4",[32]="Tec-9",[33]="Rifle",[34]="Sniper Rifle",
    [35]="Rocket Launcher",[36]="Heat-Seeking RPG",[37]="Flamethrower",
    [38]="Minigun",[39]="Satchel Charge",[40]="Detonator",
    [41]="Spray Can",[42]="Fire Extinguisher",[43]="Camera",
    [44]="Night Vision",[45]="Thermal Goggles",[46]="Parachute"
}

local function truthy(value)
    return value == true or value == 1 or value == "1" or value == "true"
end

local function cleanName(value)
    return tostring(value or ""):gsub("#%x%x%x%x%x%x", "")
end

local function formatMoney(value)
    local s = tostring(math.floor(tonumber(value) or 0))
    local sign = ""
    if s:sub(1, 1) == "-" then
        sign, s = "-", s:sub(2)
    end
    local out = s
    while #out > 3 do
        out = out:sub(1, #out - 3) .. "," .. out:sub(#out - 2)
    end
    return sign .. out
end

local function getHudState()
    if not isElement(localPlayer) then
        return false, false, false
    end
    return truthy(getElementData(localPlayer, "loggedIn")),
        truthy(getElementData(localPlayer, "disAll")),
        shopPanelOpen
end

local function setNativeHudHidden()
    for _, component in ipairs(nativeComponents) do
        setPlayerHudComponentVisible(component, false)
    end
end

local function drawPanel(x, y, w, h)
    dxDrawRectangle(x, y, w, h, tocolor(7, 13, 20, 238), true)
    dxDrawRectangle(x, y, w, 2, tocolor(121, 201, 232, 220), true)
    dxDrawRectangle(x, y + 36, w, 1, tocolor(255, 255, 255, 22), true)
end

local function drawBar(x, y, w, value, color)
    value = math.max(0, math.min(100, tonumber(value) or 0))
    dxDrawRectangle(x, y, w, 6, tocolor(255, 255, 255, 24), true)
    if value > 0 then
        dxDrawRectangle(x, y, w * value / 100, 6, color, true)
    end
end

local function drawHud()
    local logged, disabled, shopOpen = getHudState()
    if not logged or disabled or shopOpen then return end

    local scale = math.max(0.82, math.min(1.15, sx / 1366))
    local w, h = 300 * scale, 188 * scale
    local x, y = sx - w - 28 * scale, 22 * scale
    local pad = 15 * scale

    local nameHidden = truthy(getElementData(localPlayer, "ICA:hidden"))
    local playerName = nameHidden
        and cleanName(getElementData(localPlayer, "ICA:Tag") or "ICA - ?????")
        or cleanName(getPlayerName(localPlayer))
    local playerID = getElementData(localPlayer, "ID")
    local money = getPlayerMoney(localPlayer) or 0
    local ping = getPlayerPing(localPlayer) or 0
    local health = math.max(0, math.min(100, getElementHealth(localPlayer) or 0))
    local armor = math.max(0, math.min(100, getPedArmor(localPlayer) or 0))
    local weapon = getPedWeapon(localPlayer) or 0
    local clip = getPedAmmoInClip(localPlayer) or 0
    local total = getPedTotalAmmo(localPlayer) or 0
    local wanted = math.max(0, math.min(6, getPlayerWantedLevel(localPlayer) or 0))
    local now = getRealTime()
    local white = tocolor(237, 245, 250, 255)
    local muted = tocolor(132, 152, 167, 255)

    drawPanel(x, y, w, h)
    dxDrawText("PLAYER STATUS", x + pad, y + 8 * scale, x + w - pad, y + 25 * scale,
        tocolor(184, 203, 214, 255), 8.5 * scale, fontSmall, "left", "center", false, false, true, true)
    dxDrawText("● LIVE", x + w - 58 * scale, y + 8 * scale, x + w - pad, y + 25 * scale,
        tocolor(99, 213, 160, 255), 8 * scale, fontSmall, "right", "center", false, false, true, true)

    local nameWidth = nameHidden and (w - pad * 2) or (w - pad * 2 - 58 * scale)
    dxDrawText(playerName, x + pad, y + 45 * scale, x + pad + nameWidth, y + 67 * scale,
        white, 13 * scale, fontLarge, "left", "center", true, false, true, true)
    if not nameHidden then
        dxDrawText("ID " .. tostring(playerID or "-"), x + w - 70 * scale, y + 47 * scale,
            x + w - pad, y + 66 * scale, tocolor(144, 200, 220, 255),
            9 * scale, fontNormal, "right", "center", false, false, true, true)
    end

    dxDrawText("CASH", x + pad, y + 76 * scale, x + w / 2, y + 88 * scale,
        muted, 7.5 * scale, fontSmall, "left", "center", false, false, true, true)
    dxDrawText("$" .. formatMoney(money), x + pad, y + 88 * scale, x + w / 2, y + 106 * scale,
        tocolor(121, 214, 165, 255), 12 * scale, fontNormal, "left", "center", false, false, true, true)

    local pingColor = ping >= 175 and tocolor(240, 120, 120, 255)
        or (ping >= 70 and tocolor(239, 179, 108, 255) or tocolor(121, 214, 165, 255))
    dxDrawText("PING", x + w / 2, y + 76 * scale, x + w - pad, y + 88 * scale,
        muted, 7.5 * scale, fontSmall, "right", "center", false, false, true, true)
    dxDrawText(tostring(ping) .. " ms", x + w / 2, y + 88 * scale, x + w - pad, y + 106 * scale,
        pingColor, 11 * scale, fontNormal, "right", "center", false, false, true, true)

    dxDrawText("HEALTH", x + pad, y + 116 * scale, x + w / 2 - 5 * scale, y + 128 * scale,
        muted, 7.5 * scale, fontSmall, "left", "center", false, false, true, true)
    dxDrawText(tostring(math.floor(health + 0.5)) .. "%", x + w / 2 - 38 * scale, y + 116 * scale,
        x + w / 2 - 5 * scale, y + 128 * scale, white, 8 * scale, fontNormal, "right", "center", false, false, true, true)
    drawBar(x + pad, y + 132 * scale, w / 2 - pad - 5 * scale, health, tocolor(220, 91, 105, 255))

    dxDrawText("ARMOR", x + w / 2 + 5 * scale, y + 116 * scale, x + w - pad, y + 128 * scale,
        muted, 7.5 * scale, fontSmall, "left", "center", false, false, true, true)
    dxDrawText(tostring(math.floor(armor + 0.5)) .. "%", x + w - 45 * scale, y + 116 * scale,
        x + w - pad, y + 128 * scale, white, 8 * scale, fontNormal, "right", "center", false, false, true, true)
    drawBar(x + w / 2 + 5 * scale, y + 132 * scale, w / 2 - pad - 5 * scale, armor, tocolor(83, 177, 211, 255))

    local bottomY = y + 148 * scale
    if weapon > 0 then
        local imagePath = "Weapons/" .. tostring(weapon) .. ".png"
        if fileExists(imagePath) then
            dxDrawImage(x + pad, bottomY, 38 * scale, 27 * scale, imagePath, 0, 0, 0, white, true)
        end
        dxDrawText(weaponNames[weapon] or ("Weapon " .. tostring(weapon)),
            x + 58 * scale, bottomY, x + w - pad - 62 * scale, bottomY + 27 * scale,
            white, 8.5 * scale, fontNormal, "left", "center", true, false, true, true)
        dxDrawText(tostring(clip) .. " / " .. tostring(math.max(0, total - clip)),
            x + w - 65 * scale, bottomY, x + w - pad, bottomY + 27 * scale,
            tocolor(201, 222, 233, 255), 9 * scale, fontNormal, "right", "center", false, false, true, true)
    else
        dxDrawText("UNARMED", x + pad, bottomY, x + w - pad, bottomY + 27 * scale,
            muted, 8 * scale, fontSmall, "left", "center", false, false, true, true)
    end

    if wanted > 0 then
        local stars = string.rep("★ ", wanted)
        dxDrawText("WANTED  " .. stars, x + pad, y + h + 5 * scale, x + w - pad, y + h + 22 * scale,
            tocolor(240, 198, 111, 255), 9 * scale, fontNormal, "right", "center", false, false, true, true)
    end

    local clockW, clockH = 138 * scale, 31 * scale
    local clockX, clockY = 22 * scale, sy - clockH - 22 * scale
    dxDrawRectangle(clockX, clockY, clockW, clockH, tocolor(7, 13, 20, 230), true)
    dxDrawRectangle(clockX, clockY, 2 * scale, clockH, tocolor(121, 201, 232, 220), true)
    dxDrawText(string.format("%02d:%02d", now.hour, now.minute),
        clockX + 12 * scale, clockY, clockX + 65 * scale, clockY + clockH,
        white, 12 * scale, fontLarge, "left", "center", false, false, true, true)
    dxDrawText("SERVER TIME", clockX + 70 * scale, clockY, clockX + clockW - 8 * scale, clockY + clockH,
        muted, 6.5 * scale, fontSmall, "right", "center", false, false, true, true)
end

local function drawHiddenICATags()
    if not isElement(localPlayer) then return end
    local lx, ly, lz = getElementPosition(localPlayer)
    for _, target in ipairs(getElementsByType("player")) do
        if target ~= localPlayer and isElementStreamedIn(target)
            and truthy(getElementData(target, "ICA:hidden")) then
            local tag = cleanName(getElementData(target, "ICA:Tag") or "ICA - ?????")
            local tx, ty, tz = getElementPosition(target)
            local distance = getDistanceBetweenPoints3D(lx, ly, lz, tx, ty, tz)
            if distance <= 35 then
                local bx, by, bz = getPedBonePosition(target, 8)
                local px, py = getScreenFromWorldPosition(bx, by, bz + 0.35, 0.06)
                if px and py then
                    local scale = math.max(0.75, 1.15 - distance / 45)
                    local alpha = math.max(90, 255 - distance * 4)
                    dxDrawText(tag, px + 1, py + 1, px + 1, py + 1,
                        tocolor(0, 0, 0, alpha), scale, "default-bold", "center", "bottom", false, false, false, true)
                    dxDrawText(tag, px, py, px, py,
                        tocolor(255, 255, 255, alpha), scale, "default-bold", "center", "bottom", false, false, false, true)
                end
            end
        end
    end
end

-- Keep the render handler lightweight: never scan every player or change
-- native HUD visibility from inside the per-frame render callback.
addEventHandler("onClientRender", root, function()
    drawHud()
end)

addEvent("maket:panelState", true)
addEventHandler("maket:panelState", root, function(state)
    shopPanelOpen = state == true
end)

addEventHandler("onClientElementDataChange", localPlayer, function(dataName)
    if dataName == "disAll" or dataName == "loggedIn" or dataName == "ICA:hidden"
        or dataName == "ICA:Tag" or dataName == "ID" then
        local logged, disabled, shopOpen = getHudState()
        local state = "loggedIn=" .. tostring(logged)
            .. " disAll=" .. tostring(disabled) .. " shopPanel=" .. tostring(shopOpen)
        if state ~= lastStateLog then
            lastStateLog = state
            outputDebugString("[4L]Hud state changed: " .. state, 3)
        end
    end
end)

addCommandHandler("huddebug", function()
    local logged, disabled, shopOpen = getHudState()
    outputChatBox("#79c9e8[4L HUD] #ffffffloggedIn=" .. tostring(logged)
        .. " | disAll=" .. tostring(disabled)
        .. " | MaketShop=" .. tostring(shopOpen)
        .. " | resource=" .. tostring(getResourceState(getThisResource())),
        255, 255, 255, true)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    sx, sy = guiGetScreenSize()
    for _, component in ipairs(nativeComponents) do
        nativeVisibility[component] = isPlayerHudComponentVisible(component)
    end

    fontSmall = dxCreateFont("Files/Font4.ttf", 9, false, "antialiased") or "default"
    fontNormal = dxCreateFont("Files/Font4.ttf", 10, false, "antialiased") or "default"
    fontLarge = dxCreateFont("Files/Font4.ttf", 13, false, "antialiased") or "default"

    setNativeHudHidden()
    local logged, disabled, shopOpen = getHudState()
    outputDebugString("[4L]Hud started (DX mode). loggedIn=" .. tostring(logged)
        .. " disAll=" .. tostring(disabled) .. " shopPanel=" .. tostring(shopOpen), 3)
end)

addEventHandler("onClientScreenSizeChange", root, function()
    sx, sy = guiGetScreenSize()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    for component, wasVisible in pairs(nativeVisibility) do
        setPlayerHudComponentVisible(component, wasVisible)
    end
    if isElement(fontSmall) then destroyElement(fontSmall) end
    if isElement(fontNormal) then destroyElement(fontNormal) end
    if isElement(fontLarge) then destroyElement(fontLarge) end
end)

addEvent("hud:statClick", true)
addEventHandler("hud:statClick", root, function(stat)
    if stat == "health" then
        local hp = math.floor((getElementHealth(localPlayer) or 0) + 0.5)
        outputChatBox("#00ff00(Hud-System): #ffffffHealth Shoma #cd0000" .. hp .. " #ffffffAst.", 255, 255, 255, true)
    elseif stat == "armor" then
        local armor = math.floor((getPedArmor(localPlayer) or 0) + 0.5)
        outputChatBox("#00ff00(Hud-System): #ffffffArmor Shoma #00d7d7" .. armor .. " #ffffffAst.", 255, 255, 255, true)
    end
end)
