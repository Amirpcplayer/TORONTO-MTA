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
    -- Browser normalization notices are informational, not errors.
    -- Keep them at debug level and avoid forwarding routine CEF chatter to server diagnostics.
    clientIDLog("CEF_DEBUG", tostring(message), 3)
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

    -- Premium timer: CEF draws only the static frame; Lua draws the animated fill every frame.
    -- This keeps progress independent from CEF frame rate.
    local barX = x + (30 + 68 + 2) * scale
    local barY = y + (40 + 760 - 28 - 14 + 2) * scale
    local barW = 1240 * scale
    local barH = 10 * scale
    local remaining = math.max(0, math.min(1, 1 - elapsed / cardDuration))
    local fillW = barW * remaining
    local glowAlpha = math.floor(42 * eased)
    local function capsule(px, py, pw, ph, color)
        if pw <= 0 or ph <= 0 then return end
        local r = math.min(ph / 2, pw / 2)
        if pw <= ph then
            dxDrawCircle(px + pw / 2, py + ph / 2, r, 0, 360, color, color, 24, 1, true)
        else
            dxDrawRectangle(px + r, py, pw - 2 * r, ph, color, true)
            dxDrawCircle(px + r, py + ph / 2, r, 0, 360, color, color, 24, 1, true)
            dxDrawCircle(px + pw - r, py + ph / 2, r, 0, 360, color, color, 24, 1, true)
        end
    end
    -- Soft cyan aura and a dark inset rail.
    capsule(barX - 2 * scale, barY - 3 * scale, barW + 4 * scale, barH + 6 * scale,
        tocolor(35, 190, 239, glowAlpha))
    if fillW > 0 then
        capsule(barX, barY, fillW, barH, tocolor(5, 105, 157, math.floor(245 * eased)))
        capsule(barX, barY + 1 * scale, fillW, math.max(1, barH * 0.72),
            tocolor(17, 174, 218, math.floor(245 * eased)))
        capsule(barX + scale, barY + scale, math.max(0, fillW - 2 * scale), math.max(1, barH * 0.25),
            tocolor(180, 246, 255, math.floor(190 * eased)))
        -- A narrow traveling specular streak adds motion without animating CEF.
        local shimmerW = math.min(52 * scale, fillW)
        local shimmerTravel = (getTickCount() % 1450) / 1450
        local shimmerX = barX + math.max(0, fillW - shimmerW) * shimmerTravel
        capsule(shimmerX, barY, shimmerW, barH,
            tocolor(210, 250, 255, math.floor(72 * eased)))
    end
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


-- TORONTO Staff roster CEF surface.
-- Use a native GUI browser like the main F1 panel: CEF is composited directly
-- by MTA instead of being copied into a DX texture every frame.
local staffRosterGUI, staffRosterBrowser = nil, nil
local staffRosterReady, staffRosterVisible = false, false
local staffRosterData, staffRosterStart = nil, "admins"
local staffRosterClosing, staffRosterAnimating, staffRosterAnimStarted = false, false, 0
local STAFF_ROSTER_ANIM_MS = 220
local staffRosterCursorWasVisible, staffRosterCursorCaptured = false, false
local staffRosterScreenW, staffRosterScreenH = guiGetScreenSize()
local staffRosterBaseX, staffRosterBaseY = 0, 0
local staffRosterPerfStartedAt, staffRosterPerfLastFrame = 0, 0
local staffRosterPerfFrames, staffRosterPerfWorstFrame = 0, 0

local function setStaffRosterCursor(visible)
    if visible then
        if not staffRosterCursorCaptured then
            staffRosterCursorWasVisible = isCursorShowing()
            staffRosterCursorCaptured = true
        end
        showCursor(true)
    else
        if staffRosterCursorCaptured then
            showCursor(staffRosterCursorWasVisible)
        end
        staffRosterCursorWasVisible, staffRosterCursorCaptured = false, false
    end
end

local function refreshStaffRosterLayout()
    staffRosterScreenW, staffRosterScreenH = guiGetScreenSize()
    local scale = math.min((staffRosterScreenW - 48) / 1280,
        (staffRosterScreenH - 48) / 978, 0.86) * 0.9
    local width, height = math.floor(1280 * scale), math.floor(978 * scale)
    staffRosterBaseX = math.floor((staffRosterScreenW - width) / 2)
    staffRosterBaseY = math.floor((staffRosterScreenH - height) / 2)
    if isElement(staffRosterGUI) then
        guiSetSize(staffRosterGUI, width, height, false)
    end
end

local function setStaffRosterAnimationPosition(offset)
    if isElement(staffRosterGUI) then
        guiSetPosition(staffRosterGUI, staffRosterBaseX,
            math.floor(staffRosterBaseY + offset + 0.5), false)
    end
end

local function closeStaffRoster()
    if not staffRosterVisible or staffRosterClosing then return end
    staffRosterClosing = true
    staffRosterAnimating = true
    staffRosterAnimStarted = getTickCount()
    setStaffRosterCursor(false)
    if isElement(staffRosterBrowser) and staffRosterReady then
        executeBrowserJavascript(staffRosterBrowser, "if(window.closeRoster)window.closeRoster();")
    end
