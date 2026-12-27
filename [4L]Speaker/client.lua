-- [4L]Speaker - redesigned, lightweight DX interface and stable 3D audio.
local API = "http://www.youtubeinmp3.com/fetch/?video="
local screenW, screenH = guiGetScreenSize()
local panelW, panelH = 560, 390
local panelX, panelY = (screenW-panelW)/2, (screenH-panelH)/2
local panelMode = nil
local selectedFavorite = nil
local speakerSound = {}
local xmlFile
local volumeStep = 0.1
local editbox

local function chat(message, r, g, b)
    outputChatBox(message, r or 255, g or 255, b or 255, true)
end

local function notify(message, r, g, b)
    chat("#d94b55[Speaker] #ffffff"..message, r or 255, g or 255, b or 255)
end

local function loadFavorites()
    xmlFile = xmlLoadFile("favourite.xml")
    if not xmlFile then
        xmlFile = xmlCreateFile("favourite.xml", "favourites")
        if xmlFile then xmlSaveFile(xmlFile) end
    end
end

local function getFavorites()
    local items = {}
    if not xmlFile then return items end
    for _, node in ipairs(xmlNodeGetChildren(xmlFile) or {}) do
        local value = xmlNodeGetAttribute(node, "ses3d")
        if value and value ~= "" then items[#items+1] = value end
    end
    return items
end

local function closePanel()
    panelMode = nil
    if isElement(editbox) then guiSetVisible(editbox, false) end
    showCursor(false)
    guiSetInputMode("allow_binds")
end

local function openPanel(mode)
    panelMode = mode
    showCursor(true)
    if mode == "manage" then
        guiSetVisible(editbox, true)
        guiSetPosition(editbox, panelX+25, panelY+105, false)
        guiSetSize(editbox, panelW-50, 34, false)
        guiBringToFront(editbox)
        guiSetInputMode("no_binds_when_editing")
    else
        if isElement(editbox) then guiSetVisible(editbox, false) end
        guiSetInputMode("allow_binds")
    end
end

local function roundedButton(x, y, w, h, label, active)
    dxDrawRectangle(x, y, w, h, active and tocolor(190,48,61,245) or tocolor(43,49,61,245))
    dxDrawText(label, x, y, x+w, y+h, tocolor(245,247,250), 1, "default-bold", "center", "center")
end

local function drawPanel()
    if not panelMode then return end
    dxDrawRectangle(0, 0, screenW, screenH, tocolor(0,0,0,145))
    dxDrawRectangle(panelX, panelY, panelW, panelH, tocolor(18,22,30,250))
    dxDrawRectangle(panelX, panelY, panelW, 5, tocolor(205,55,68,255))
    dxDrawText("4L  /  SPEAKER SYSTEM", panelX+24, panelY+20, panelX+panelW-24, panelY+55, tocolor(248,249,252), 1.25, "default-bold", "left", "center")
    dxDrawText(panelMode == "buy" and "Purchase a speaker subscription" or "Manage your personal 3D speaker", panelX+24, panelY+58, panelX+panelW-24, panelY+86, tocolor(155,165,180), 1, "default", "left", "center")
    if panelMode == "buy" then
        dxDrawText("Unlock the speaker system and play audio in your surroundings.", panelX+28, panelY+135, panelX+panelW-28, panelY+205, tocolor(225,229,235), 1.1, "default", "center", "center", true, true)
        roundedButton(panelX+35, panelY+270, 230, 58, "BUY SPEAKER", true)
        roundedButton(panelX+295, panelY+270, 230, 58, "CLOSE", false)
    else
        dxDrawText("AUDIO URL", panelX+25, panelY+86, panelX+200, panelY+103, tocolor(155,165,180), 0.85, "default-bold", "left", "center")
        roundedButton(panelX+25, panelY+153, 160, 42, "CREATE / PLAY", true)
        roundedButton(panelX+195, panelY+153, 105, 42, "STOP", false)
        roundedButton(panelX+310, panelY+153, 105, 42, "VOL -", false)
        roundedButton(panelX+425, panelY+153, 110, 42, "VOL +", false)
        dxDrawText("FAVORITES", panelX+25, panelY+211, panelX+250, panelY+235, tocolor(155,165,180), 0.9, "default-bold", "left", "center")
        local favorites = getFavorites()
        for i=1, math.min(#favorites, 4) do
            local y = panelY+239+(i-1)*27
            dxDrawRectangle(panelX+25, y, panelW-50, 24, selectedFavorite == i and tocolor(75,82,99,240) or tocolor(31,37,47,240))
            dxDrawText(favorites[i], panelX+34, y, panelX+panelW-34, y+24, tocolor(220,225,233), 0.85, "default", "left", "center", true, false)
        end
        roundedButton(panelX+25, panelY+350, 160, 28, "SAVE URL", false)
        roundedButton(panelX+195, panelY+350, 160, 28, "DELETE SELECTED", false)
        roundedButton(panelX+425, panelY+350, 110, 28, "CLOSE", false)
    end
end
addEventHandler("onClientRender", root, drawPanel)

local function pointIn(x,y,w,h,mx,my)
    return mx >= x and mx <= x+w and my >= y and my <= y+h
end

local function changeVolume(delta)
    local sound = speakerSound[localPlayer]
    if not isElement(sound) then notify("Aval speaker-e shoma peyda nashod.",255,190,70) return end
    local current = getSoundVolume(sound) or 1
    local nextVolume = math.max(0, math.min(1, math.floor((current+delta)*100+0.5)/100))
    triggerServerEvent("onPlayerChangeSpeakerBoxVolume", localPlayer, nextVolume)
    notify("Volume: "..math.floor(nextVolume*100).."%",120,220,150)
end

addEventHandler("onClientClick", root, function(button, state, mx, my)
    if not panelMode or button ~= "left" or state ~= "down" then return end
    if panelMode == "buy" then
        if pointIn(panelX+35,panelY+270,230,58,mx,my) then
            triggerServerEvent("BefroshSpeaker", localPlayer)
            closePanel()
        elseif pointIn(panelX+295,panelY+270,230,58,mx,my) then closePanel() end
        return
    end

    if pointIn(panelX+25,panelY+153,160,42,mx,my) then
        local url = guiGetText(editbox)
        if url == "" then notify("Lotfan URL ra vared konid.",255,100,100) return end
        triggerServerEvent("onPlayerPlaceSpeakerBox", localPlayer, url, isPedInVehicle(localPlayer))
    elseif pointIn(panelX+195,panelY+153,105,42,mx,my) then
        triggerServerEvent("onPlayerDestroySpeakerBox", localPlayer)
    elseif pointIn(panelX+310,panelY+153,105,42,mx,my) then
        changeVolume(-volumeStep)
    elseif pointIn(panelX+425,panelY+153,110,42,mx,my) then
        changeVolume(volumeStep)
    elseif pointIn(panelX+25,panelY+350,160,28,mx,my) then
        local url = guiGetText(editbox)
        if url == "" or not xmlFile then return end
        local node = xmlCreateChild(xmlFile, "ses3d")
        xmlNodeSetAttribute(node, "ses3d", url)
        xmlSaveFile(xmlFile)
        notify("URL be favorites ezafe shod.",120,220,150)
    elseif pointIn(panelX+195,panelY+350,160,28,mx,my) then
        if not xmlFile or not selectedFavorite then return end
        local node = xmlFindChild(xmlFile, "ses3d", selectedFavorite-1)
        if node then xmlDestroyNode(node) xmlSaveFile(xmlFile) end
        selectedFavorite = nil
    elseif pointIn(panelX+425,panelY+350,110,28,mx,my) then
        closePanel()
    else
        for i=1, math.min(#getFavorites(),4) do
            local y = panelY+239+(i-1)*27
            if pointIn(panelX+25,y,panelW-50,24,mx,my) then
                selectedFavorite = i
                guiSetText(editbox, getFavorites()[i] or "")
                break
            end
        end
    end
end)

addEventHandler("onClientKey", root, function(key, press)
    if press and key == "escape" and panelMode then
        closePanel()
        cancelEvent()
    end
end)

addEvent("BiadPanelSpeaker", true)
addEventHandler("BiadPanelSpeaker", localPlayer, function()
    openPanel("buy")
end)

addEvent("onPlayerViewSpeakerManagment", true)
addEventHandler("onPlayerViewSpeakerManagment", root, function(current)
    if panelMode then closePanel() else
        guiSetText(editbox, "")
        selectedFavorite = nil
        openPanel("manage")
    end
end)

addEvent("onPlayerStartSpeakerBoxSound", true)
addEventHandler("onPlayerStartSpeakerBoxSound", root, function(who, url, isCar, dimension, speakerObject)
    if not isElement(who) then return end
    if isElement(speakerSound[who]) then destroyElement(speakerSound[who]) end
    local soundURL = tostring(url or "")
    if getElementData(who, "YouTubeMod") == true then soundURL = API..soundURL end
    local x,y,z = getElementPosition(isElement(speakerObject) and speakerObject or who)
    local sound = playSound3D(soundURL, x,y,z, true)
    if not sound then
        outputDebugString("[4L]Speaker: playSound3D failed for "..getPlayerName(who).."; check the audio URL/codec and remote URL access.", 2)
        return
    end
    speakerSound[who] = sound
    setSoundVolume(sound, 1)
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
end)

addEvent("onPlayerDestroySpeakerBox", true)
addEventHandler("onPlayerDestroySpeakerBox", root, function(who)
    if isElement(speakerSound[who]) then destroyElement(speakerSound[who]) end
    speakerSound[who] = nil
end)

addEvent("onPlayerChangeSpeakerBoxVolumeC", true)
addEventHandler("onPlayerChangeSpeakerBoxVolumeC", root, function(who, volume)
    local sound = speakerSound[who]
    if isElement(sound) then setSoundVolume(sound, math.max(0, math.min(1, tonumber(volume) or 1))) end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    loadFavorites()
    editbox = guiCreateEdit(0,0,100,30,"",false)
    guiSetVisible(editbox,false)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isElement(editbox) then destroyElement(editbox) end
    if xmlFile then xmlUnloadFile(xmlFile) end
    for _, sound in pairs(speakerSound) do if isElement(sound) then destroyElement(sound) end end
end)
