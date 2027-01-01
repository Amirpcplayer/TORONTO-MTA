-- TORONTO CEF download / update experience.
-- The native transfer box is hidden and replaced with a fullscreen local CEF UI.

local screenW, screenH = guiGetScreenSize()
local visible = false
local browserGUI, webBrowser
local browserReady = false -- CEF document is ready for live Lua updates.
local browserDocumentReady = false
local browserAppReady = false
local loadingScreenHandshakeSent = false
local downloadedBytes, totalBytes = 0, 0
local downloadSpeed = 0
local lastBytes, lastSampleTick = 0, 0
local hideAt = 0
local hideTimer = nil
local testMode = false
local testLastBytes, testLastSampleTick = 0, 0
-- Keep lifecycle signals even when they arrive before the CEF document is ready.
local serverLoadingPending = false
local accountReadyPending = false
local accountReadyHideScheduled = false
local accountRevealTimer = nil
local bringToFrontTimer = nil
local browserLoadTimer = nil
local browserLoadAttempts = 0
local beginAccountHandoff
local finishBrowserStartup
local resourceFeed = {}
local resourceFeedLimit = 6

local function getStartedResourceName(resourceRootElement)
    if not isElement(resourceRootElement) then return nil end
    local elementID = getElementID(resourceRootElement)
    if elementID and elementID ~= "" then
        local resource = getResourceFromName(elementID)
        if resource then return getResourceName(resource) end
    end
    -- getResources() is not available in the client runtime.
    -- Resource-root IDs are the only safe local lookup here.
    return nil
end

local function runJS(script)
    if browserDocumentReady and isElement(webBrowser) then
        executeBrowserJavascript(webBrowser, script)
    end
end

local function updateResourceFeed()
    if browserReady then
        local payload = toJSON(resourceFeed) or "[]"
        runJS("window.TorontoUI&&window.TorontoUI.setResources(" .. payload .. ");")
    end
end

local function addResourceToFeed(resourceName)
    if type(resourceName) ~= "string" or resourceName == "" then return end
    for i = #resourceFeed, 1, -1 do
        if resourceFeed[i] == resourceName then table.remove(resourceFeed, i) end
    end
    table.insert(resourceFeed, 1, resourceName)
    while #resourceFeed > resourceFeedLimit do table.remove(resourceFeed) end
    updateResourceFeed()
end

local function formatMB(bytes)
    return string.format("%.2f", math.max(0, tonumber(bytes) or 0) / 1048576)
end

local function updateBrowser()
    local percent = 0
    if totalBytes > 0 then
        percent = math.max(0, math.min(downloadedBytes / totalBytes, 1)) * 100
    end

    local js = string.format(
        "window.TorontoUI&&window.TorontoUI.update(%s,%s,%s,%s);",
        string.format("%.3f", percent),
        string.format("%.2f", tonumber(downloadSpeed) or 0),
        string.format("%.2f", tonumber(downloadedBytes) or 0),
        string.format("%.2f", tonumber(totalBytes) or 0)
    )
    runJS(js)
end

local function setVisible(state)
    visible = state == true
    if isElement(localPlayer) then setElementData(localPlayer, "toronto:loadingScreen", visible, false) end
    if isElement(browserGUI) then
        guiSetVisible(browserGUI, visible and browserDocumentReady)
        if visible and browserDocumentReady then
            guiSetVisible(browserGUI, true)
            guiBringToFront(browserGUI)
            if isTransferBoxVisible() then setTransferBoxVisible(false) end
            if not isTimer(bringToFrontTimer) then
                bringToFrontTimer = setTimer(function()
                    if visible and browserReady and isElement(browserGUI) then
                        guiBringToFront(browserGUI)
                    elseif isTimer(bringToFrontTimer) then
                        killTimer(bringToFrontTimer)
                        bringToFrontTimer = nil
                    end
                end, 350, 0)
            end
        elseif not visible and isTimer(bringToFrontTimer) then
            killTimer(bringToFrontTimer)
            bringToFrontTimer = nil
        end
    end
    if visible then
        hideAt = 0
        if isTimer(hideTimer) then killTimer(hideTimer); hideTimer = nil end
    end
end

local function drawStartupFallback()
    -- Keep the player informed even if Chromium cannot create or render the CEF page.
    if not visible or browserDocumentReady then return end
    -- Minimal opaque cover only: the CEF page is the single visible loading UI.
    -- Do not render a second title/progress layout while Chromium initializes.
    dxDrawRectangle(0, 0, screenW, screenH, tocolor(7, 6, 16, 255), true)
end
addEventHandler("onClientRender", root, drawStartupFallback)

