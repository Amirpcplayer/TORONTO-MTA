local cardVisible = false
local cardData = {}
local cardTimer
local cardSession = 0
local cardShownAt = 0
local cardDuration = 8000
local cardAnimatingOut = false
local browser
local browserReady = false
local browserWidth, browserHeight = 1440, 840
local pendingCardData = nil
local browserRetryTimer = nil
local function reportIDDiagnostic(stage, details)
    triggerServerEvent("id:clientDiagnostic", resourceRoot, tostring(stage), tostring(details or ""))
end

local function hidePlayerCard(expectedSession)
    if expectedSession and expectedSession ~= cardSession then return false end
    cardSession = cardSession + 1
    cardVisible = false
    cardAnimatingOut = false
    if isTimer(cardTimer) then killTimer(cardTimer) end
    cardTimer = nil
    if isElement(browser) then
        executeBrowserJavascript(browser, "if(typeof window.hidePlayerCard === 'function'){window.hidePlayerCard();}")
        setBrowserRenderingPaused(browser, true)
    end
    return true
end

local function clientIDLog(stage, details, level)
    outputDebugString("[ID-SOURCE-CLIENT]["..tostring(stage).."] "..tostring(details or ""), level or 3)
end

local function updateBrowserCard(attempt)
    attempt = tonumber(attempt) or 1
    if not (isElement(browser) and browserReady and type(pendingCardData) == "table") then
        clientIDLog("CARD_UPDATE_WAIT", "browser="..tostring(isElement(browser)).." ready="..tostring(browserReady), 2)
        if pendingCardData and attempt < 30 then
            if isTimer(browserRetryTimer) then killTimer(browserRetryTimer) end
            browserRetryTimer = setTimer(function() updateBrowserCard(attempt + 1) end, 250, 1)
        end
        return false
    end
    local json = toJSON(pendingCardData)
    if not json then reportIDDiagnostic("CARD_JSON_FAILED", "toJSON returned nil"); return false end
    local js = "if(typeof window.setPlayerCard === 'function'){window.setPlayerCard("..json..",8000);true;}else{false;}"
    local result = executeBrowserJavascript(browser, js)
    clientIDLog("CARD_UPDATE_JS", "executeBrowserJavascript="..tostring(result).." payload="..json, result and 3 or 1)
    reportIDDiagnostic("CARD_JS_SENT", "executeBrowserJavascript="..tostring(result).." payload="..json)
    if not result and attempt < 30 then
        if isTimer(browserRetryTimer) then killTimer(browserRetryTimer) end
        browserRetryTimer = setTimer(function() updateBrowserCard(attempt + 1) end, 250, 1)
    end
    return result
