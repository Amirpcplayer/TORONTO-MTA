-- [TOM]Speaker - CEF UI bridge and 3D audio client.
local screenW, screenH = guiGetScreenSize()
local browserGUI = guiCreateBrowser(0, 0, screenW, screenH, true, true, false)
local browser = guiGetBrowser(browserGUI)
local browserReady, panelOpen = false, false
local speakerSound = {}
local xmlFile

-- One-time global rollout reset: each player's local favorites file is cleared
-- the first time this resource version starts on their client.
local FAVORITES_RESET_MARKER = "favorites_reset_20261227.flag"
local function resetOldFavoritesOnce()
    if fileExists(FAVORITES_RESET_MARKER) then return end

    if fileExists("favourite.xml") then
        local oldFile = xmlLoadFile("favourite.xml")
        if not oldFile then
            outputDebugString("[TOM]Speaker: favorite reset postponed; favourite.xml could not be opened", 2)
            return
        end

        local changed = false
        for _, node in ipairs(xmlNodeGetChildren(oldFile) or {}) do
            if xmlNodeGetName(node) == "ses3d" then
                xmlDestroyNode(node)
                changed = true
            end
        end

        if changed and not xmlSaveFile(oldFile) then
            xmlUnloadFile(oldFile)
            outputDebugString("[TOM]Speaker: favorite reset failed while saving favourite.xml", 1)
            return
        end
        xmlUnloadFile(oldFile)
    end

    local marker = fileCreate(FAVORITES_RESET_MARKER)
    if marker then
        fileWrite(marker, "done")
        fileClose(marker)
        outputDebugString("[TOM]Speaker: previous saved favorites cleared once for this client", 3)
    else
        outputDebugString("[TOM]Speaker: could not create one-time favorite reset marker", 2)
    end
end
addEventHandler("onClientResourceStart", resourceRoot, resetOldFavoritesOnce)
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
        outputDebugString("[TOM]Speaker: could not load/create favourite.xml", 1)
        return false
    end
    return true
end

