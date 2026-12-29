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

function showPlayerInfo(data)
    if isTimer(cardTimer) then killTimer(cardTimer) end
    if type(data) ~= "table" then
        outputDebugString("[ID] Invalid player-card payload received.", 2)
        return false
    end

    local currentSkin = tonumber(data.skin)
    local savedSkin = tonumber(data.savedSkin)
    local avatarID = currentSkin
    if not avatarID or not fileExists("Files/Avatars/" .. tostring(avatarID) .. ".png") then
        avatarID = savedSkin
    end
    if not avatarID or not fileExists("Files/Avatars/" .. tostring(avatarID) .. ".png") then
        avatarID = "None"
    end

    cardData = {
        name = tostring(data.name or "Unknown"):gsub("#%x%x%x%x%x%x", ""),
        level = tostring(data.level or data.levelPlayer or "?"),
        registered = tostring(data.registered or "?"),
        gender = tostring(data.gender or "Unknown"),
        id = tostring(data.id or "?"),
        faction = tostring(data.faction or "Civilian"),
        skin = avatarID,
        skinID = tostring(currentSkin or savedSkin or "?")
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