end
function showPlayerInfo(data)
    cardSession = cardSession + 1
    local thisSession = cardSession
    if isTimer(cardTimer) then killTimer(cardTimer) end
    if type(data) ~= "table" then
        clientIDLog("INVALID_PAYLOAD", "type="..type(data), 1)
        return false
    end
    clientIDLog("EVENT_RECEIVED", "showPlayerInfo payload="..toJSON(data), 3)
    reportIDDiagnostic("EVENT_RECEIVED", "payload="..tostring(toJSON(data)))
    if data.name == nil and type(data[1]) == "table" then
        data = data[1]
        clientIDLog("PAYLOAD_NORMALIZED", "unwrapped one-item wrapper", 3)
        reportIDDiagnostic("PAYLOAD_NORMALIZED", "unwrapped one-item wrapper")
    end
    if type(data) ~= "table" or data.name == nil then
        clientIDLog("PAYLOAD_INVALID_SHAPE", "expected named object", 1)
        reportIDDiagnostic("PAYLOAD_INVALID_SHAPE", "expected named object")
        return false
    end

    local currentSkin = tonumber(data.skin)
    local savedSkin = tonumber(data.savedSkin)

    -- Model 0 is often a temporary/default CJ model during spawn hand-off.
    -- Prefer the account's saved skin in that case instead of showing 0.png.
    local avatarID
    if currentSkin and currentSkin > 0
        and fileExists("Files/Avatars/" .. tostring(currentSkin) .. ".png") then
        avatarID = currentSkin
    elseif savedSkin and savedSkin > 0
        and fileExists("Files/Avatars/" .. tostring(savedSkin) .. ".png") then
        avatarID = savedSkin
    elseif currentSkin and fileExists("Files/Avatars/" .. tostring(currentSkin) .. ".png") then
        avatarID = currentSkin
    else
        avatarID = "None"
    end

    cardData = {
        name = tostring(data.name or "Unknown"):gsub("#%x%x%x%x%x%x", ""),
        level = tostring(data.level or data.levelPlayer or "?"),
        registered = tostring(data.registered or "?"),
        gender = tostring(data.gender or "Unknown"),
        reff = tostring(data.reff or data.referral or "?"),
        id = tostring(data.id or "?"),
        faction = tostring(data.faction or "Civilian"),
        skin = avatarID,
        skinID = tostring(currentSkin or savedSkin or "?")
    }

    cardVisible = true
    cardAnimatingOut = false
    cardShownAt = getTickCount()
    cardDuration = 8000
    if isElement(browser) then setBrowserRenderingPaused(browser, false) end
    pendingCardData = cardData
    clientIDLog("CARD_DATA_READY", "name="..tostring(cardData.name).." level="..tostring(cardData.level)
        .." skinID="..tostring(cardData.skinID).." avatar="..tostring(avatarID)
        .." exists="..tostring(fileExists("Files/Avatars/"..tostring(avatarID)..".png"))
        .." browserReady="..tostring(browserReady), 3)
    reportIDDiagnostic("CARD_DATA_READY", "name="..tostring(cardData.name).." level="..tostring(cardData.level)
        .." skinID="..tostring(cardData.skinID).." avatar="..tostring(avatarID))
    updateBrowserCard(1)
    cardTimer = setTimer(function()
        if thisSession == cardSession then
            hidePlayerCard(thisSession)
        end
    end, 8000, 1)
    return true
end
addEvent("showPlayerInfo", true)
addEventHandler("showPlayerInfo", root, showPlayerInfo)

addEventHandler("onClientResourceStart", resourceRoot, function()
    outputDebugString("[ID-DEBUG][CLIENT] ID resource started.", 3)
    reportIDDiagnostic("CLIENT_BOOT", "ID client script started")
    local sx, sy = guiGetScreenSize()
    browser = createBrowser(browserWidth, browserHeight, true, true)
    if not browser then
        clientIDLog("BROWSER_CREATE_FAILED", "createBrowser returned false", 1)
        return
    end
    clientIDLog("BROWSER_CREATE_REQUESTED", "element created; waiting for onClientBrowserCreated", 3)
    addEventHandler("onClientBrowserCreated", browser, function()
        outputDebugString("[ID-DEBUG][CLIENT] CEF browser created; loading card.html.", 3)
        local ok = loadBrowserURL(source, "http://mta/local/card.html")
        clientIDLog("BROWSER_URL", "loadBrowserURL result="..tostring(ok), ok and 3 or 1)
        reportIDDiagnostic("BROWSER_URL", "loadBrowserURL result="..tostring(ok))
    end)
    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        setBrowserRenderingPaused(browser, true)
        clientIDLog("BROWSER_DOCUMENT_READY", "card.html loaded successfully; paused while hidden", 3)
        reportIDDiagnostic("BROWSER_DOCUMENT_READY", "card.html loaded")
        updateBrowserCard(1)
    end)
    addEventHandler("onClientBrowserLoadingFailed", browser, function(url, errorCode, errorDescription)
        clientIDLog("BROWSER_LOADING_FAILED", "url="..tostring(url)
            .." code="..tostring(errorCode).." description="..tostring(errorDescription), 1)
        reportIDDiagnostic("BROWSER_LOADING_FAILED", "url="..tostring(url).." code="..tostring(errorCode).." description="..tostring(errorDescription))
    end)
