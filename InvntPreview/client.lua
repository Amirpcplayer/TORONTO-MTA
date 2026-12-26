local screenW, screenH = guiGetScreenSize()
local browser
local isOpen = false
local browserReady = false
local browserFailed = false

local function setInventoryVisible(state)
    isOpen = state and true or false
    showCursor(isOpen)
    if isElement(browser) then
        setBrowserRenderingPaused(browser, not isOpen)
        if isOpen then
            focusBrowser(browser)
        end
    end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    -- Local mode is required for MTA local files and Lua/JavaScript events.
    browser = createBrowser(screenW, screenH, true, true)
    if not browser then
        outputChatBox("#E45D70[Inventory] #FFFFFFCEF browser could not be created.", 255, 255, 255, true)
        return
    end

    addEventHandler("onClientBrowserCreated", browser, function()
        local ok = loadBrowserURL(source, "http://mta/local/index.html")
        if not ok then
            browserFailed = true
            outputChatBox("#E45D70[Inventory] #FFFFFFCould not load local index.html.", 255, 255, 255, true)
        end
    end)

    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        browserFailed = false
        setBrowserRenderingPaused(source, not isOpen)
        outputChatBox("#65DDB4[Inventory] #FFFFFFPreview loaded. Use /invnt to open it.", 255, 255, 255, true)
    end)

    addEventHandler("onClientBrowserLoadingFailed", browser, function(url, errorCode)
        browserFailed = true
        outputChatBox("#E45D70[Inventory] #FFFFFFBrowser load failed: "..tostring(errorCode).." ("..tostring(url)..")", 255, 255, 255, true)
    end)

    addEventHandler("onClientBrowserConsoleMessage", browser, function(message)
        outputDebugString("[InvntPreview CEF] "..tostring(message), 2)
    end)
end)

addCommandHandler("invnt", function()
    if not isElement(browser) then
        outputChatBox("#E45D70[Inventory] #FFFFFFBrowser is not initialized. Check whether InvntPreview is started.", 255, 255, 255, true)
        return
    end
    if not browserReady then
        outputChatBox("#E4B85D[Inventory] #FFFFFFPreview is still loading. Wait a few seconds and try again.", 255, 255, 255, true)
        return
    end
    if browserFailed then
        outputChatBox("#E45D70[Inventory] #FFFFFFPreview failed to load. Check debugscript 3.", 255, 255, 255, true)
        return
    end
    setInventoryVisible(not isOpen)
end)

-- Forward mouse movement and clicks to the CEF browser texture.
addEventHandler("onClientCursorMove", root, function()
    if not isOpen or not isElement(browser) then return end
    local x, y = getCursorPosition()
    if x and y then
        injectBrowserMouseMove(browser, x * screenW, y * screenH)
    end
end)

addEventHandler("onClientClick", root, function(button, state)
    if not isOpen or not isElement(browser) then return end
    if button == "left" or button == "right" or button == "middle" then
        if state == "down" then
            injectBrowserMouseDown(browser, button)
        else
            injectBrowserMouseUp(browser, button)
        end
    end
end)

addEvent("invnt:close", true)
addEventHandler("invnt:close", root, function()
    setInventoryVisible(false)
end)

bindKey("escape", "down", function()
    if isOpen then
        setInventoryVisible(false)
    end
end)

addEventHandler("onClientRender", root, function()
    if isOpen and isElement(browser) then
        dxDrawImage(0, 0, screenW, screenH, browser, 0, 0, 0, tocolor(255, 255, 255, 255), true)
    end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    showCursor(false)
    if isElement(browser) then
        destroyElement(browser)
    end
end)
