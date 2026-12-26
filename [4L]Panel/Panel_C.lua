-- [4L]Panel - CEF interface bridge (HTML/CSS/JS + Lua)
local sx, sy = guiGetScreenSize()
local browserGUI = guiCreateBrowser(0, 0, sx, sy, true, true, false)
local browser = guiGetBrowser(browserGUI)
local browserReady, panelOpen = false, false
local pendingStats = {}
local closeTimer

guiSetVisible(browserGUI, false)

local function js(code)
    if browserReady and isElement(browser) then
        return executeBrowserJavascript(browser, code)
    end
    return false
end

local function pushProfile()
    if not browserReady then return end
    local name = getPlayerName(localPlayer):gsub("#%x%x%x%x%x%x", "")
    local id = getElementData(localPlayer, "ID") or "-"
    local model = getElementModel(localPlayer) or 0
    local logged = getElementData(localPlayer, "loggedIn") == true
    local safeName = toJSON(name)
    js("if(window.setF1Profile)window.setF1Profile("..safeName..","..toJSON(tostring(id))..","..tostring(model)..","..tostring(logged)..");")
    js("if(window.setF1Data)window.setF1Data("..toJSON(pendingStats)..");")
end

local function openPanel()
    if panelOpen then return end
    panelOpen = true
    if isTimer(closeTimer) then killTimer(closeTimer) end
    guiSetVisible(browserGUI, true)
    showCursor(true)
    showChat(false)
    setPlayerHudComponentVisible("radar", false)
    setElementData(localPlayer, "disAll", true)
    triggerServerEvent("requestDataFromServer", localPlayer)
    pushProfile()
    js("if(window.openF1Animation)window.openF1Animation();")
    guiBringToFront(browserGUI)
end

local function closePanel()
    if not panelOpen then return end
    panelOpen = false
    js("if(window.closeF1Animation)window.closeF1Animation();")
    if isTimer(closeTimer) then killTimer(closeTimer) end
    closeTimer = setTimer(function()
        closeTimer = nil
        guiSetVisible(browserGUI, false)
        showCursor(false)
        showChat(true)
        setPlayerHudComponentVisible("radar", true)
        setElementData(localPlayer, "disAll", false)
    end, 200, 1)
end

addEventHandler("onClientBrowserCreated", browser, function()
    setBrowserProperty(source, "transparency", true)
    loadBrowserURL(source, "http://mta/local/F1/index.html")
end)

addEventHandler("onClientBrowserDocumentReady", browser, function()
    browserReady = true
    outputDebugString("[4L]Panel: F1 CEF page is ready.", 3)
    pushProfile()
    if panelOpen then js("if(window.openF1Animation)window.openF1Animation();") end
end)

addEventHandler("onClientBrowserFailed", browser, function(url)
    outputDebugString("[4L]Panel: F1 CEF failed to load "..tostring(url), 1)
end)

addEventHandler("onClientBrowserConsole", browser, function(message, sourceURL, line)
    outputDebugString("[4L]Panel CEF: "..tostring(message).." ("..tostring(sourceURL)..":"..tostring(line)..")", 2)
end)

addEvent("f1:cefReady", true)
addEventHandler("f1:cefReady", root, function()
    browserReady = true
    pushProfile()
end)

addEvent("SendDataToClientForStats", true)
addEventHandler("SendDataToClientForStats", root, function(data)
    if type(data) ~= "table" then return end
    pendingStats = data
    js("if(window.setF1Data)window.setF1Data("..toJSON(data)..");")
end)

addEvent("CloseNameDialog", true)
addEventHandler("CloseNameDialog", root, function()
    js("if(window.closeF1NameDialog)window.closeF1NameDialog();")
end)

addEvent("f1:close", true)
addEventHandler("f1:close", root, closePanel)

addEvent("f1:action", true)
addEventHandler("f1:action", root, function(action)
    if not panelOpen or type(action) ~= "string" then return end
    if action == "CarSlot" or action == "VIP30" or action == "ClearFP"
        or action == "SpeakerMonth" or action == "SpeakerYear" then
        triggerServerEvent(action, localPlayer)
    elseif action == "ColorName" then
        triggerServerEvent("ColorName", localPlayer)
        if exports["[4L]Cpicker2"] then
            exports["[4L]Cpicker2"]:openPicker(localPlayer, "#ffffff", "Change Color Name")
        end
        closePanel()
    elseif action == "Civilian" or action == "Faction" or action == "House" then
        triggerServerEvent(action, localPlayer)
        closePanel()
    end
end)

local function validName(name)
    return type(name) == "string" and #name >= 3 and #name <= 22
        and name:match("^[%w#@%.%-%_]+$") ~= nil
end

addEvent("f1:checkName", true)
addEventHandler("f1:checkName", root, function(name)
    if not panelOpen then return end
    name = tostring(name or "")
    if not validName(name) then
        exports["[4L]Notification"]:addNotification(localPlayer, "* Name is invalid! *", "error")
        return
    end
    triggerServerEvent("RequestCheckName", localPlayer, name)
end)

addEvent("f1:changeName", true)
addEventHandler("f1:changeName", root, function(name)
    if not panelOpen then return end
    name = tostring(name or "")
    if not validName(name) then
        exports["[4L]Notification"]:addNotification(localPlayer, "* Name is invalid! *", "error")
        return
    end
    triggerServerEvent("RequestChangeName", localPlayer, name)
end)

addEvent("onColorPickerOK2", true)
addEventHandler("onColorPickerOK2", root, function(element, hex)
    triggerServerEvent("setColorName", localPlayer, hex)
end)

bindKey("F1", "down", function()
    if panelOpen then closePanel() else openPanel() end
end)

addEventHandler("onClientKey", root, function(key, press)
    if press and key == "escape" and panelOpen then
        closePanel()
        cancelEvent()
    end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isTimer(closeTimer) then killTimer(closeTimer) end
    showCursor(false)
    showChat(true)
    setPlayerHudComponentVisible("radar", true)
    setElementData(localPlayer, "disAll", false)
end)