end)

addEvent("id:cefReady", true)
addEventHandler("id:cefReady", root, function()
    browserReady = true
    clientIDLog("CEF_HANDSHAKE", "card.html JavaScript bridge is ready", 3)
    reportIDDiagnostic("CEF_HANDSHAKE", "card.html JavaScript bridge ready")
    updateBrowserCard(1)
end)

addEvent("id:cefRendered", true)
addEventHandler("id:cefRendered", root, function(fields, skin)
    clientIDLog("CEF_RENDERED", "fields="..tostring(fields).." skin="..tostring(skin), 3)
    reportIDDiagnostic("CEF_RENDERED", "fields="..tostring(fields).." skin="..tostring(skin))
end)

addEvent("id:browserDebug", true)
addEventHandler("id:browserDebug", root, function(message)
    clientIDLog("CEF_DEBUG", tostring(message), 2)
    reportIDDiagnostic("CEF_DEBUG", tostring(message))
end)

addEvent("id:debugClient", true)
addEventHandler("id:debugClient", resourceRoot, function(info)
    local avatar = cardData and cardData.skin
    local avatarPath = "Files/Avatars/"..tostring(avatar)..".png"
    local nonePath = "Files/Avatars/None.png"
    clientIDLog("DIAGNOSTIC_REPLY", "target="..tostring(info and info.target)
        .." serverPayload="..toJSON(info and info.serverPayload or {})
        .." browserReady="..tostring(browserReady)
        .." browserElement="..tostring(isElement(browser))
        .." cardVisible="..tostring(cardVisible)
        .." avatar="..tostring(avatar)
        .." avatarFileExists="..tostring(fileExists(avatarPath))
        .." NoneFileExists="..tostring(fileExists(nonePath)), 3)
end)

addEventHandler("onClientRender", root, function()
    if not cardVisible or not (isElement(browser) and browserReady) then return end
    local sx, sy = guiGetScreenSize()
    local scale = math.min(sx / 1800, sy / 1050, 0.43)
    local w, h = browserWidth * scale, browserHeight * scale
    local elapsed = getTickCount() - cardShownAt
    local openProgress = math.min(1, math.max(0, elapsed / 220))
    -- Smoothstep easing is calculated once per frame by MTA, not inside CEF.
    local eased = openProgress * openProgress * (3 - 2 * openProgress)
    local alpha = math.floor(255 * eased)
    local yOffset = (1 - eased) * 18 * scale
    local x, y = (sx - w) / 2, (sy - h) / 2 + yOffset
    dxDrawImage(x, y, w, h, browser, 0, 0, 0, tocolor(255, 255, 255, alpha), true)

    -- Native MTA timer bar: no CEF animation, layout or per-frame JavaScript.
    local cardX = x + 30 * scale
    local cardY = y + 40 * scale
    local trackX = cardX + 68 * scale
    local trackY = cardY + 714 * scale
    local trackW = 1244 * scale
    local trackH = 12 * scale
    local remaining = math.max(0, 1 - elapsed / cardDuration)
    dxDrawRectangle(trackX, trackY, trackW, trackH, tocolor(112, 164, 190, math.floor(42 * eased)), true)
    dxDrawRectangle(trackX, trackY, trackW * remaining, trackH, tocolor(75, 211, 245, math.floor(235 * eased)), true)
end)

bindKey("escape", "down", function()
    if cardVisible then hidePlayerCard() end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    hidePlayerCard()
    if isTimer(browserRetryTimer) then killTimer(browserRetryTimer) end
    browserRetryTimer = nil
    pendingCardData = nil
    if isElement(browser) then destroyElement(browser) end
    browser = nil
    browserReady = false
end)
