-- [4L]Hud - Custom CEF HUD
-- The visible HUD is rendered by CEF; Lua only collects game state and keeps
-- existing gameplay integrations (ICA name privacy, maket panel and stat clicks).

local screenW, screenH = guiGetScreenSize()
local browserGUI = guiCreateBrowser(0, 0, screenW, screenH, true, true, false)
local browser = guiGetBrowser(browserGUI)
local browserReady = false
local maketShopPanelOpen = false
local lastPayload = nil
local updateTimer = nil

guiSetVisible(browserGUI, true)

local function runJS(code)
    if browserReady and isElement(browser) then
        executeBrowserJavascript(browser, code)
        return true
    end
    return false
end

local function setNativeHudHidden()
    local components = {
        "ammo", "armour", "clock", "health", "money", "weapon",
        "wanted", "area_name", "vehicle_name", "breath", "radio"
    }
    for _, component in ipairs(components) do
        setPlayerHudComponentVisible(component, false)
    end
end

local function plainName(value)
    return tostring(value or ""):gsub("#%x%x%x%x%x%x", "")
end

local function collectHudData()
    local hidden = getElementData(localPlayer, "ICA:hidden") == true
    local tag = getElementData(localPlayer, "ICA:Tag")
    local weapon = getPedWeapon(localPlayer) or 0
    local clip = getPedAmmoInClip(localPlayer) or 0
    local total = getPedTotalAmmo(localPlayer) or 0
    local realTime = getRealTime()

    return {
        logged = getElementData(localPlayer, "loggedIn") == true,
        disabled = getElementData(localPlayer, "disAll") == true or maketShopPanelOpen,
        name = hidden and plainName(tag or "ICA - ?????") or plainName(getPlayerName(localPlayer)),
        id = hidden and "" or tostring(getElementData(localPlayer, "ID") or "-"),
        hidden = hidden,
        money = getPlayerMoney(localPlayer) or 0,
        ping = getPlayerPing(localPlayer) or 0,
        health = math.max(0, math.min(100, getElementHealth(localPlayer) or 0)),
        armor = math.max(0, math.min(100, getPedArmor(localPlayer) or 0)),
        weapon = weapon,
        ammoClip = clip,
        ammoTotal = math.max(0, total - clip),
        wanted = getPlayerWantedLevel(localPlayer) or 0,
        time = string.format("%02d:%02d", realTime.hour, realTime.minute)
    }
end

local function updateHud(force)
    if not isElement(localPlayer) then return end
    local payload = collectHudData()
    local json = toJSON(payload)
    if not json then return end
    if force or json ~= lastPayload then
        lastPayload = json
        runJS("if (typeof window.setHudData === 'function') window.setHudData(" .. json .. ");")
    end
end

addEventHandler("onClientBrowserCreated", browser, function()
    loadBrowserURL(source, "http://mta/local/ui/index.html")
end)

addEventHandler("onClientBrowserFailed", browser, function(url)
    outputDebugString("[4L]Hud: CEF page failed to load: " .. tostring(url), 1)
end)

addEventHandler("onClientBrowserConsole", browser, function(message, sourceURL, line)
    outputDebugString("[4L]Hud CEF: " .. tostring(message) .. " (" .. tostring(sourceURL) .. ":" .. tostring(line) .. ")", 2)
end)

addEventHandler("onClientBrowserDocumentReady", browser, function()
    browserReady = true
    outputDebugString("[4L]Hud: CEF document ready.", 3)
    updateHud(true)
end)

addEventHandler("onClientScreenSizeChange", root, function()
    screenW, screenH = guiGetScreenSize()
    if isElement(browserGUI) then
        guiSetPosition(browserGUI, 0, 0, false)
        guiSetSize(browserGUI, screenW, screenH, false)
    end
end)

-- Keep the existing maket-shop integration: its panel temporarily suppresses HUD.
addEvent("maket:panelState", true)
addEventHandler("maket:panelState", root, function(state)
    maketShopPanelOpen = state == true
    updateHud(true)
end)

-- The HUD itself is hidden while F1/other full-screen panels set disAll.
addEventHandler("onClientElementDataChange", localPlayer, function(dataName)
    if dataName == "disAll" or dataName == "loggedIn" or dataName == "ICA:hidden"
        or dataName == "ICA:Tag" or dataName == "ID" then
        updateHud(true)
    end
end)

addEvent("hud:statClick", true)
addEventHandler("hud:statClick", root, function(stat)
    if stat == "health" then
        local hp = math.floor(getElementHealth(localPlayer) + 0.5)
        outputChatBox("#00ff00(Hud-System): #ffffffHealth Shoma #cd0000" .. hp .. " #ffffffAst.", 255, 255, 255, true)
    elseif stat == "armor" then
        local armor = math.floor(getPedArmor(localPlayer) + 0.5)
        outputChatBox("#00ff00(Hud-System): #ffffffArmor Shoma #00d7d7" .. armor .. " #ffffffAst.", 255, 255, 255, true)
    end
end)

-- ICA overhead identity display is intentionally preserved from the old HUD.
local ICA_TAG_MAX_DISTANCE = 35
addEventHandler("onClientRender", root, function()
    local lx, ly, lz = getElementPosition(localPlayer)
    for _, target in ipairs(getElementsByType("player")) do
        if target ~= localPlayer and isElement(target) and isElementStreamedIn(target)
            and getElementData(target, "ICA:hidden") == true then
            local tag = tostring(getElementData(target, "ICA:Tag") or "ICA - ?????")
            local tx, ty, tz = getElementPosition(target)
            local distance = getDistanceBetweenPoints3D(lx, ly, lz, tx, ty, tz)
            if distance <= ICA_TAG_MAX_DISTANCE then
                local bx, by, bz = getPedBonePosition(target, 8)
                local sx, sy = getScreenFromWorldPosition(bx, by, bz + 0.35, 0.06)
                if sx and sy then
                    local scale = math.max(0.75, 1.15 - (distance / 45))
                    local alpha = math.max(90, 255 - (distance * 4))
                    dxDrawText(tag, sx + 1, sy + 1, sx + 1, sy + 1,
                        tocolor(0, 0, 0, alpha), scale, "default-bold", "center", "bottom", false, false, false, true)
                    dxDrawText(tag, sx, sy, sx, sy,
                        tocolor(255, 255, 255, alpha), scale, "default-bold", "center", "bottom", false, false, false, true)
                end
            end
        end
    end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    setNativeHudHidden()
    updateHud(true)
    if isTimer(updateTimer) then killTimer(updateTimer) end
    updateTimer = setTimer(updateHud, 350, 0, false)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isTimer(updateTimer) then killTimer(updateTimer) end
    setNativeHudHidden()
end)
