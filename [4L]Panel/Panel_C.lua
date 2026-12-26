-- [4L]Panel - CEF + Lua bridge
local screenW, screenH = guiGetScreenSize()
local browserGUI = guiCreateBrowser(screenW * 0.10, screenH * 0.05, screenW * 0.80, screenH * 0.90, true, true, false)
local browser = guiGetBrowser(browserGUI)
local browserReady = false
local panelOpen = false
local closeTimer
local pendingStatsData
local applyStatsToBrowser

guiSetVisible(browserGUI, false)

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
        model = getElementModel(localPlayer),
        logged = getElementData(localPlayer, "loggedIn") == true
    }
    runJS("window.setF1Profile(" .. toJSON(payload) .. ")")
end

local function openPanel()
    if panelOpen then return end
    panelOpen = true
    if isTimer(closeTimer) then killTimer(closeTimer) end
    guiSetVisible(browserGUI, true)
    showCursor(true)
    setElementData(localPlayer, "disAll", true)
    showChat(false)
    setPlayerHudComponentVisible("radar", false)

    if browserReady then
        runJS("window.openF1Animation()")
        updateProfile()
    end
    triggerServerEvent("requestDataFromServer", localPlayer)
end

local function closePanel()
    if not panelOpen then return end
    panelOpen = false
    runJS("window.closeF1Animation()")
    showCursor(false)
    setElementData(localPlayer, "disAll", false)
    showChat(true)
    setPlayerHudComponentVisible("radar", true)

    if isTimer(closeTimer) then killTimer(closeTimer) end
    closeTimer = setTimer(function()
        if not panelOpen then guiSetVisible(browserGUI, false) end
    end, 210, 1)
end

addEventHandler("onClientBrowserCreated", browser, function()
    loadBrowserURL(source, "http://mta/local/F1/index.html")
end)

addEventHandler("onClientBrowserDocumentReady", browser, function()
    browserReady = true
    if pendingStatsData and applyStatsToBrowser then applyStatsToBrowser(pendingStatsData) end
    if panelOpen then
        guiSetVisible(browserGUI, true)
        runJS("window.openF1Animation()")
        updateProfile()
        triggerServerEvent("requestDataFromServer", localPlayer)
    end
end)

applyStatsToBrowser = function(data)
    if type(data) ~= "table" then
        outputDebugString("[4L]Panel: invalid F1 stats payload.", 2)
        return
    end
    pendingStatsData = data
    if browserReady and isElement(browser) then
        local payload = toJSON(data)
        if payload then
            runJS("if (typeof window.setF1Data === 'function') { window.setF1Data(" .. payload .. "); }")
        end
    end
end

addEvent("SendDataToClientForStats", true)
addEventHandler("SendDataToClientForStats", root, function(data)
    applyStatsToBrowser(data)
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
        triggerServerEvent("requestDataFromServer", localPlayer)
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
        if getResourceFromName("[4L]Cpicker2") and getResourceState(getResourceFromName("[4L]Cpicker2")) == "running" then
            exports["[4L]Cpicker2"]:openPicker(localPlayer, "#ffffff", "Change Color Name")
        else
            outputDebugString("[4L]Panel: [4L]Cpicker2 resource is not running.", 2)
        end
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
        outputDebugString("[4L]Panel: blocked unknown CEF action: " .. action, 2)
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
        exports["[4L]Notification"]:addNotification("Name is invalid! Use 3-22 letters, numbers or # @ . - _", "error")
        return
    end
    triggerServerEvent("RequestCheckName", localPlayer, name)
end)

addEvent("f1:changeName", true)
addEventHandler("f1:changeName", root, function(name)
    if not panelOpen or not validName(name) then
        exports["[4L]Notification"]:addNotification("Name is invalid! Use 3-22 letters, numbers or # @ . - _", "error")
        return
    end
    triggerServerEvent("RequestChangeName", localPlayer, name)
end)

addEventHandler("onColorPickerOK2", root, function(element, hex)
    if not panelOpen or type(hex) ~= "string" then return end
    triggerServerEvent("setColorName", localPlayer, hex)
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
    setPlayerHudComponentVisible("radar", true)
end)
