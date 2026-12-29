-- [TOM]Hud - CEF HUD client
-- UI is rendered by Chromium; Lua only collects game state and forwards it.
-- The native HUD is hidden only after the CEF page is fully ready.

local sx, sy = guiGetScreenSize()
local hudBrowser = nil
local browserReady = false
local hudEnabled = false
local fullMapVisible = false

addEventHandler("onClientPlayerMapShow", root, function()
    fullMapVisible = true
end)
addEventHandler("onClientPlayerMapHide", root, function()
    fullMapVisible = false
end)
local stateTimer = nil
local lastPayload = nil
local nativeComponents = {"ammo", "armour", "breath", "clock", "health", "money", "vehicle_name", "weapon", "wanted", "radio", "area_name", "crosshair", "radar"}
local previousHudVisibility = {}

local function truthy(value)
    return value == true or value == 1 or value == "1" or value == "true"
end

local function cleanName(value)
    return tostring(value or "Player"):gsub("#%x%x%x%x%x%x", "")
end

local function getDataAny(keys)
    for _, key in ipairs(keys) do
        local value = getElementData(localPlayer, key)
        if value ~= nil then return value end
    end
    return nil
end

local function collectHudData()
    if not isElement(localPlayer) then return nil end

    local logged = getElementData(localPlayer, "loggedIn")
    local loginPanelActive = getElementData(localPlayer, "loginPanelActive") == true
    local disabled = getElementData(localPlayer, "disAll")
    local weapon = getPedWeapon(localPlayer) or 0
    local clip = getPedAmmoInClip(localPlayer) or 0
    local total = getPedTotalAmmo(localPlayer) or 0
    local rt = getRealTime()
    local hour = tonumber(rt.hour) or 0
    local minute = tonumber(rt.minute) or 0

    return {
        logged = truthy(logged) and not loginPanelActive,
        disabled = truthy(disabled),
        name = cleanName(getPlayerName(localPlayer)),
        id = tostring(getElementData(localPlayer, "ID") or getDataAny({"playerid", "id"}) or "-"),
        hidden = truthy(getDataAny({"ICA:hidden", "ica:hidden", "hiddenID"})),
        money = tonumber(getPlayerMoney(localPlayer)) or 0,
        ping = tonumber(getPlayerPing(localPlayer)) or 0,
        health = math.max(0, math.min(100, tonumber(getElementHealth(localPlayer)) or 0)),
        armor = math.max(0, math.min(100, tonumber(getPedArmor(localPlayer)) or 0)),
        weapon = weapon,
        ammoClip = clip,
        ammoTotal = total,
        wanted = math.max(0, math.min(6, tonumber(getPlayerWantedLevel(localPlayer)) or 0)),
        time = string.format("%02d:%02d", hour, minute)
    }
end

local function sendHudData()
    if not browserReady or not isElement(hudBrowser) then return end
    local payload = collectHudData()
    if not payload then return end

    local encoded = toJSON(payload, true)
    if type(encoded) ~= "string" then
        outputDebugString("[TOM]Hud: failed to encode HUD data.", 2)
        return
    end

    -- MTA toJSON wraps a table in a one-item JSON array: [{...}].
    -- The browser bridge expects the contained object, so remove that wrapper.
    if encoded:sub(1, 1) == "[" and encoded:sub(-1) == "]" then
        encoded = encoded:sub(2, -2)
    end

    executeBrowserJavascript(hudBrowser, "window.setHudData && window.setHudData(" .. encoded .. ");")
    lastPayload = payload

    if not hudEnabled then
        local logged = payload.logged and not payload.disabled
        if logged then
            for _, component in ipairs(nativeComponents) do
                if type(isPlayerHudComponentVisible) == "function" then
                    previousHudVisibility[component] = isPlayerHudComponentVisible(component)
                else
                    previousHudVisibility[component] = true
                end
                setPlayerHudComponentVisible(component, false)
            end
            hudEnabled = true
            outputDebugString("[TOM]Hud: CEF HUD ready; native HUD components hidden.", 3)
        end
    end
end

local function createHudBrowser()
    sx, sy = guiGetScreenSize()
    browserReady = false
    hudEnabled = false

    hudBrowser = createBrowser(sx, sy, true, true)
    if not hudBrowser then
        outputDebugString("[TOM]Hud: createBrowser failed; native HUD remains enabled.", 1)
        return
    end

    addEventHandler("onClientBrowserCreated", hudBrowser, function()
        if source ~= hudBrowser then return end
        local loaded = loadBrowserURL(hudBrowser, "http://mta/local/ui/index.html")
        if not loaded then
            outputDebugString("[TOM]Hud: could not load ui/index.html.", 1)
        end
    end)

    addEventHandler("onClientBrowserDocumentReady", hudBrowser, function()
        if source ~= hudBrowser then return end
        browserReady = true
        sendHudData()
        outputDebugString("[TOM]Hud: CEF document is ready.", 3)
    end)

    addEventHandler("onClientBrowserLoadingFailed", hudBrowser, function(url, errorCode, errorDescription)
        outputDebugString("[TOM]Hud: CEF loading failed (" .. tostring(errorCode) .. "): " ..
            tostring(errorDescription) .. " | " .. tostring(url), 1)
    end)
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    createHudBrowser()
    if isTimer(stateTimer) then killTimer(stateTimer) end
    stateTimer = setTimer(sendHudData, 50, 0)
    outputDebugString("[TOM]Hud: CEF HUD client started.", 3)
end)

addEventHandler("onClientRender", root, function()
    local isAuthenticated = getElementData(localPlayer, "loggedIn") == true
        and getElementData(localPlayer, "loginPanelActive") ~= true

    -- Re-assert native HUD suppression after login and after any other client
    -- resource changes component visibility. This prevents GTA HUD layers
    -- appearing underneath the custom CEF HUD.
    if isAuthenticated and not truthy(getElementData(localPlayer, "disAll")) then
        for _, component in ipairs(nativeComponents) do
            setPlayerHudComponentVisible(component, false)
        end
        hudEnabled = true
    end

    if isAuthenticated and getElementData(localPlayer, "toronto:loadingScreen") ~= true and not fullMapVisible and browserReady and isElement(hudBrowser) then
        dxDrawImage(0, 0, sx, sy, hudBrowser, 0, 0, 0, tocolor(255, 255, 255, 255), true)
    end
end)

-- Keep CEF state updates frequent enough for smooth bars and counters without
-- recreating Chromium or doing extra work in the render callback.
-- Push weapon/ammo changes immediately instead of waiting for the polling timer.
addEventHandler("onClientPlayerWeaponSwitch", localPlayer, function()
    sendHudData()
end)

addEventHandler("onClientPlayerWeaponFire", localPlayer, function()
    sendHudData()
end)


addEventHandler("onClientScreenSizeChange", root, function()
    sx, sy = guiGetScreenSize()
    -- Keep the current browser alive; scaling the browser texture to the new
    -- screen dimensions avoids recreating Chromium during gameplay.
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isTimer(stateTimer) then killTimer(stateTimer) end
    if hudEnabled then
        for _, component in ipairs(nativeComponents) do
            local wasVisible = previousHudVisibility[component]
            if wasVisible ~= nil then
                setPlayerHudComponentVisible(component, wasVisible)
            end
        end
    end
    if isElement(hudBrowser) then destroyElement(hudBrowser) end
    hudBrowser = nil
    browserReady = false
    hudEnabled = false
end)
