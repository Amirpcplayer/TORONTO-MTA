local cardVisible = false
local cardData = {}
local cardTimer
local browser
local browserReady = false
local browserWidth, browserHeight = 720, 420

local function hidePlayerCard()
    cardVisible = false
    if isTimer(cardTimer) then killTimer(cardTimer) end
    cardTimer = nil
    if isElement(browser) and browserReady then
        executeBrowserJavascript(browser, "window.hidePlayerCard && window.hidePlayerCard();")
    end
end

local function updateBrowserCard()
    if not (isElement(browser) and browserReady and cardData) then return end
    executeBrowserJavascript(browser, "window.setPlayerCard && window.setPlayerCard(" .. toJSON(cardData) .. ");")
end

function showPlayerInfo(playerName, pLevel, pReg, pSex, pID, playerFaction, skinID)
    if isTimer(cardTimer) then killTimer(cardTimer) end

    local avatarID = tonumber(skinID) or 0
    local avatarPath = "Files/Avatars/" .. tostring(avatarID) .. ".png"
    if not fileExists(avatarPath) then avatarID = 0 end

    cardData = {
        name = tostring(playerName or "Unknown"):gsub("#%x%x%x%x%x%x", ""),
        level = tostring(pLevel or "?"),
        registered = tostring(pReg or "?"),
        gender = tostring(pSex or "Unknown"),
        id = tostring(pID or "?"),
        faction = tostring(playerFaction or "Civilian"),
        skin = avatarID
    }

    cardVisible = true
    updateBrowserCard()
    cardTimer = setTimer(hidePlayerCard, 8000, 1)
    return true
end
addEvent("showPlayerInfo", true)
addEventHandler("showPlayerInfo", root, showPlayerInfo)

addEventHandler("onClientResourceStart", resourceRoot, function()
    local sx, sy = guiGetScreenSize()
    browser = createBrowser(browserWidth, browserHeight, true, true)
    if not browser then
        outputDebugString("[ID] ERROR: Could not create CEF browser for identity card.", 1)
        return
    end
    addEventHandler("onClientBrowserCreated", browser, function()
        loadBrowserURL(source, "http://mta/local/card.html")
    end)
    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        updateBrowserCard()
    end)
end)

addEventHandler("onClientRender", root, function()
    if not cardVisible or not (isElement(browser) and browserReady) then return end
    local sx, sy = guiGetScreenSize()
    local scale = math.min(sx / 900, sy / 620, 0.86)
    local w, h = browserWidth * scale, browserHeight * scale
    dxDrawImage((sx - w) / 2, (sy - h) / 2, w, h, browser, 0, 0, 0, tocolor(255, 255, 255, 255), true)
end)

bindKey("escape", "down", function()
    if cardVisible then hidePlayerCard() end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    hidePlayerCard()
    if isElement(browser) then destroyElement(browser) end
    browser = nil
    browserReady = false
end)