addEvent("toronto:forceHideLoadingScreen", false)
addEventHandler("toronto:forceHideLoadingScreen", root, function(reason)
    setVisible(false)
    outputDebugString("[TORONTO Update] Loading overlay dismissed by account fallback. reason=" .. tostring(reason or "unspecified"), 2)
end)

local function showDownloadUI()
    -- The custom loading screen owns the full-screen experience. Hide MTA's
    -- native transfer window immediately to prevent a second UI flashing first.
    if isTransferBoxVisible() then setTransferBoxVisible(false) end
    setVisible(true)
    updateBrowser()
end

local function resetDownloadState()
    setVisible(false)
    hideAt = 0
    downloadedBytes, totalBytes = 0, 0
    downloadSpeed = 0
    lastBytes, lastSampleTick = 0, 0
    testMode = false
    runJS("window.TorontoUI&&window.TorontoUI.reset();")
end

local function scheduleHide(delay)
    if isTimer(hideTimer) then killTimer(hideTimer) end
    hideAt = getTickCount() + delay
    hideTimer = setTimer(function()
        hideTimer = nil
        resetDownloadState()
    end, delay, 1)
end

local function requestLoadingPage()
    if not isElement(webBrowser) or browserDocumentReady then return end
    browserLoadAttempts = browserLoadAttempts + 1
    local accepted = loadBrowserURL(webBrowser, "http://mta/local/index.html")
    outputDebugString("[TORONTO Update] index.html request #" .. browserLoadAttempts
        .. " accepted=" .. tostring(accepted), accepted and 3 or 1)
    if not accepted and browserLoadAttempts < 8 and not isTimer(browserLoadTimer) then
        browserLoadTimer = setTimer(function()
            browserLoadTimer = nil
            requestLoadingPage()
        end, 1000, 1)
    end
end

local function createDownloadBrowser()
    if isElement(browserGUI) then return end

    screenW, screenH = guiGetScreenSize()
    -- Use the actual screen dimensions. Relative 1x1 created an invisible 1-pixel CEF surface.
    browserGUI = guiCreateBrowser(0, 0, screenW, screenH, true, true, false)
    if not isElement(browserGUI) then
        outputDebugString("[TORONTO Update] Could not create CEF browser.", 1)
        return
    end

    guiSetVisible(browserGUI, false)
    guiSetAlpha(browserGUI, 1)
    webBrowser = guiGetBrowser(browserGUI)
    if not isElement(webBrowser) then
        outputDebugString("[TORONTO Update] guiGetBrowser failed; real CEF browser is unavailable.", 1)
        return
    end
    addEventHandler("onClientBrowserCreated", webBrowser, function()
        outputDebugString("[TORONTO Update] CEF browser created; requesting index.html.", 3)
        setBrowserProperty(source, "transparency", true)
        requestLoadingPage()
    end)
    addEventHandler("onClientBrowserDocumentReady", webBrowser, function()
        browserDocumentReady = true
        browserReady = true
        outputDebugString("[TORONTO Update] CEF HTML loaded; showing the real browser surface.", 3)
        updateBrowser()
        updateResourceFeed()
        if serverLoadingPending then runJS("window.TorontoUI&&window.TorontoUI.setServerLoading(true);") end
        if visible and isElement(browserGUI) then
            guiSetVisible(browserGUI, true)
            guiBringToFront(browserGUI)
            if isTransferBoxVisible() then setTransferBoxVisible(false) end
            if not isTimer(bringToFrontTimer) then
                bringToFrontTimer = setTimer(function()
                    if visible and browserDocumentReady and isElement(browserGUI) then
                        guiBringToFront(browserGUI)
                    elseif isTimer(bringToFrontTimer) then
                        killTimer(bringToFrontTimer)
                        bringToFrontTimer = nil
                    end
                end, 350, 0)
            end
        end
        finishBrowserStartup()
    end)
    addEventHandler("onClientBrowserFailed", webBrowser, function(url)
        outputDebugString("[TORONTO Update] CEF page failed: " .. tostring(url), 1)
        if browserLoadAttempts < 8 and not isTimer(browserLoadTimer) then
            browserLoadTimer = setTimer(function()
                browserLoadTimer = nil
                requestLoadingPage()
            end, 1000, 1)
        end
    end)
    addEventHandler("onClientBrowserConsole", webBrowser, function(message, sourceURL, line)
        outputDebugString("[TORONTO Update] CEF JS: " .. tostring(message)
            .. " (" .. tostring(sourceURL) .. ":" .. tostring(line) .. ")", 2)
    end)
    addEventHandler("onClientBrowserLoadingFailed", webBrowser, function(url, errorCode, errorDescription)
        outputDebugString("[TORONTO Update] CEF loading failed: " .. tostring(url)
            .. " (" .. tostring(errorCode) .. ") " .. tostring(errorDescription), 1)
        if browserLoadAttempts < 8 and not isTimer(browserLoadTimer) then
            browserLoadTimer = setTimer(function()
                browserLoadTimer = nil
                requestLoadingPage()
            end, 1000, 1)
        end
    end)
