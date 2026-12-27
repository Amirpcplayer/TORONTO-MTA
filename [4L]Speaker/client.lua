-- [4L]Speaker - CEF UI bridge and 3D audio client.
local screenW, screenH = guiGetScreenSize()
local browserGUI = guiCreateBrowser(0, 0, screenW, screenH, true, true, false)
local browser = guiGetBrowser(browserGUI)
local browserReady, panelOpen = false, false
local speakerSound = {}
local xmlFile
local activeSpeaker = false
local volume = 1
local previewSound = nil

guiSetVisible(browserGUI, false)

local function runJS(code)
    if browserReady and isElement(browser) then
        return executeBrowserJavascript(browser, code)
    end
    return false
end

local function ensureFavoritesFile()
    if xmlFile then return true end
    xmlFile = xmlLoadFile("favourite.xml")
    if not xmlFile then
        xmlFile = xmlCreateFile("favourite.xml", "favourites")
        if xmlFile then xmlSaveFile(xmlFile) end
    end
    if not xmlFile then
        outputDebugString("[4L]Speaker: could not load/create favourite.xml", 1)
        return false
    end
    return true
end

local function getFavorites()
    local result, seen = {}, {}
    if not ensureFavoritesFile() then return result end
    -- Older versions could save a pasted multi-line list as one XML value.
    -- Split every stored value into individual URLs when loading it.
    for _, node in ipairs(xmlNodeGetChildren(xmlFile) or {}) do
        if xmlNodeGetName(node) == "ses3d" then
            local value = xmlNodeGetAttribute(node, "ses3d")
            if value and value ~= "" then
                value = value:gsub("[\r\n\t]+", " ")
                for url in value:gmatch("%S+") do
                    if url ~= "" and not seen[url] then
                        seen[url] = true
                        result[#result+1] = url
                    end
                end
            end
        end
    end
    return result
end

local function pushFavorites()
    local json = toJSON(getFavorites())
    if json then runJS("window.setSpeakerFavorites("..json..")") end
end

local function setSpeakerState(value)
    activeSpeaker = value == true
    runJS("window.setSpeakerState("..tostring(activeSpeaker)..")")
end

local function openPanel(current)
    if panelOpen then return end
    panelOpen = true
    guiSetVisible(browserGUI, true)
    guiBringToFront(browserGUI)
    showCursor(true)
    if browserReady then
        runJS("window.openSpeaker("..tostring(current == true)..","..(toJSON(getFavorites()) or "[]")..")")
    end
end

local function closePanel()
    if not panelOpen then return end
    panelOpen = false
    if isElement(previewSound) then destroyElement(previewSound) end
    previewSound = nil
    runJS("window.closeSpeaker()")
    guiSetVisible(browserGUI, false)
    showCursor(false)
end

addEventHandler("onClientScreenSizeChange", root, function()
    screenW, screenH = guiGetScreenSize()
    if isElement(browserGUI) then
        guiSetPosition(browserGUI, 0, 0, false)
        guiSetSize(browserGUI, screenW, screenH, false)
    end
end)

addEventHandler("onClientBrowserCreated", browser, function()
    setBrowserProperty(source, "transparency", true)
    loadBrowserURL(source, "http://mta/local/ui/index.html")
end)

addEventHandler("onClientBrowserDocumentReady", browser, function()
    browserReady = true
    outputDebugString("[4L]Speaker CEF: interface document ready.", 3)
    if panelOpen then
        runJS("window.openSpeaker("..tostring(activeSpeaker)..","..(toJSON(getFavorites()) or "[]")..")")
    end
end)

addEventHandler("onClientBrowserFailed", browser, function(url)
    outputDebugString("[4L]Speaker CEF: failed to load "..tostring(url), 1)
end)

addEventHandler("onClientBrowserConsole", browser, function(message, sourceURL, line)
    outputDebugString("[4L]Speaker CEF JS: "..tostring(message).." ("..tostring(sourceURL)..":"..tostring(line)..")", 2)
end)

addEvent("speaker:cefReady", true)
addEventHandler("speaker:cefReady", root, function()
    browserReady = true
    outputDebugString("[4L]Speaker CEF: JavaScript bridge ready.", 3)
    if panelOpen then
        runJS("window.openSpeaker("..tostring(activeSpeaker)..","..(toJSON(getFavorites()) or "[]")..")")
    end
end)

addEvent("onPlayerViewSpeakerManagment", true)
addEventHandler("onPlayerViewSpeakerManagment", root, function(current)
    if panelOpen then closePanel() else openPanel(current) end
end)

addEvent("BiadPanelSpeaker", true)
addEventHandler("BiadPanelSpeaker", localPlayer, function()
    -- Legacy purchase entry point now opens the same CEF interface.
    openPanel(activeSpeaker)
end)

addEvent("speaker:close", true)
addEventHandler("speaker:close", root, closePanel)

addEvent("speaker:preview", true)
addEventHandler("speaker:preview", root, function(url)
    if not panelOpen or type(url) ~= "string" or url == "" or #url > 2048 then return end
    if isElement(previewSound) then destroyElement(previewSound) end
    previewSound = playSound(url, false)
    if isElement(previewSound) then
        setSoundVolume(previewSound, 1)
        local encodedUrl = toJSON(url)
        runJS("window.setSpeakerPreviewResult(true,"..encodedUrl..")")
    else
        local encodedUrl = toJSON(url) or '""'
        local encodedMessage = toJSON("Audio URL could not be played. Use a direct audio stream URL.") or '""'
        runJS("window.setSpeakerPreviewResult(false,"..encodedUrl..","..encodedMessage..")")
    end
end)

addEvent("speaker:previewStop", true)
addEventHandler("speaker:previewStop", root, function()
    if isElement(previewSound) then destroyElement(previewSound) end
    previewSound = nil
end)

addEvent("speaker:create", true)
addEventHandler("speaker:create", root, function(url)
    if not panelOpen or type(url) ~= "string" or url == "" or #url > 2048 then return end
    if isElement(previewSound) then destroyElement(previewSound) end
    previewSound = nil
    triggerServerEvent("4L:Speaker:create", localPlayer, url)
end)

addEvent("speaker:result", true)
addEventHandler("speaker:result", root, function(ok, message)
    setSpeakerState(ok == true and message == "SPEAKER_CREATED")
    local text = ok and "Speaker ba movafaghiat sakhte shod." or tostring(message or "Sakht-e Speaker ba moshkel movajeh shod.")
    local encoded = toJSON(text) or '""'
    runJS("window.setSpeakerCreateResult("..tostring(ok == true)..","..encoded..")")
end)

addEvent("speaker:stop", true)
addEventHandler("speaker:stop", root, function()
    if not panelOpen then return end
    triggerServerEvent("onPlayerDestroySpeakerBox", localPlayer)
end)

addEvent("speaker:volume", true)
addEventHandler("speaker:volume", root, function(value)
    if not panelOpen then return end
    value = tonumber(value)
    if not value then return end
    volume = math.max(0, math.min(1, value))
    triggerServerEvent("onPlayerChangeSpeakerBoxVolume", localPlayer, volume)
end)

addEvent("4L:Speaker:favoriteAdd", true)
addEventHandler("4L:Speaker:favoriteAdd", root, function(rawText)
    if not panelOpen or type(rawText) ~= "string" or rawText == "" or #rawText > 16384 then return end
    if not ensureFavoritesFile() then
        runJS("window.speakerToast('Save file baz nemishavad.')")
        return
    end

    -- One pasted block may contain many URLs (one per line or separated by spaces).
    -- Persist each URL as its own XML node so the UI renders one row per link.
    local existing = {}
    for _, saved in ipairs(getFavorites()) do existing[saved] = true end

    local added, skipped, failed = 0, 0, false
    rawText = rawText:gsub("[\r\n\t]+", " ")
    for url in rawText:gmatch("%S+") do
        if #url > 2048 then
            skipped = skipped + 1
        elseif existing[url] then
            skipped = skipped + 1
        else
            local node = xmlCreateChild(xmlFile, "ses3d")
            if not node then
                failed = true
                outputDebugString("[4L]Speaker: xmlCreateChild failed while saving favorite", 1)
                break
            end
            xmlNodeSetAttribute(node, "ses3d", url)
            if not xmlSaveFile(xmlFile) then
                xmlDestroyNode(node)
                failed = true
                outputDebugString("[4L]Speaker: xmlSaveFile failed while saving favorite", 1)
                break
            end
            existing[url] = true
            added = added + 1
        end
    end

    pushFavorites()
    if failed then
        runJS("window.speakerToast('Zakhire yek ya chand link fail shod.')")
    elseif added > 0 then
        runJS("window.speakerToast('"..added.." link joda save shod.')")
    elseif skipped > 0 then
        runJS("window.speakerToast('Link jadid vojood nadarad ya ghablan save shode.')")
    else
        runJS("window.speakerToast('Link-e motabar vared kon.')")
    end
end)
addEvent("4L:Speaker:favoriteDelete", true)
addEventHandler("4L:Speaker:favoriteDelete", root, function(url)
    if not panelOpen or type(url) ~= "string" or url == "" or not ensureFavoritesFile() then return end
    outputDebugString("[4L]Speaker: favorite delete requested for "..tostring(url), 3)
    -- Also support deleting one URL from legacy XML nodes that contain
    -- several pasted links in a single attribute.
    local changed = false
    for _, node in ipairs(xmlNodeGetChildren(xmlFile) or {}) do
        if xmlNodeGetName(node) == "ses3d" then
            local value = xmlNodeGetAttribute(node, "ses3d") or ""
            local kept = {}
            local removed = false
            value = value:gsub("[\\r\\n\\t]+", " ")
            for saved in value:gmatch("%S+") do
                if saved == url then
                    removed = true
                else
                    kept[#kept+1] = saved
                end
            end
            if removed then
                if #kept == 0 then
                    xmlDestroyNode(node)
                else
                    xmlNodeSetAttribute(node, "ses3d", table.concat(kept, " "))
                end
                changed = true
                break
            end
        end
    end
    if changed then
        if not xmlSaveFile(xmlFile) then
            outputDebugString("[4L]Speaker: xmlSaveFile failed while deleting favorite", 1)
        end
        pushFavorites()
        outputDebugString("[4L]Speaker: favorite deleted: "..tostring(url), 3)
        runJS("window.speakerToast('Link hazf shod.')")
    else
        pushFavorites()
        runJS("window.speakerToast('Link peyda nashod.')")
    end
end)

addEvent("onPlayerStartSpeakerBoxSound", true)
addEventHandler("onPlayerStartSpeakerBoxSound", root, function(who, url, isCar, dimension, speakerObject)
    if not isElement(who) then return end
    if isElement(speakerSound[who]) then destroyElement(speakerSound[who]) end
    local x,y,z = getElementPosition(isElement(speakerObject) and speakerObject or who)
    local sound = playSound3D(tostring(url or ""), x,y,z, true)
    if not sound then
        outputDebugString("[4L]Speaker: playSound3D failed for "..getPlayerName(who).."; verify that the URL is a direct, supported audio stream.", 2)
        if who == localPlayer then runJS("window.speakerToast('Audio URL could not be played. Use a direct audio stream URL.')") end
        return
    end
    speakerSound[who] = sound
    setSoundVolume(sound, who == localPlayer and volume or 1)
    setSoundMinDistance(sound, 5)
    setSoundMaxDistance(sound, 25)
    setElementDimension(sound, tonumber(dimension) or getElementDimension(who))
    setElementInterior(sound, getElementInterior(who))
    if isElement(speakerObject) then
        attachElements(sound, speakerObject)
    elseif isCar then
        local car = getPedOccupiedVehicle(who)
        if isElement(car) then attachElements(sound, car, 0, 5, 1) end
    end
    if who == localPlayer then setSpeakerState(true) end
end)

addEvent("onPlayerDestroySpeakerBox", true)
addEventHandler("onPlayerDestroySpeakerBox", root, function(who)
    if isElement(speakerSound[who]) then destroyElement(speakerSound[who]) end
    speakerSound[who] = nil
    if who == localPlayer then setSpeakerState(false) end
end)

addEvent("onPlayerChangeSpeakerBoxVolumeC", true)
addEventHandler("onPlayerChangeSpeakerBoxVolumeC", root, function(who, value)
    local sound = speakerSound[who]
    if isElement(sound) then
        local newVolume = math.max(0, math.min(1, tonumber(value) or 1))
        setSoundVolume(sound, newVolume)
        if who == localPlayer then
            volume = newVolume
            runJS("document.getElementById('volume').value="..math.floor(newVolume*100)..";document.getElementById('volumeValue').textContent='"..math.floor(newVolume*100).."%';")
        end
    end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    ensureFavoritesFile()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if panelOpen then
        showCursor(false)
    end
    if isElement(previewSound) then destroyElement(previewSound) end
    previewSound = nil
    for _, sound in pairs(speakerSound) do
        if isElement(sound) then destroyElement(sound) end
    end
    if xmlFile then xmlUnloadFile(xmlFile) end
end)
