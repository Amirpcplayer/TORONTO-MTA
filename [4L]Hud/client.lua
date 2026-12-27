-- [4L]Hud - CEF HUD rendered as a DX texture.
-- IMPORTANT: createBrowser is used instead of guiCreateBrowser so the HUD
-- never creates a full-screen GUI surface that can intercept login clicks.

local screenW, screenH = guiGetScreenSize()
local browser
local browserReady = false
local nativeHudHidden = nil
local maketShopPanelOpen = false
local lastPayload
local updateTimer, browserWatchdog
local hudScaleX, hudScaleY = 1, 1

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

local function plainName(value)
    return tostring(value or ""):gsub("#%x%x%x%x%x%x", "")
end

local function isDataTrue(value)
    return value == true or value == 1 or value == "1" or value == "true"
end

local function collectHudData()
    local hidden = isDataTrue(getElementData(localPlayer, "ICA:hidden"))
    local weapon = tonumber(getPedWeapon(localPlayer)) or 0
    local clip = tonumber(getPedAmmoInClip(localPlayer)) or 0
    local total = tonumber(getPedTotalAmmo(localPlayer)) or 0
    local now = getRealTime()
    return {
        logged = isDataTrue(getElementData(localPlayer, "loggedIn")),
        disabled = isDataTrue(getElementData(localPlayer, "disAll")) or maketShopPanelOpen,
        name = hidden and plainName(getElementData(localPlayer, "ICA:Tag") or "ICA - ?????") or plainName(getPlayerName(localPlayer)),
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
        time = string.format("%02d:%02d", now.hour, now.minute)
    }
end

local function updateHud(force)
    if not isElement(localPlayer) or not browserReady or not isElement(browser) then return end
    local json = toJSON(collectHudData(), true)
    if json and (force or json ~= lastPayload) then
        lastPayload = json
        executeBrowserJavascript(browser, "if(window.setHudData)window.setHudData(" .. json .. ");")
    end
end

local function createHudBrowser()
    if isElement(browser) then destroyElement(browser) end
    browserReady = false
    screenW, screenH = guiGetScreenSize()

    -- Browser is not a GUI element and therefore cannot steal mouse focus.
    browser = createBrowser(screenW, screenH, true, true)
    if not browser then
        outputDebugString("[4L]Hud: createBrowser failed; native HUD kept visible.", 1)
        setNativeHudHidden(false)
        return false
    end

    addEventHandler("onClientBrowserCreated", browser, function()
        setBrowserProperty(source, "transparency", true)
        local loaded = loadBrowserURL(source, "http://mta/local/ui/index.html")
        if not loaded then
            outputDebugString("[4L]Hud: failed to load local CEF page.", 1)
        end
    end)

    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        if isTimer(browserWatchdog) then killTimer(browserWatchdog) end
        outputDebugString("[4L]Hud: CEF ready; rendering texture without GUI input layer.", 3)
        setNativeHudHidden(true)
        updateHud(true)
    end)

    addEventHandler("onClientBrowserFailed", browser, function(url)
        browserReady = false
        setNativeHudHidden(false)
        outputDebugString("[4L]Hud: CEF load failed: " .. tostring(url), 1)
    end)

    addEventHandler("onClientBrowserConsole", browser, function(message, sourceURL, line)
        outputDebugString("[4L]Hud CEF: " .. tostring(message) .. " (" .. tostring(sourceURL) .. ":" .. tostring(line) .. ")", 2)
    end)

    browserWatchdog = setTimer(function()
        if not browserReady then
            setNativeHudHidden(false)
            outputDebugString("[4L]Hud: CEF timeout; native HUD fallback active.", 2)
        end
    end, 7000, 1)
    return true
end

addEventHandler("onClientRender", root, function()
    if not browserReady or not isElement(browser) then return end
    local data = collectHudData()
    if not data.logged or data.disabled then return end
    local texture = getBrowserTexture(browser)
    if texture then
        dxDrawImage(0, 0, screenW, screenH, texture, 0, 0, 0, tocolor(255, 255, 255, 255), true)
    end
end)

addEventHandler("onClientScreenSizeChange", root, function()
    screenW, screenH = guiGetScreenSize()
    -- Recreate at the new resolution so browser texture and screen stay aligned.
    createHudBrowser()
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

-- ICA hidden-name tag rendering.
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
                    local scale = math.max(0.75, 1.15 - distance / 45)
                    local alpha = math.max(90, 255 - distance * 4)
                    dxDrawText(tag, sx + 1, sy + 1, sx + 1, sy + 1, tocolor(0,0,0,alpha), scale, "default-bold", "center", "bottom", false, false, false, true)
                    dxDrawText(tag, sx, sy, sx, sy, tocolor(255,255,255,alpha), scale, "default-bold", "center", "bottom", false, false, false, true)
                end
            end
        end
    end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    -- Do not hide native HUD before the CEF texture is ready.
    setNativeHudHidden(false)
    if isTimer(updateTimer) then killTimer(updateTimer) end
    createHudBrowser()
    updateTimer = setTimer(updateHud, 350, 0, false)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isTimer(updateTimer) then killTimer(updateTimer) end
    if isTimer(browserWatchdog) then killTimer(browserWatchdog) end
    browserReady = false
    setNativeHudHidden(false)
end)