end

local function staffRosterPayload(rows, start)
    if type(rows) ~= "table" then return false end
    local groups = {admins={},helpers={},leaders={},subleaders={}}
    for key,list in pairs(rows) do
        if groups[key] and type(list)=="table" then
            for _,p in ipairs(list) do
                local current = tonumber(p.skin) or 0
                local saved = tonumber(p.savedSkin) or 0
                local avatar = "None"
                if current > 0 and fileExists("Files/Avatars/"..current..".png") then
                    avatar = tostring(current)
                elseif saved > 0 and fileExists("Files/Avatars/"..saved..".png") then
                    avatar = tostring(saved)
                elseif fileExists("Files/Avatars/"..current..".png") then
                    avatar = tostring(current)
                end
                groups[key][#groups[key]+1] = {
                    name = tostring(p.name or "Unknown"),
                    id = tostring(p.id or "?"),
                    role = tostring(p.role or ""),
                    faction = tostring(p.faction or ""),
                    displayRole = tostring(p.displayRole or p.role or p.faction or ""),
                    accent = tostring(p.accent or "#94a3b8"),
                    accentSoft = tostring(p.accentSoft or "rgba(148,163,184,.16)"),
                    avatar = avatar
                }
            end
        end
    end
    return groups, (groups[start] and start or "admins")
end

local function displayStaffRoster()
    if not (isElement(staffRosterGUI) and isElement(staffRosterBrowser)
        and staffRosterReady and staffRosterData) then return false end

    local json = toJSON(staffRosterData)
    if not json then return false end
    local ok = executeBrowserJavascript(staffRosterBrowser,
        "if(window.setStaffRoster)window.setStaffRoster("..json..","..toJSON(staffRosterStart)..");")
    outputDebugString("[TORONTO-STAFF-ROSTER] Lua -> CEF executeBrowserJavascript="..tostring(ok),3)

    if ok then
        staffRosterVisible = true
        staffRosterClosing = false
        staffRosterAnimating = true
        staffRosterAnimStarted = getTickCount()
        guiSetVisible(staffRosterGUI, true)
        guiSetAlpha(staffRosterGUI, 0)
        setStaffRosterAnimationPosition(staffRosterScreenH * 0.008)
        staffRosterPerfStartedAt = staffRosterAnimStarted
        staffRosterPerfLastFrame = 0
        staffRosterPerfFrames = 0
        staffRosterPerfWorstFrame = 0
        setStaffRosterCursor(true)
    end
    return ok
end

local function createStaffRosterBrowser()
    if isElement(staffRosterGUI) and isElement(staffRosterBrowser) then return true end

    refreshStaffRosterLayout()
    local scale = math.min((staffRosterScreenW - 48) / 1280,
        (staffRosterScreenH - 48) / 978, 0.86) * 0.9
    local browserW, browserH = math.floor(1280 * scale), math.floor(978 * scale)
    staffRosterGUI = guiCreateBrowser(staffRosterBaseX, staffRosterBaseY,
        browserW, browserH, true, true, false)
    if not isElement(staffRosterGUI) then
        outputDebugString("[TORONTO-STAFF-CEF] guiCreateBrowser failed.", 1)
        staffRosterGUI, staffRosterBrowser = nil, nil
        return false
    end

    staffRosterBrowser = guiGetBrowser(staffRosterGUI)
    if not isElement(staffRosterBrowser) then
        outputDebugString("[TORONTO-STAFF-CEF] guiGetBrowser failed.", 1)
        destroyElement(staffRosterGUI)
        staffRosterGUI, staffRosterBrowser = nil, nil
        return false
    end

    guiSetVisible(staffRosterGUI, false)
    addEventHandler("onClientBrowserCreated", staffRosterBrowser, function()
        local ok = loadBrowserURL(source, "http://mta/local/staff_roster.html")
        if not ok then outputDebugString("[TORONTO-STAFF-CEF] Failed loading staff_roster.html.", 1) end
    end)
    addEventHandler("onClientBrowserDocumentReady", staffRosterBrowser, function()
        if staffRosterReady then return end
        staffRosterReady = true
        displayStaffRoster()
    end)
    addEventHandler("onClientBrowserLoadingFailed", staffRosterBrowser, function(url, code, description)
        outputDebugString("[TORONTO-STAFF-CEF] Browser load failed: "..tostring(url)
            .." ["..tostring(code).."] "..tostring(description), 1)
    end)
    return true
end

addEventHandler("onClientScreenSizeChange", root, function()
    refreshStaffRosterLayout()
    if isElement(staffRosterGUI) then
        setStaffRosterAnimationPosition(staffRosterClosing and 0 or staffRosterScreenH * 0.008)
    end
end)

