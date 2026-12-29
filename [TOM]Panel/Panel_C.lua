-- [TOM]Panel - CEF + Lua bridge
local screenW, screenH = guiGetScreenSize()
local browserGUI = guiCreateBrowser(0, 0, screenW, screenH, true, true, false)
local browser = guiGetBrowser(browserGUI)
local browserReady = false
local panelOpen = false
local closeTimer
local pendingStatsData
local applyStatsToBrowser
local statsRetryTimers = {}
-- Native MTA animation state (same smoothstep timing approach as the ID card).
local panelAnimMode = nil
local panelAnimStarted = 0
local panelAnimDuration = 220
local function setPanelAnimation(mode)
    panelAnimMode = mode
    panelAnimStarted = getTickCount()
end


guiSetVisible(browserGUI, false)

-- Keep the CEF surface matched to the actual game resolution.
addEventHandler("onClientScreenSizeChange", root, function(newW, newH)
    screenW, screenH = guiGetScreenSize()
    if isElement(browserGUI) then
        guiSetSize(browserGUI, screenW, screenH, false)
        if panelOpen then
            guiSetPosition(browserGUI, 0, math.floor(screenH * 0.008), false)
        else
            guiSetPosition(browserGUI, 0, 0, false)
        end
    end
end)

addEventHandler("onClientRender", root, function()
    if not panelAnimMode or not isElement(browserGUI) then return end
    local progress = math.min(1, math.max(0, (getTickCount() - panelAnimStarted) / panelAnimDuration))
    local eased = progress * progress * (3 - 2 * progress)
    local alpha, offset
    if panelAnimMode == "opening" then
        alpha = eased
        offset = (1 - eased) * screenH * 0.008
    else
        alpha = 1 - eased
        offset = eased * screenH * 0.008
    end
    guiSetAlpha(browserGUI, alpha)
    guiSetPosition(browserGUI, 0, math.floor(offset), false)
    if progress >= 1 then
        if panelAnimMode == "opening" then
            guiSetAlpha(browserGUI, 1)
            guiSetPosition(browserGUI, 0, 0, false)
        end
        panelAnimMode = nil
    end
end)

local function runJS(code)
    if browserReady and isElement(browser) then
        executeBrowserJavascript(browser, code)
        return true
    end
    return false
end

local function updateProfile()
    if not browserReady then return end
    local payload = {
        name = getPlayerName(localPlayer),
        id = getElementData(localPlayer, "ID") or "-",
        skin = tonumber(getElementModel(localPlayer)) or 0,
        logged = getElementData(localPlayer, "loggedIn") == true
    }
    runJS("if (typeof window.setF1Profile === 'function') window.setF1Profile(" .. toJSON(payload) .. ")")
end

local function requestStats()
    if not isElement(localPlayer) then return end
    triggerServerEvent("requestDataFromServer", localPlayer)
end

local function requestStatsWithRetry()
    for _, timer in ipairs(statsRetryTimers) do
        if isTimer(timer) then killTimer(timer) end
    end
    statsRetryTimers = {}
    requestStats()
    for _, delay in ipairs({500, 1400, 2800}) do
        statsRetryTimers[#statsRetryTimers + 1] = setTimer(function()
            if panelOpen then requestStats() end
        end, delay, 1)
    end
end

local function openPanel()
    if panelOpen then return end
    panelOpen = true
    triggerEvent("onClientF1PanelVisibilityChange", root, true)
    if isTimer(closeTimer) then killTimer(closeTimer) end
    guiSetVisible(browserGUI, true)
    guiSetAlpha(browserGUI, 0)
    guiSetPosition(browserGUI, 0, math.floor(screenH * 0.008), false)
    setPanelAnimation("opening")
    showCursor(true)
    setElementData(localPlayer, "disAll", true)
    showChat(false)
    setPlayerHudComponentVisible("radar", false)

    if browserReady then
        runJS("window.openF1Animation()")
        updateProfile()
    end
    requestStatsWithRetry()
end

local function closePanel()
    if not panelOpen then return end
    panelOpen = false
    setPanelAnimation("closing")
    runJS("window.closeF1Animation()")
    showCursor(false)
    setElementData(localPlayer, "disAll", false)
    showChat(true)
    -- The custom CEF minimap owns radar presentation; never re-enable GTA radar here.

    if isTimer(closeTimer) then killTimer(closeTimer) end
    closeTimer = setTimer(function()
        if not panelOpen then
            guiSetVisible(browserGUI, false)
            guiSetAlpha(browserGUI, 1)
            guiSetPosition(browserGUI, 0, 0, false)
            panelAnimMode = nil
            -- Restore the minimap only after the F1 CEF surface is fully hidden.
            triggerEvent("onClientF1PanelVisibilityChange", root, false)
        end
    end, 220, 1)
end

addEventHandler("onClientBrowserCreated", browser, function()
    outputDebugString("[TOM]Panel CLIENT: browser created; loading F1 page.",3)
    loadBrowserURL(source, "http://mta/local/F1/index.html")
end)

addEventHandler("onClientBrowserFailed",browser,function(url)
    outputDebugString("[TOM]Panel CLIENT: F1 page load failed: "..tostring(url),1)
end)

addEventHandler("onClientBrowserConsole",browser,function(message,sourceURL,line)
    outputDebugString("[TOM]Panel CEF JS: "..tostring(message).." ("..tostring(sourceURL)..":"..tostring(line)..")",2)
end)