end

finishBrowserStartup = function()
    if loadingScreenHandshakeSent or not browserDocumentReady or not browserAppReady then return end
    loadingScreenHandshakeSent = true
    if isElement(localPlayer) then setElementData(localPlayer, "toronto:loadingScreenReady", true, false) end
    triggerEvent("toronto:loadingScreenReady", root)
    triggerServerEvent("accounts:loadingScreenReady", resourceRoot)
    outputDebugString("[TORONTO Update] CEF + Lua bridge fully connected; server may reveal Login.", 3)
    if accountReadyPending then beginAccountHandoff() end
end

addEvent("toronto:cefReady", true)
addEventHandler("toronto:cefReady", root, function()
    browserAppReady = true
    outputDebugString("[TORONTO Update] JavaScript bridge handshake received.", 3)
    finishBrowserStartup()
end)

addEvent("toronto:testDownloadStart", true)
addEventHandler("toronto:testDownloadStart", resourceRoot, function(total)
    testMode = true
    runJS("window.TorontoUI&&window.TorontoUI.beginDownload();")
    downloadedBytes = 0
    totalBytes = tonumber(total) or (20 * 1024 * 1024)
    downloadSpeed = 0
    testLastBytes = 0
    testLastSampleTick = getTickCount()
    lastBytes = 0
    lastSampleTick = testLastSampleTick
    showDownloadUI()
end)