addEvent("toronto:staffRoster:open", true)
addEventHandler("toronto:staffRoster:open", root, function(groups, start)
    local counts={}
    if type(groups)=="table" then
        for _,key in ipairs({"admins","helpers","leaders","subleaders"}) do
            counts[key]=type(groups[key])=="table" and #groups[key] or -1
        end
    end
    outputDebugString(("[TORONTO-STAFF-ROSTER] Client received Lua event | admins=%s helpers=%s leaders=%s subleaders=%s start=%s")
        :format(tostring(counts.admins),tostring(counts.helpers),tostring(counts.leaders),tostring(counts.subleaders),tostring(start)),3)
    local payload, selected = staffRosterPayload(groups, start)
    if not payload then
        outputDebugString("[TORONTO-STAFF-ROSTER] Client rejected invalid roster payload.",1)
        return
    end
    staffRosterData, staffRosterStart = payload, selected
    local created=createStaffRosterBrowser()
    outputDebugString("[TORONTO-STAFF-ROSTER] Browser create/request result="..tostring(created)
        .." ready="..tostring(staffRosterReady),3)
    if created and staffRosterReady then displayStaffRoster() end
end)

addEvent("toronto:staffRoster:jsReceived", true)
addEventHandler("toronto:staffRoster:jsReceived", root, function(admins, helpers, leaders, subleaders)
    outputDebugString(("[TORONTO-STAFF-ROSTER] CEF JavaScript confirmed data render | admins=%s helpers=%s leaders=%s subleaders=%s")
        :format(tostring(admins),tostring(helpers),tostring(leaders),tostring(subleaders)),3)
end)

addEvent("toronto:staffRoster:closed", true)
addEventHandler("toronto:staffRoster:closed", root, function()
    if staffRosterVisible and not staffRosterClosing then
        staffRosterClosing = true
        staffRosterAnimating = true
        staffRosterAnimStarted = getTickCount()
        setStaffRosterCursor(false)
    end
end)

-- Match the F1 panel's native GUI-browser animation: time-based smoothstep,
-- alpha and a tiny vertical offset. No per-frame dxDrawImage/browser texture.
addEventHandler("onClientRender", root, function()
    if not staffRosterVisible or not isElement(staffRosterGUI) then return end

    local now = getTickCount()
    if staffRosterPerfStartedAt > 0 then
        if staffRosterPerfLastFrame > 0 then
            local frameDelta = now - staffRosterPerfLastFrame
            if frameDelta > 0 then
                staffRosterPerfFrames = staffRosterPerfFrames + 1
                if frameDelta > staffRosterPerfWorstFrame then
                    staffRosterPerfWorstFrame = frameDelta
                end
            end
        end
        staffRosterPerfLastFrame = now

        local sampleElapsed = now - staffRosterPerfStartedAt
        if sampleElapsed >= 5000 and staffRosterPerfFrames > 0 then
            local averageFPS = staffRosterPerfFrames * 1000 / sampleElapsed
            local averageFrameMs = sampleElapsed / staffRosterPerfFrames
            outputDebugString(("[TORONTO-STAFF-PERF] avgFPS=%.1f avgFrame=%.2fms worstFrame=%dms window=%dms")
                :format(averageFPS, averageFrameMs, staffRosterPerfWorstFrame, sampleElapsed), 3)
            staffRosterPerfStartedAt = now
            staffRosterPerfFrames = 0
            staffRosterPerfWorstFrame = 0
        end
    end

    if staffRosterAnimating then
        local progress = math.min(1, math.max(0, (now - staffRosterAnimStarted) / STAFF_ROSTER_ANIM_MS))
        local eased = progress * progress * (3 - 2 * progress)
        local alpha, offset

        if staffRosterClosing then
            alpha = 1 - eased
            offset = eased * staffRosterScreenH * 0.008
        else
            alpha = eased
            offset = (1 - eased) * staffRosterScreenH * 0.008
        end

        guiSetAlpha(staffRosterGUI, alpha)
        setStaffRosterAnimationPosition(offset)

        if progress >= 1 then
            staffRosterAnimating = false
            if staffRosterClosing then
                guiSetVisible(staffRosterGUI, false)
                guiSetAlpha(staffRosterGUI, 1)
                setStaffRosterAnimationPosition(0)
                staffRosterVisible = false
                staffRosterClosing = false
                staffRosterPerfStartedAt, staffRosterPerfLastFrame = 0, 0
                staffRosterPerfFrames, staffRosterPerfWorstFrame = 0, 0
            else
                guiSetAlpha(staffRosterGUI, 1)
                setStaffRosterAnimationPosition(0)
                staffRosterPerfStartedAt = now
                staffRosterPerfLastFrame = 0
                staffRosterPerfFrames = 0
                staffRosterPerfWorstFrame = 0
            end
        end
    end
end)

addEventHandler("onClientKey", root, function(key, press)
    if not staffRosterVisible or staffRosterClosing or not press then return end
    if key == "escape" then
        closeStaffRoster()
        cancelEvent()
    end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if staffRosterVisible then setStaffRosterCursor(false) end
    if isElement(staffRosterGUI) then destroyElement(staffRosterGUI) end
    staffRosterGUI, staffRosterBrowser, staffRosterData = nil, nil, nil
    staffRosterReady, staffRosterVisible = false, false
    staffRosterClosing, staffRosterAnimating, staffRosterAnimStarted = false, false, 0
end)
