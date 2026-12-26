local screenW, screenH = guiGetScreenSize()
local browser
local isOpen = false
local browserReady = false
local browserFailed = false
local openRequested = false

local function setInventoryVisible(state)
    isOpen = state and true or false
    openRequested = isOpen
    showCursor(isOpen)
    if isElement(browser) and browserReady then
        setBrowserRenderingPaused(browser, not isOpen)
        if isOpen then
            focusBrowser(browser)
        end
    end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    outputChatBox("#65DDB4[Inventory] #FFFFFFInvntPreview started. Loading panel...", 255, 255, 255, true)

    browser = createBrowser(screenW, screenH, true, true)
    if not browser then
        browserFailed = true
        outputChatBox("#E45D70[Inventory] #FFFFFFCEF browser sakhte nashod.", 255, 255, 255, true)
        return
    end

    addEventHandler("onClientBrowserCreated", browser, function()
        local ok = loadBrowserURL(browser, "http://mta/local/index.html")
        if not ok then
            browserFailed = true
            outputChatBox("#E45D70[Inventory] #FFFFFFLoad kardan index.html movafagh nabood.", 255, 255, 255, true)
        end
    end)

    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        browserFailed = false
        setBrowserRenderingPaused(browser, not openRequested)
        outputChatBox("#65DDB4[Inventory] #FFFFFFPanel amade ast. /invnt", 255, 255, 255, true)
        if openRequested then
            isOpen = true
            showCursor(true)
            focusBrowser(browser)
        end
    end)

    addEventHandler("onClientBrowserLoadingFailed", browser, function(url, errorCode)
        browserFailed = true
        outputChatBox("#E45D70[Inventory] #FFFFFFLoad panel fail shod. Code: "..tostring(errorCode).." URL: "..tostring(url), 255, 255, 255, true)
    end)
end)

addCommandHandler("invnt", function()
    if not isElement(browser) then
        outputChatBox("#E45D70[Inventory] #FFFFFFBrowser sakhte nashode. Check kon resource start shode bashe.", 255, 255, 255, true)
        return
    end

    if browserFailed then
        outputChatBox("#E45D70[Inventory] #FFFFFFPanel load nashod. debugscript 3 ro check kon.", 255, 255, 255, true)
        return
    end

    if not browserReady then
        openRequested = true
        isOpen = true
        showCursor(true)
        outputChatBox("#E4B85D[Inventory] #FFFFFFPanel dar hale load ast; ba amade shodan khodkar baz mishe.", 255, 255, 255, true)
        return
    end

    setInventoryVisible(not isOpen)
end)

addEventHandler("onClientCursorMove", root, function()
    if not isOpen or not browserReady or not isElement(browser) then return end
    local x, y = getCursorPosition()
    if x and y then
        injectBrowserMouseMove(browser, x * screenW, y * screenH)
    end
end)

addEventHandler("onClientClick", root, function(button, state)
    if not isOpen or not browserReady or not isElement(browser) then return end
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

-- Browser ro dar har frame draw mikonim ta CEF render beshe;
-- namayesh panel faghat be isOpen vabaste ast, na browserReady.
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