addEventHandler("onClientBrowserDocumentReady", browser, function()
    browserReady = true
    outputDebugString("[TOM]Panel CLIENT: F1 document ready.",3)
    if pendingStatsData and applyStatsToBrowser then applyStatsToBrowser(pendingStatsData) end
    if panelOpen then
        guiSetVisible(browserGUI, true)
        runJS("window.openF1Animation()")
        updateProfile()
        requestStatsWithRetry()
    end
end)

applyStatsToBrowser = function(data)
    if type(data) ~= "table" or data.name == nil or data.id == nil or data.skin == nil then
        outputDebugString("[TOM]Panel CLIENT: invalid named F1 payload; type="..type(data),2)
        return
    end
    pendingStatsData = data
    if browserReady and isElement(browser) then
        local json = toJSON(data)
        if json then
            runJS("if (typeof window.setF1Data === 'function') window.setF1Data(" .. json .. ");")
            outputDebugString("[TOM]Panel CLIENT: named F1 payload forwarded to CEF; skin="..tostring(data.skin),3)
        else
            outputDebugString("[TOM]Panel CLIENT: toJSON failed for named F1 payload.",1)
        end
    else
        outputDebugString("[TOM]Panel CLIENT: browser not ready; named F1 payload cached.",3)
    end
end

addEvent("SendDataToClientForStats", true)
addEventHandler("SendDataToClientForStats", root, function(data)
    outputDebugString("[TOM]Panel CLIENT: named stats response received; type="..type(data),3)
    applyStatsToBrowser(data)
end)

addEvent("f1:browserDebug", true)
addEventHandler("f1:browserDebug", root, function(message)
    outputDebugString("[TOM]Panel CEF: "..tostring(message),3)
end)

addEvent("f1:cefRendered",true)
addEventHandler("f1:cefRendered",root,function(fields,skin)
    outputDebugString("[TOM]Panel CEF: rendered fields="..tostring(fields)..", avatarSkin="..tostring(skin),3)
end)

addEventHandler("onClientPlayerSpawn", localPlayer, function()
    if panelOpen then
        setTimer(requestStats, 500, 1)
        setTimer(updateProfile, 700, 1)
    end
end)

addEventHandler("onClientElementDataChange", localPlayer, function(dataName)
    if dataName == "loggedIn" and getElementData(localPlayer, "loggedIn") == true then
        setTimer(requestStats, 300, 1)
        setTimer(updateProfile, 500, 1)
    end
end)

addEvent("CloseNameDialog", true)
addEventHandler("CloseNameDialog", localPlayer, function()
    runJS("window.closeF1NameDialog()")
end)

addEvent("f1:cefReady", true)
addEventHandler("f1:cefReady", root, function()
    browserReady = true
    updateProfile()
    if pendingStatsData then applyStatsToBrowser(pendingStatsData) end
    if panelOpen then
        guiSetVisible(browserGUI, true)
        runJS("window.openF1Animation()")
        requestStatsWithRetry()
    end
end)

addEvent("f1:close", true)
addEventHandler("f1:close", root, function()
    closePanel()
end)

addEvent("f1:action", true)
addEventHandler("f1:action", root, function(action)
    if not panelOpen or type(action) ~= "string" then return end

    local serverActions = {
        CarSlot = "CarSlot",
        VIP7 = "VIP7",
        VIP30 = "VIP30",
        ClearFP = "ClearFP",
        SpeakerMonth = "SpeakerMonth",
        SpeakerYear = "SpeakerYear",
        Civilian = "Civilian",
        Faction = "Faction",
        House = "House",
        BuyLevel = "[Stats]buyLevel"
    }

    if action == "ColorName" then
        triggerServerEvent("ColorName", localPlayer)
        runJS("window.openColorNameDialog && window.openColorNameDialog()")
        return
    end

    local eventName = serverActions[action]
    if eventName then
        triggerServerEvent(eventName, localPlayer)
        if action == "Civilian" or action == "Faction" or action == "House"
            or action == "SpeakerMonth" or action == "SpeakerYear" then
            closePanel()
        end
    else
        outputDebugString("[TOM]Panel: blocked unknown CEF action: " .. action, 2)
    end
end)

local function validName(name)
    return type(name) == "string"
        and #name >= 3 and #name <= 22
        and name:match("^[%w#@%.%-%_]+$") ~= nil
end

addEvent("f1:checkName", true)
addEventHandler("f1:checkName", root, function(name)
    if not panelOpen or not validName(name) then
        exports["[TOM]Notification"]:addNotification("Name is invalid! Use 3-22 letters, numbers or # @ . - _", "error")
        return
    end
    triggerServerEvent("RequestCheckName", localPlayer, name)
end)

addEvent("f1:changeName", true)
addEventHandler("f1:changeName", root, function(name)
    if not panelOpen or not validName(name) then
        exports["[TOM]Notification"]:addNotification("Name is invalid! Use 3-22 letters, numbers or # @ . - _", "error")
        return
    end
    triggerServerEvent("RequestChangeName", localPlayer, name)
end)

addEvent("f1:setColorName", true)
addEventHandler("f1:setColorName", root, function(hex)
    if not panelOpen or type(hex) ~= "string" or not hex:match("^#%x%x%x%x%x%x$") then return end
    -- Send the selected color first, then close the entire F1 so chat/gameplay are visible.
    triggerServerEvent("setColorName", localPlayer, hex)
    closePanel()
end)

local lastToggle = 0
bindKey("F1", "down", function()
    local now = getTickCount()
    if now - lastToggle < 350 then return end
    lastToggle = now
    if panelOpen then
        closePanel()
    else
        openPanel()
    end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isTimer(closeTimer) then killTimer(closeTimer) end
    showCursor(false)
    showChat(true)
    -- Keep the legacy GTA radar disabled; MiniMap provides the replacement.
end)