addEvent("toronto:testDownloadChunk", true)
addEventHandler("toronto:testDownloadChunk", resourceRoot, function(payload)
    if not testMode or type(payload) ~= "string" then return end

    local now = getTickCount()
    downloadedBytes = math.min(totalBytes, downloadedBytes + #payload)
    local elapsed = now - testLastSampleTick
    if elapsed >= 250 then
        local instant = math.max(0, downloadedBytes - testLastBytes) / (elapsed / 1000) / 1048576
        downloadSpeed = downloadSpeed == 0 and instant or (downloadSpeed * 0.65 + instant * 0.35)
        testLastBytes = downloadedBytes
        testLastSampleTick = now
    end
    updateBrowser()
end)

addEvent("toronto:testDownloadComplete", true)
addEventHandler("toronto:testDownloadComplete", resourceRoot, function()
    if not testMode then return end
    downloadedBytes = totalBytes
    downloadSpeed = 0
    testMode = false
    updateBrowser()
    runJS("window.TorontoUI&&window.TorontoUI.setComplete(true);")
    scheduleHide(1800)
end)

addEventHandler("onClientResourceStart", root, function()
    local resourceName = getStartedResourceName(source)
    if resourceName and resourceName ~= getResourceName(getThisResource()) then
        addResourceToFeed(resourceName)
        outputDebugString("[TORONTO Update] Client resource started: " .. resourceName, 3)
    end
end)

addEventHandler("onClientTransferBoxVisibilityChange", root, function(isTransferVisible)
    if isTransferVisible then
        testMode = false
        showDownloadUI()
    end
end)

addEventHandler("onClientTransferBoxProgressChange", root, function(progressBytes, sizeBytes)
    local now = getTickCount()
    progressBytes = math.max(0, tonumber(progressBytes) or 0)
    sizeBytes = math.max(0, tonumber(sizeBytes) or 0)

    if progressBytes < lastBytes or (totalBytes > 0 and sizeBytes ~= totalBytes) then
        downloadSpeed = 0
        lastBytes = progressBytes
        lastSampleTick = now
    elseif lastSampleTick > 0 then
        local elapsed = now - lastSampleTick
        if elapsed >= 250 then
            local instant = math.max(0, progressBytes - lastBytes) / (elapsed / 1000) / 1048576
            downloadSpeed = downloadSpeed == 0 and instant or (downloadSpeed * 0.65 + instant * 0.35)
            lastBytes = progressBytes
            lastSampleTick = now
        end
    else
        lastBytes = progressBytes
        lastSampleTick = now
    end

    testMode = false
    downloadedBytes = progressBytes
    totalBytes = sizeBytes
    showDownloadUI()

    if sizeBytes > 0 and progressBytes >= sizeBytes then
        -- File transfer completion is not server startup completion. Keep the
        -- server-loading phase authoritative once Accounts has signalled it.
        if serverLoadingPending then
            runJS("window.TorontoUI&&window.TorontoUI.setServerLoading(true);")
            -- Initial server startup is still in progress; Accounts will release it.
            hideAt = 0
            if isTimer(hideTimer) then killTimer(hideTimer); hideTimer = nil end
        else
            -- Later resource downloads are independent of the initial login handoff.
            -- Complete and dismiss this transfer instead of waiting for accountReady again.
            runJS("window.TorontoUI&&window.TorontoUI.setComplete(true);")
            scheduleHide(1800)
        end
    else
        hideAt = 0
    end
end)


addEvent("toronto:serverLoading", true)
addEventHandler("toronto:serverLoading", root, function()
    serverLoadingPending = true
    downloadedBytes = math.max(downloadedBytes, totalBytes)
    downloadSpeed = 0
    if totalBytes > 0 then downloadedBytes = totalBytes end
    showDownloadUI()
    runJS("window.TorontoUI&&window.TorontoUI.setServerLoading(true);")
    outputDebugString("[TORONTO Update] Download complete; displaying server loading phase.", 3)
end)

beginAccountHandoff = function()
    if not browserReady or not accountReadyPending or accountReadyHideScheduled then return end
    -- Once the first account handoff has completed, future resource transfers
    -- must use the normal completion path rather than waiting for this one-shot event.
    serverLoadingPending = false
    accountReadyHideScheduled = true
    if isTimer(accountRevealTimer) then killTimer(accountRevealTimer) end
    -- Hold the loading screen on top, show a clear completion state, then
    -- reveal the already-loaded account CEF with its entrance animation.
    runJS("window.TorontoUI&&window.TorontoUI.setAccountReady(true);")
    accountRevealTimer = setTimer(function()
        accountRevealTimer = nil
        if isTimer(bringToFrontTimer) then killTimer(bringToFrontTimer); bringToFrontTimer = nil end
        triggerEvent("toronto:revealAccount", root)
        scheduleHide(450)
    end, 1400, 1)
end

addEvent("toronto:accountReady", true)
addEventHandler("toronto:accountReady", root, function()
    -- Accounts can be restarted independently while LoadScreen stays running.
    -- Re-arm the one-shot handoff and make the existing CEF overlay visible again.
    if isTimer(accountRevealTimer) then killTimer(accountRevealTimer); accountRevealTimer = nil end
    if isTimer(hideTimer) then killTimer(hideTimer); hideTimer = nil end
    if isTimer(bringToFrontTimer) then killTimer(bringToFrontTimer); bringToFrontTimer = nil end
    accountReadyHideScheduled = false
    accountReadyPending = true
    serverLoadingPending = true
    hideAt = 0
    if isElement(localPlayer) then setElementData(localPlayer, "toronto:accountReady", true, false) end
    showDownloadUI()
    runJS("window.TorontoUI&&window.TorontoUI.setServerLoading(true);")
    if browserReady and isElement(browserGUI) then guiBringToFront(browserGUI) end
    beginAccountHandoff()
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    outputDebugString("[TORONTO Update] LoadScreen client resource started; preparing fullscreen CEF.", 3)
    accountReadyPending = isElement(localPlayer) and getElementData(localPlayer, "toronto:accountReady") == true
    -- This is the login/startup phase, not necessarily a file-download phase.
    -- Always show the server initialization state even when transfer totals are zero.
    serverLoadingPending = true
    -- Client-side MTA does not expose getResources().
    -- The feed is populated by onClientResourceStart events after this
    -- resource starts; do not enumerate server resource objects here.
    resourceFeed = {}
    if isElement(localPlayer) then
        setElementData(localPlayer, "toronto:loadingScreen", false, false)
        setElementData(localPlayer, "toronto:loadingScreenReady", false, false)
    end
    createDownloadBrowser()
    -- Always display on resource start. If Accounts has already reached its
    -- ready state, the browser-ready callback performs the normal handoff.
    showDownloadUI()
    runJS("window.TorontoUI&&window.TorontoUI.setServerLoading(true);")
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if isTimer(bringToFrontTimer) then killTimer(bringToFrontTimer); bringToFrontTimer = nil end
    if isTimer(browserLoadTimer) then killTimer(browserLoadTimer); browserLoadTimer = nil end
    if isTimer(hideTimer) then killTimer(hideTimer) end
    if isTimer(accountRevealTimer) then killTimer(accountRevealTimer) end
    if isElement(localPlayer) then setElementData(localPlayer, "toronto:loadingScreen", false, false) end
    if isElement(browserGUI) then destroyElement(browserGUI) end
end)

addEventHandler("onClientRestore", root, function()
    if visible then updateBrowser() end
end)