local function getFavorites()
    local result, usedIds, seenText = {}, {}, {}
    if not ensureFavoritesFile() then return result end
    -- One visible card per unique saved value. Clean up duplicate legacy
    -- nodes so a deleted value can be saved again without stale duplicates.
    local index, changed = 0, false
    for _, node in ipairs(xmlNodeGetChildren(xmlFile) or {}) do
        if xmlNodeGetName(node) == "ses3d" then
            local value = xmlNodeGetAttribute(node, "ses3d")
            -- Repair legacy values accidentally stored as "favorite_ID,URL".
            if value then
                local legacyId, cleanValue = value:match("^(favorite_[^,]+),(.+)$")
                if legacyId and cleanValue and cleanValue ~= "" then
                    value = cleanValue
                    xmlNodeSetAttribute(node, "ses3d", value)
                    local storedId = xmlNodeGetAttribute(node, "id")
                    if not storedId or storedId == "" then
                        xmlNodeSetAttribute(node, "id", legacyId)
                    end
                    changed = true
                end
            end
            if not value or value == "" then
                xmlDestroyNode(node)
                changed = true
            elseif seenText[value] then
                xmlDestroyNode(node)
                changed = true
            else
                index = index + 1
                seenText[value] = true
                local id = xmlNodeGetAttribute(node, "id")
                if not id or id == "" or usedIds[id] then
                    id = "favorite_" .. tostring(index) .. "_" .. tostring(getTickCount())
                    while usedIds[id] do id = id .. "_x" end
                    xmlNodeSetAttribute(node, "id", id)
                    changed = true
                end
                usedIds[id] = true
                -- Use a numeric array for maximum compatibility with MTA toJSON/CEF.
                result[#result+1] = { id = id, text = value, name = xmlNodeGetAttribute(node, "name") or "" }
            end
        end
    end
    if changed then xmlSaveFile(xmlFile) end
    return result
end

local function encodeFavorites(list)
    local encodedItems = {}
    for _, item in ipairs(list or {}) do
        local id = tostring(item.id or item[1] or "")
        local value = tostring(item.text or item[2] or "")
        local encodedId = toJSON(id)
        local encodedValue = toJSON(value)
        local encodedName = toJSON(tostring(item.name or ""))
        if encodedId and encodedValue and encodedName then
            encodedItems[#encodedItems + 1] = '{"id":' .. encodedId .. ',"text":' .. encodedValue .. ',"name":' .. encodedName .. '}'
        end
    end
    return "[" .. table.concat(encodedItems, ",") .. "]"
end

local function pushFavorites()
    local json = encodeFavorites(getFavorites())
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
        runJS("window.openSpeaker("..tostring(current == true)..","..(encodeFavorites(getFavorites()) or "[]")..")")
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
    outputDebugString("[TOM]Speaker CEF: interface document ready.", 3)
    if panelOpen then
        runJS("window.openSpeaker("..tostring(activeSpeaker)..","..(encodeFavorites(getFavorites()) or "[]")..")")
    end
end)

addEventHandler("onClientBrowserFailed", browser, function(url)
    outputDebugString("[TOM]Speaker CEF: failed to load "..tostring(url), 1)
end)

addEventHandler("onClientBrowserConsole", browser, function(message, sourceURL, line)
    outputDebugString("[TOM]Speaker CEF JS: "..tostring(message).." ("..tostring(sourceURL)..":"..tostring(line)..")", 2)
end)

addEvent("speaker:cefReady", true)
addEventHandler("speaker:cefReady", root, function()
    browserReady = true
    outputDebugString("[TOM]Speaker CEF: JavaScript bridge ready.", 3)
    if panelOpen then
        runJS("window.openSpeaker("..tostring(activeSpeaker)..","..(encodeFavorites(getFavorites()) or "[]")..")")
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

addEvent("speaker:favoritesRendered", true)
addEventHandler("speaker:favoritesRendered", root, function(receivedCount, normalizedCount, renderedCount, expectedFound)
    outputDebugString("[TOM]Speaker DEBUG: CEF favorites rendered; received=" .. tostring(receivedCount) .. "; normalized=" .. tostring(normalizedCount) .. "; DOM=" .. tostring(renderedCount) .. "; expectedFound=" .. tostring(expectedFound), 3)
end)

addEvent("4L:Speaker:favoriteAdd", true)
addEventHandler("4L:Speaker:favoriteAdd", root, function(rawText, rawName)
    if not panelOpen or type(rawText) ~= "string" or rawText == "" or #rawText > 16384 then return end
    local favoriteName = type(rawName) == "string" and rawName:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if #favoriteName > 100 then favoriteName = favoriteName:sub(1, 100) end
    if not ensureFavoritesFile() then
        runJS("window.speakerToast('Save file baz nemishavad.')")
        return
    end

    -- Save the entire field as one item, regardless of whether it is a URL
    -- or ordinary text containing spaces and line breaks.
    local value = rawText:gsub("^%s+", ""):gsub("%s+$", "")
    if value == "" then
        runJS("window.speakerToast('Matn ya link vared kon.')")
        return
    end

    local currentFavorites = getFavorites()
    if favoriteName ~= "" then
        local wantedName = favoriteName:lower()
        for _, saved in ipairs(currentFavorites) do
            local existingName = tostring(saved.name or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if saved.text ~= value and existingName ~= "" and existingName:lower() == wantedName then
                outputDebugString("[TOM]Speaker: duplicate favorite name rejected; name=" .. favoriteName, 3)
                local encodedMessage = toJSON("In esm ghablan baraye yek music-e digar estefade shode. Yek esm-e digar entekhab kon.") or '""'
                runJS("window.speakerToast(" .. encodedMessage .. ")")
                return
            end
        end
    end
    for _, saved in ipairs(currentFavorites) do
        if saved.text == value then
            outputDebugString("[TOM]Speaker DEBUG: duplicate favorite detected in XML; count=" .. tostring(#currentFavorites) .. "; payloadValueLength=" .. tostring(#value), 3)
            if favoriteName ~= "" then
                for _, savedNode in ipairs(xmlNodeGetChildren(xmlFile) or {}) do
                    if xmlNodeGetName(savedNode) == "ses3d" and (xmlNodeGetAttribute(savedNode, "ses3d") or "") == value then
                        xmlNodeSetAttribute(savedNode, "name", favoriteName)
                        break
                    end
                end
                xmlSaveFile(xmlFile)
                currentFavorites = getFavorites()
            end
            local json = encodeFavorites(currentFavorites)
            if json then
                local encodedValue = toJSON(value)
                if encodedValue then
                    runJS("window.setSpeakerFavorites("..json..",'In item ghablan save shode.',"..encodedValue..")")
                else
                    runJS("window.speakerToast('Link JSON nashod.')")
                end
            else
                runJS("window.speakerToast('List-e save ha load nashod.')")
            end
            return
        end
    end

    local node = xmlCreateChild(xmlFile, "ses3d")
    if not node then
        outputDebugString("[TOM]Speaker: xmlCreateChild failed while saving favorite", 1)
        runJS("window.speakerToast('Zakhire link fail shod.')")
        return
    end
    xmlNodeSetAttribute(node, "ses3d", value)
    if favoriteName ~= "" then xmlNodeSetAttribute(node, "name", favoriteName) end
    xmlNodeSetAttribute(node, "id", "favorite_" .. tostring(getTickCount()) .. "_" .. tostring(#(xmlNodeGetChildren(xmlFile) or {})))
    if not xmlSaveFile(xmlFile) then
        xmlDestroyNode(node)
        outputDebugString("[TOM]Speaker: xmlSaveFile failed while saving favorite", 1)
        runJS("window.speakerToast('Zakhire link fail shod.')")
        return
    end

    local updatedFavorites = getFavorites()
    local savedFound = false
    for _, saved in ipairs(updatedFavorites) do
        if saved.text == value then savedFound = true break end
    end
    local json = encodeFavorites(updatedFavorites)
    outputDebugString("[TOM]Speaker: favorite save verification; found=" .. tostring(savedFound) .. "; total=" .. tostring(#updatedFavorites) .. "; json=" .. tostring(json ~= nil), savedFound and 3 or 1)
    if savedFound and json then
        local encodedValue = toJSON(value)
        if encodedValue then
            runJS("window.setSpeakerFavorites("..json..",'Item save shod va be list ezafe shod.',"..encodedValue..")")
        else
            runJS("window.speakerToast('Link JSON nashod.')")
        end
    else
        runJS("window.speakerToast('Save anjam nashod. Console MTA ra check kon.')")
    end
end)
addEvent("4L:Speaker:favoriteDelete", true)
addEventHandler("4L:Speaker:favoriteDelete", root, function(itemId, itemText)
    if not panelOpen or type(itemId) ~= "string" or itemId == "" or not ensureFavoritesFile() then return end
    if type(itemText) ~= "string" then itemText = "" end
    outputDebugString("[TOM]Speaker: favorite delete requested id=" .. itemId, 3)

    local removed, children = false, xmlNodeGetChildren(xmlFile) or {}
    -- Remove every exact copy of this saved text, not just its first XML node.
    -- This clears legacy duplicate entries that could block a future save.
    for _, node in ipairs(children) do
        if xmlNodeGetName(node) == "ses3d" then
            local id = xmlNodeGetAttribute(node, "id")
            local value = xmlNodeGetAttribute(node, "ses3d") or ""
            if id == itemId or (itemText ~= "" and value == itemText) then
                xmlDestroyNode(node)
                removed = true
            end
        end
    end

    if removed then
        if not xmlSaveFile(xmlFile) then
            outputDebugString("[TOM]Speaker: xmlSaveFile failed while deleting favorite item", 1)
            pushFavorites()
            runJS("window.speakerToast('Hazf item az file fail shod.')")
            return
        end
        local remaining = getFavorites()
        local json = encodeFavorites(remaining)
        if json then runJS("window.setSpeakerFavorites("..json..")") end
        outputDebugString("[TOM]Speaker: favorite item fully deleted; remaining=" .. tostring(#remaining), 3)
        runJS("window.speakerToast('Item kamelan hazf shod. Dobare mitooni save koni.')")
    else
        pushFavorites()
        runJS("window.speakerToast('Item peyda nashod; list refresh shod.')")
    end
end)

addEvent("onPlayerStartSpeakerBoxSound", true)
addEventHandler("onPlayerStartSpeakerBoxSound", root, function(who, url, isCar, dimension, speakerObject)
    if not isElement(who) then return end
    if isElement(speakerSound[who]) then destroyElement(speakerSound[who]) end

    -- Vehicle mode must never display or attach to a physical speaker object.
    -- This defensive cleanup also handles stale/legacy server event payloads.
    local vehicle = isCar and getPedOccupiedVehicle(who) or false
    if isCar and isElement(speakerObject) then
        destroyElement(speakerObject)
        speakerObject = false
        outputDebugString("[TOM]Speaker: blocked an unexpected physical object in vehicle mode.", 2)
    end

    local anchor = isCar and (isElement(vehicle) and vehicle or who)
        or (isElement(speakerObject) and speakerObject or who)
    local x,y,z = getElementPosition(anchor)
    local sound = playSound3D(tostring(url or ""), x,y,z, true)
    if not sound then
        outputDebugString("[TOM]Speaker: playSound3D failed for "..getPlayerName(who).."; verify that the URL is a direct, supported audio stream.", 2)
        if who == localPlayer then runJS("window.speakerToast('Audio URL could not be played. Use a direct audio stream URL.')") end
        return
    end
    speakerSound[who] = sound
    setSoundVolume(sound, who == localPlayer and volume or 1)
    setSoundMinDistance(sound, 5)
    setSoundMaxDistance(sound, 25)
    setElementDimension(sound, tonumber(dimension) or getElementDimension(who))
    setElementInterior(sound, getElementInterior(who))

    if isCar then
        if isElement(vehicle) then
            attachElements(sound, vehicle, 0, 0, 0)
        end
    elseif isElement(speakerObject) then
        attachElements(sound, speakerObject)
    end

    outputDebugString("[TOM]Speaker: playback mode="..(isCar and "vehicle-audio-only" or "on-foot-physical").."; physicalObject="..tostring(isElement(speakerObject)), 3)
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
