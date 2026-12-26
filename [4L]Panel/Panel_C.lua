-- [4L]Panel - F1 modern redesign
-- Keeps the existing server events and purchases; only the presentation/layout is replaced.

local sx, sy = guiGetScreenSize()
local panel = { x = sx * 0.08, y = sy * 0.07, w = sx * 0.84, h = sy * 0.86 }
local opened, page = false, "shop"
local statsData = {}
local avatarTextures = {}
local nameDialogOpen, nameEdit = false, nil
local nameDialog = { x = (sx - 440) / 2, y = (sy - 190) / 2, w = 440, h = 190 }
local profileFont = dxCreateFont("Fonts/Bold.otf", math.max(10, math.floor(sy * 0.015)), false, "antialiased") or "default-bold"
local smallFont = dxCreateFont("Fonts/Bold.otf", math.max(9, math.floor(sy * 0.011)), false, "antialiased") or "default"

local colors = {
    shadow = tocolor(0, 0, 0, 185),
    panel = tocolor(13, 19, 30, 248),
    panel2 = tocolor(20, 29, 44, 245),
    panel3 = tocolor(26, 38, 56, 245),
    line = tocolor(55, 75, 99, 210),
    accent = tocolor(48, 177, 235, 255),
    accentSoft = tocolor(48, 177, 235, 35),
    white = tocolor(240, 246, 255, 255),
    muted = tocolor(143, 160, 181, 255),
    green = tocolor(76, 205, 143, 255)
}

local function rect(x, y, w, h, color)
    dxDrawRectangle(x, y, w, h, color, true)
end

local function text(value, x, y, w, h, color, scale, align, font)
    dxDrawText(tostring(value or ""), x, y, x + w, y + h, color or colors.white,
        scale or 1, font or smallFont, align or "left", "center", true, false, true, true)
end

local function inside(mx, my, x, y, w, h)
    return mx >= x and mx <= x + w and my >= y and my <= y + h
end

local function layout()
    return {
        x = panel.x, y = panel.y, w = panel.w, h = panel.h,
        headerH = panel.h * 0.13,
        profileX = panel.x + panel.w * 0.025,
        profileY = panel.y + panel.h * 0.17,
        profileW = panel.w * 0.225,
        bodyY = panel.y + panel.h * 0.17,
        bodyH = panel.h * 0.78,
        statsX = panel.x + panel.w * 0.27,
        statsW = panel.w * 0.355,
        actionX = panel.x + panel.w * 0.645,
        actionW = panel.w * 0.33
    }
end

local function getAvatarTexture()
    local model = tonumber(getElementModel(localPlayer)) or 0
    if isElement(avatarTextures[model]) then return avatarTextures[model] end
    local path = ":ID/Files/Avatars/" .. model .. ".png"
    if not fileExists(path) then path = ":ID/Files/Avatars/None.png" end
    if fileExists(path) then
        local texture = dxCreateTexture(path, "argb", true, "clamp")
        if texture then
            avatarTextures[model] = texture
            return texture
        end
        outputDebugString("[F1] Avatar texture load failed: " .. path, 2)
    else
        outputDebugString("[F1] ID avatar missing: " .. path, 2)
    end
    return false
end

local stats = {
    { "MONEY", "Money" }, { "BANK", "Bank-Money" },
    { "GOLD", "Gold" }, { "MEMBERSHIP", "Member-ShipDays" },
    { "FACTION / FAMILY", "Fac/Fam" }, { "SPAWN", "Spawn" },
    { "RESPECT", "Respect" }, { "LEVEL", "Lvl" },
    { "PHONE", "Phone-Number" }, { "CAR SLOTS", "Car-Slot" },
    { "WARNS", "Warns" }, { "FACTION PUNISH", "FP" }
}

local shopItems = {
    { id="CarSlot", label="EXTRA CAR SLOT", sub="Increase your vehicle capacity" },
    { id="ChangeName", label="CHANGE NAME", sub="Choose a new character name" },
    { id="VIP30", label="VIP MEMBERSHIP", sub="Activate 30 days VIP" },
    { id="ColorName", label="NAME COLOR", sub="Customize your nickname color" },
    { id="ClearFP", label="CLEAR FP", sub="Remove up to 30 faction points" },
    { id="SpeakerMonth", label="SPEAKER 30D", sub="Monthly speaker subscription" },
    { id="SpeakerYear", label="SPEAKER YEAR", sub="Yearly speaker subscription" }
}
local spawnItems = {
    { id="Civilian", label="CIVILIAN", sub="Spawn at civilian location" },
    { id="Faction", label="FACTION", sub="Spawn at faction location" },
    { id="House", label="HOUSE", sub="Spawn at your house" }
}

