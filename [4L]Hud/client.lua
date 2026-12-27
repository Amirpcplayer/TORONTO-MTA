-- [4L]Hud - Custom CEF HUD
-- CEF is initialized after the resource starts. Native HUD is hidden only after
-- the HTML page is confirmed ready, so a failed browser never leaves the player
-- with a completely blank HUD.

local screenW, screenH = guiGetScreenSize()
local browserGUI, browser
local browserReady = false
local nativeHudHidden = false
local maketShopPanelOpen = false
local lastPayload = nil
local updateTimer, browserWatchdog = nil, nil

local nativeComponents = {
    "ammo", "armour", "clock", "health", "money", "weapon",
    "wanted", "area_name", "vehicle_name", "breath", "radio"
}

local function setNativeHudHidden(state)
    state = state == true
    if nativeHudHidden == state then return end
    nativeHudHidden = state
    for _, component in ipairs(nativeComponents) do
        setPlayerHudComponentVisible(component, not state)
    end
end

local function runJS(code)
    if browserReady and isElement(browser) then
        executeBrowserJavascript(browser, code)
        return true
    end
    return false
end

local function plainName(value)
    return tostring(value or ""):gsub("#%x%x%x%x%x%x", "")
end

local function isDataTrue(value)
    return value == true or value == 1 or value == "1" or value == "true"
end

local function collectHudData()
    local hidden = isDataTrue(getElementData(localPlayer, "ICA:hidden"))
    local tag = getElementData(localPlayer, "ICA:Tag")
    local weapon = tonumber(getPedWeapon(localPlayer)) or 0
    local clip = tonumber(getPedAmmoInClip(localPlayer)) or 0
    local total = tonumber(getPedTotalAmmo(localPlayer)) or 0
    local realTime = getRealTime()

    return {
        logged = isDataTrue(getElementData(localPlayer, "loggedIn")),
        disabled = isDataTrue(getElementData(localPlayer, "disAll")) or maketShopPanelOpen,
        name = hidden and plainName(tag or "ICA - ?????") or plainName(getPlayerName(localPlayer)),
        id = hidden and "" or tostring(getElementData(localPlayer, "ID") or "-"),
        hidden = hidden,
        money = tonumber(getPlayerMoney(localPlayer)) or 0,
        ping = tonumber(getPlayerPing(localPlayer)) or 0,
        health = math.max(0, math.min(100, tonumber(getElementHealth(localPlayer)) or 0)),
        armor = math.max(0, math.min(100, tonumber(getPedArmor(localPlayer)) or 0)),
        weapon = weapon,
        ammoClip = clip,
        ammoTotal = math.max(0, total - clip),
        wanted = tonumber(getPlayerWantedLevel(localPlayer)) or 0,
        time = string.format("%02d:%02d", realTime.hour, realTime.minute)
    }
end

local function updateHud(force)
    if not isElement(localPlayer) then return end
    local payload = collectHudData()
    local json = toJSON(payload, true)
    if not json then return end
    if force or json ~= lastPayload then
        lastPayload = json
        runJS("if (typeof window.setHudData === 'function') window.setHudData(" .. json .. ");")
    end
end

local function createHudBrowser()
    if isElement(browserGUI) then destroyElement(browserGUI) end

    screenW, screenH = guiGetScreenSize()
    browserGUI = guiCreateBrowser(0, 0, screenW, screenH, true, true, false)
    if not browserGUI then
        outputDebugString("[4L]Hud: guiCreateBrowser failed; native HUD remains enabled.", 1)
        return false
    end

    browser = guiGetBrowser(browserGUI)
    if not browser then
        outputDebugString("[4L]Hud: guiGetBrowser returned no browser; native HUD remains enabled.", 1)
        return false
    end

    guiSetVisible(browserGUI, true)
    guiBringToFront(browserGUI)

    addEventHandler("onClientBrowserCreated", browser, function()
        local ok = loadBrowserURL(source, "http://mta/local/ui/index.html")
        if not ok then
            outputDebugString("[4L]Hud: loadBrowserURL failed for ui/index.html.", 1)
        end
    end)

    addEventHandler("onClientBrowserFailed", browser, function(url)
        browserReady = false
        setNativeHudHidden(false)
        outputDebugString("[4L]Hud: CEF page failed to load: " .. tostring(url), 1)
    end)

    addEventHandler("onClientBrowserConsole", browser, function(message, sourceURL, line)
        outputDebugString("[4L]Hud CEF: " .. tostring(message) .. " (" .. tostring(sourceURL) .. ":" .. tostring(line) .. ")", 2)
    end)

    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        if isTimer(browserWatchdog) then killTimer(browserWatchdog) end
        guiSetVisible(browserGUI, true)
        guiBringToFront(browserGUI)
        setNativeHudHidden(true)
        outputDebugString("[4L]Hud: CEF document ready; custom HUD enabled.", 3)
        updateHud(true)
    end)

    -- If CEF never becomes ready, leave the game's native HUD visible.
    browserWatchdog = setTimer(function()
        if not browserReady then
            setNativeHudHidden(false)
            outputDebugString("[4L]Hud: CEF did not become ready; native HUD fallback enabled.", 2)
        end
    end, 7000, 1)

    return true
end

addEventHandler("onClientScreenSizeChange", root, function()
    screenW, screenH = guiGetScreenSize()
    if isElement(browserGUI) then
        guiSetPosition(browserGUI, 0, 0, false)
        guiSetSize(browserGUI, screenW, screenH, false)
        guiBringToFront(browserGUI)
    end
end)

addEvent("maket:panelState", true)
addEventHandler("maket:panelState", root, function(state)
    maketShopPanelOpen = state == true
    updateHud(true)
end)

addEventHandler("onClientElementDataChange", localPlayer, function(dataName)
    if dataName == "disAll" or dataName == "loggedIn" or dataName == "ICA:hidden"
        or dataName == "ICA:Tag" or dataName == "ID" then
        updateHud(true)
    end
end)

addEvent("hud:statClick", true)
addEventHandler("hud:statClick", root, function(stat)
    if stat == "health" then
        local hp = math.floor((tonumber(getElementHealth(localPlayer)) or 0) + 0.5)
        outputChatBox("#00ff00(Hud-System): #ffffffHealth Shoma #cd0000" .. hp .. " #ffffffAst.", 255, 255, 255, true)
    elseif stat == "armor" then
        local armor = math.floor((tonumber(getPedArmor(localPlayer)) or 0) + 0.5)
        outputChatBox("#00ff00(Hud-System): #ffffffArmor Shoma #00d7d7" .. armor .. " #ffffffAst.", 255, 255, 255, true)
    end
end)

-- ICA overhead identity display.
local ICA_TAG_MAX_DISTANCE = 35
addEventHandler("onClientRender", root, function()
    if not isElement(localPlayer) then return end
    local lx, ly, lz = getElementPosition(localPlayer)
    for _, target in ipairs(getElementsByType("player")) do
        if target ~= localPlayer and isElement(target) and isElementStreamedIn(target)
            and isDataTrue(getElementData(target, "ICA:hidden")) then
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
    -- Do not hide native HUD until CEF is actually rendered.
    setNativeHudHidden(false)
    browserReady = false
    createHudBrowser()
    if isTimer(updateTimer) then killTimer(updateTimer) end
    updateTimer = setTimer(updateHud, 350, 0, false)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isTimer(updateTimer) then killTimer(updateTimer) end
    if isTimer(browserWatchdog) then killTimer(browserWatchdog) end
    browserReady = false
    setNativeHudHidden(false)
end)
