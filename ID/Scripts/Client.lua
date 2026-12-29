local cardBrowser
local browserReady = false
local cardVisible = false
local pendingCardData
local cardTimer

local CARD_WIDTH, CARD_HEIGHT = 1100, 620

local function pushCardData(data)
    pendingCardData = data
    if browserReady and isElement(cardBrowser) then
        executeBrowserJavascript(cardBrowser, "renderPlayerCard(" .. toJSON(data) .. ")")
    end
end

local function hidePlayerCard()
    cardVisible = false
    pendingCardData = nil
    if isTimer(cardTimer) then
        killTimer(cardTimer)
    end
    cardTimer = nil
end

function showPlayerInfo(playerName, pLevel, pReg, pSex, pID, playerFaction, skinID)
    if isTimer(cardTimer) then
        killTimer(cardTimer)
    end

    local avatarID = tonumber(skinID) or 0
    local avatarPath = "Files/Avatars/" .. tostring(avatarID) .. ".png"
    if not fileExists(avatarPath) then
        avatarPath = "Files/Avatars/0.png"
    end

    local data = {
        name = tostring(playerName or "Unknown"),
        level = tostring(pLevel or "?"),
        registered = tostring(pReg or "Unknown"),
        gender = tostring(pSex or "Unknown"),
        id = tostring(pID or "?"),
        faction = tostring(playerFaction or "Civilian"),
        avatar = avatarPath
    }

    if not isElement(cardBrowser) then
        outputDebugString("[ID] CEF browser is not available.", 1)
        return false
    end

    pushCardData(data)
    cardVisible = true
    cardTimer = setTimer(hidePlayerCard, 8000, 1)
    return true
end

addEvent("showPlayerInfo", true)
addEventHandler("showPlayerInfo", root, showPlayerInfo)

addEventHandler("onClientBrowserCreated", root, function()
    if source ~= cardBrowser then return end
    loadBrowserURL(cardBrowser, "http://mta/local/card.html")
end)

addEventHandler("onClientBrowserDocumentReady", root, function()
    if source ~= cardBrowser then return end
    browserReady = true
    if pendingCardData then
        executeBrowserJavascript(cardBrowser, "renderPlayerCard(" .. toJSON(pendingCardData) .. ")")
    end
end)

addEventHandler("onClientRender", root, function()
    if not cardVisible or not isElement(cardBrowser) then return end
    local sx, sy = guiGetScreenSize()
    local scale = math.min(sx / 1200, sy / 700, 1)
    local w, h = CARD_WIDTH * scale, CARD_HEIGHT * scale
    local x, y = (sx - w) / 2, (sy - h) / 2

    dxDrawRectangle(0, 0, sx, sy, tocolor(3, 7, 16, 185), true)
    dxDrawImage(x, y, w, h, cardBrowser, 0, 0, 0, tocolor(255, 255, 255, 255), true)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    cardBrowser = createBrowser(CARD_WIDTH, CARD_HEIGHT, true, true)
    if not isElement(cardBrowser) then
        outputDebugString("[ID] Failed to create CEF browser.", 1)
    end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    hidePlayerCard()
    if isElement(cardBrowser) then
        destroyElement(cardBrowser)
    end
    cardBrowser = nil
    browserReady = false
end)

bindKey("escape", "down", function()
    if cardVisible then
        hidePlayerCard()
    end
end)