local function drawButton(x, y, w, h, title, subtitle, hovered, accent)
    rect(x, y, w, h, hovered and colors.panel3 or colors.panel2)
    rect(x, y, 3, h, accent and colors.accent or colors.line)
    if hovered then rect(x + 3, y, w - 3, h, colors.accentSoft) end
    text(title, x + 13, y + 3, w - 22, h * 0.48, colors.white, 1, "left", profileFont)
    text(subtitle, x + 13, y + h * 0.48, w - 22, h * 0.40, colors.muted, 0.92, "left", smallFont)
end

local function renderPanel()
    if not opened then return end
    local L = layout()
    local cx, cy = nil, nil
    if isCursorShowing() then
        local rx, ry = getCursorPosition()
        if rx then cx, cy = rx * sx, ry * sy end
    end

    rect(L.x + 7, L.y + 9, L.w, L.h, colors.shadow)
    rect(L.x, L.y, L.w, L.h, colors.panel)
    rect(L.x, L.y, L.w, 4, colors.accent)
    rect(L.x, L.y + L.headerH, L.w, 1, colors.line)

    text("4L  /  CHARACTER PANEL", L.x + L.w * 0.027, L.y + 8, L.w * 0.55, L.headerH - 12, colors.white, 1.25, "left", profileFont)
    text(page == "shop" and "PREMIUM STORE" or "SPAWN SETTINGS",
        L.x + L.w * 0.60, L.y + 8, L.w * 0.20, L.headerH - 12, colors.accent, 0.95, "right", smallFont)

    local navW, navH = L.w * 0.105, L.headerH * 0.55
    local navY = L.y + (L.headerH - navH) / 2
    local shopX = L.x + L.w * 0.785
    local spawnX = shopX + navW + 8
    drawButton(shopX, navY, navW, navH, "STORE", "", page == "shop", page == "shop")
    drawButton(spawnX, navY, navW, navH, "SPAWN", "", page == "settings", page == "settings")

    -- Character card: the portrait is loaded from the existing ID resource.
    local px, py, pw, ph = L.profileX, L.profileY, L.profileW, L.bodyH
    rect(px, py, pw, ph, colors.panel2)
    rect(px, py, pw, 3, colors.accent)
    text("YOUR CHARACTER", px + 12, py + 8, pw - 24, 28, colors.muted, 0.9, "left", smallFont)
    local avatar = getAvatarTexture()
    local avatarX, avatarY = px + pw * 0.12, py + ph * 0.13
    local avatarW, avatarH = pw * 0.76, ph * 0.48
    rect(avatarX - 4, avatarY - 4, avatarW + 8, avatarH + 8, colors.panel3)
    if avatar then
        dxDrawImage(avatarX, avatarY, avatarW, avatarH, avatar, 0, 0, 0, tocolor(255,255,255,255), true)
    else
        text("AVATAR", avatarX, avatarY, avatarW, avatarH, colors.muted, 1, "center", profileFont)
    end
    local playerName = getPlayerName(localPlayer):gsub("#%x%x%x%x%x%x", "")
    text(playerName, px + 10, avatarY + avatarH + 12, pw - 20, 30, colors.white, 1.05, "center", profileFont)
    text("MODEL  " .. tostring(getElementModel(localPlayer)), px + 10, avatarY + avatarH + 42, pw - 20, 22, colors.muted, 0.9, "center", smallFont)
    rect(px + 12, py + ph - 54, pw - 24, 1, colors.line)
    text("ACCOUNT STATUS", px + 12, py + ph - 48, pw - 24, 18, colors.muted, 0.82, "left", smallFont)
    text(getElementData(localPlayer, "loggedIn") and "ONLINE  /  VERIFIED" or "NOT LOGGED IN",
        px + 12, py + ph - 28, pw - 24, 20, getElementData(localPlayer, "loggedIn") and colors.green or colors.muted, 0.86, "left", smallFont)

    -- Character statistics, arranged in a compact two-column grid.
    local sx0, sy0, sw = L.statsX, L.bodyY, L.statsW
    rect(sx0, sy0, sw, L.bodyH, colors.panel2)
    rect(sx0, sy0, sw, 3, colors.line)
    text("CHARACTER OVERVIEW", sx0 + 13, sy0 + 8, sw - 26, 27, colors.white, 0.95, "left", profileFont)
    local gridTop = sy0 + 45
    local gapX, gapY = 9, 8
    local cellW = (sw - 26 - gapX) / 2
    local cellH = (L.bodyH - 65 - gapY * 5) / 6
    for i, item in ipairs(stats) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local bx = sx0 + 13 + col * (cellW + gapX)
        local by = gridTop + row * (cellH + gapY)
        rect(bx, by, cellW, cellH, colors.panel3)
        text(item[1], bx + 9, by + 3, cellW - 18, cellH * 0.42, colors.muted, 0.78, "left", smallFont)
        text(statsData[item[2]] or "-", bx + 9, by + cellH * 0.40, cellW - 18, cellH * 0.48, colors.white, 0.93, "left", profileFont)
    end

    -- Store / spawn actions.
    local ax, ay, aw = L.actionX, L.bodyY, L.actionW
    rect(ax, ay, aw, L.bodyH, colors.panel2)
    rect(ax, ay, aw, 3, colors.accent)
    text(page == "shop" and "AVAILABLE SERVICES" or "CHOOSE YOUR SPAWN",
        ax + 13, ay + 8, aw - 26, 27, colors.white, 0.95, "left", profileFont)
    local items = page == "shop" and shopItems or spawnItems
    local itemGap = 9
    local startY = ay + 45
    local buttonH = (L.bodyH - 58 - itemGap * (#items - 1)) / #items
    for i, item in ipairs(items) do
        local by = startY + (i - 1) * (buttonH + itemGap)
        local hovered = cx and inside(cx, cy, ax + 11, by, aw - 22, buttonH)
        drawButton(ax + 11, by, aw - 22, buttonH, item.label, item.sub, hovered, hovered)
    end

    text("F1  CLOSE", L.x + 14, L.y + L.h - 23, 100, 16, colors.muted, 0.78, "left", smallFont)
    text("4L ROLEPLAY", L.x + L.w - 150, L.y + L.h - 23, 136, 16, colors.muted, 0.78, "right", smallFont)
end
addEventHandler("onClientRender", root, renderPanel)

local function drawNameDialog()
    if not nameDialogOpen then return end
    local x, y, w, h = nameDialog.x, nameDialog.y, nameDialog.w, nameDialog.h
    rect(x + 5, y + 7, w, h, colors.shadow)
    rect(x, y, w, h, colors.panel)
    rect(x, y, w, 4, colors.accent)
    text("CHANGE CHARACTER NAME", x + 20, y + 15, w - 40, 35, colors.white, 1.05, "left", profileFont)
    text("Enter a unique name between 3 and 22 characters.", x + 20, y + 48, w - 40, 25, colors.muted, 0.9, "left", smallFont)
    rect(x + 18, y + 82, w - 36, 39, colors.panel3)
    rect(x + 18, y + 82, w - 36, 1, colors.line)
    text("APPLY", x + 18, y + 132, 112, 38, colors.accent, 0.95, "center", profileFont)
    text("CHECK NAME", x + 145, y + 132, 130, 38, colors.white, 0.9, "center", profileFont)
    text("CLOSE", x + 305, y + 132, 112, 38, colors.muted, 0.9, "center", profileFont)
end
addEventHandler("onClientRender", root, drawNameDialog)

addEvent("SendDataToClientForStats", true)
addEventHandler("SendDataToClientForStats", root, function(data)
    if type(data) == "table" then statsData = data end
end)

local allowedChars = {}
for c in ("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789#@.-_"):gmatch(".") do allowedChars[c] = true end
local function validName(name)
    if type(name) ~= "string" or #name < 3 or #name > 22 then return false end
    for c in name:gmatch(".") do if not allowedChars[c] then return false end end
    return true
end

local function closeNameDialog()
    nameDialogOpen = false
    if isElement(nameEdit) then destroyElement(nameEdit) end
    nameEdit = nil
    showCursor(opened)
    guiSetInputMode("allow_binds")
end

addEvent("CloseNameDialog", true)
addEventHandler("CloseNameDialog", root, closeNameDialog)

local function closeF1ForExternalPanel()
    opened = false
    setElementData(localPlayer, "disAll", false)
    showChat(true)
    setPlayerHudComponentVisible("radar", true)
    showCursor(false)
end

local function openNameDialog()
    closeF1ForExternalPanel()
    closeNameDialog()
    nameDialogOpen = true
    showCursor(true)
    nameEdit = guiCreateEdit(nameDialog.x + 20, nameDialog.y + 85, nameDialog.w - 40, 34, "", false)
    guiEditSetMaxLength(nameEdit, 22)
    guiBringToFront(nameEdit)
    guiSetInputMode("no_binds_when_editing")
end

local function chooseShop(id)
    if id == "CarSlot" then
        triggerServerEvent("CarSlot", localPlayer)
    elseif id == "ChangeName" then
        openNameDialog()
    elseif id == "VIP30" then
        triggerServerEvent("VIP30", localPlayer)
    elseif id == "ColorName" then
        closeF1ForExternalPanel()
        triggerServerEvent("ColorName", localPlayer)
        if exports["[4L]Cpicker2"] then exports["[4L]Cpicker2"]:openPicker(localPlayer, "#ffffff", "Change Color Name") end
    elseif id == "ClearFP" then
        triggerServerEvent("ClearFP", localPlayer)
    elseif id == "SpeakerMonth" then
        triggerServerEvent("SpeakerMonth", localPlayer)
    elseif id == "SpeakerYear" then
        triggerServerEvent("SpeakerYear", localPlayer)
    end
end

local function openF1()
    opened = true
    page = "shop"
    showCursor(true)
    triggerServerEvent("requestDataFromServer", localPlayer)
    setElementData(localPlayer, "disAll", true)
    showChat(false)
    setPlayerHudComponentVisible("radar", false)
end

local function closeF1()
    opened = false
    showCursor(false)
    setElementData(localPlayer, "disAll", false)
    showChat(true)
    setPlayerHudComponentVisible("radar", true)
end

local function toggleF1()
    if opened then closeF1() else openF1() end
end

addEventHandler("onClientClick", root, function(button, state, mx, my)
    if button ~= "left" or state ~= "down" then return end
    if nameDialogOpen then
        local x, y = nameDialog.x, nameDialog.y
        if inside(mx, my, x + 18, y + 128, 112, 42) then
            local value = guiGetText(nameEdit)
            if validName(value) then triggerServerEvent("RequestChangeName", localPlayer, value)
            else exports["[4L]Notification"]:addNotification("* Name is invalid! *", "error") end
        elseif inside(mx, my, x + 140, y + 128, 135, 42) then
            local value = guiGetText(nameEdit)
            if validName(value) then triggerServerEvent("RequestCheckName", localPlayer, value)
            else exports["[4L]Notification"]:addNotification("* Name is invalid! *", "error") end
        elseif inside(mx, my, x + 300, y + 128, 120, 42) then
            closeNameDialog()
        end
        return
    end
    if not opened then return end

    local L = layout()
    local navW, navH = L.w * 0.105, L.headerH * 0.55
    local navY = L.y + (L.headerH - navH) / 2
    local shopX = L.x + L.w * 0.785
    local spawnX = shopX + navW + 8
    if inside(mx, my, shopX, navY, navW, navH) then page = "shop"; playSound("Sounds/Click.mp3"); return end
    if inside(mx, my, spawnX, navY, navW, navH) then page = "settings"; playSound("Sounds/Click.mp3"); return end

    local ax, ay, aw = L.actionX, L.bodyY, L.actionW
    local items = page == "shop" and shopItems or spawnItems
    local gap, startY = 9, ay + 45
    local buttonH = (L.bodyH - 58 - gap * (#items - 1)) / #items
    for i, item in ipairs(items) do
        local by = startY + (i - 1) * (buttonH + gap)
        if inside(mx, my, ax + 11, by, aw - 22, buttonH) then
            if page == "shop" then
                chooseShop(item.id)
            else
                triggerServerEvent(item.id, localPlayer)
                closeF1()
            end
            playSound("Sounds/Click.mp3")
            return
        end
    end
end)

addEvent("onColorPickerOK2", true)
addEventHandler("onColorPickerOK2", root, function(element, hex)
    triggerServerEvent("setColorName", localPlayer, hex)
end)

bindKey("F1", "down", function()
    if nameDialogOpen then closeNameDialog() else toggleF1() end
end)

addEventHandler("onClientKey", root, function(key, press)
    if not press or key ~= "escape" then return end
    if nameDialogOpen then
        closeNameDialog()
        cancelEvent()
    elseif opened then
        closeF1()
        cancelEvent()
    end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if opened or nameDialogOpen then
        showCursor(false)
        showChat(true)
        setPlayerHudComponentVisible("radar", true)
    end
    for _, texture in pairs(avatarTextures) do
        if isElement(texture) then destroyElement(texture) end
    end
    avatarTextures = {}
    if isElement(nameEdit) then destroyElement(nameEdit) end
end)
