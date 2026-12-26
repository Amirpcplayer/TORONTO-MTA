local screenW, screenH = guiGetScreenSize()
local browser
local isOpen = false
local browserReady = false
local browserFailed = false

local function setInventoryVisible(state)
    isOpen = state and true or false
    showCursor(isOpen)
    if isElement(browser) then
        setBrowserInputEnabled(browser, isOpen)
        setBrowserRenderingPaused(browser, not isOpen)
    end
end

local function createInventoryBrowser()
    if isElement(browser) then
        return
    end

    -- React is loaded from unpkg, so this browser must allow remote resources.
    browser = createBrowser(screenW, screenH, false, true)
    if not browser then
        outputChatBox("#E45D70[Inventory] #FFFFFFCEF browser could not be created.", 255, 255, 255, true)
        return
    end

    addEventHandler("onClientBrowserCreated", browser, function()
        local ok = loadBrowserURL(source, "http://mta/local/index.html")
        if not ok then
            outputChatBox("#E45D70[Inventory] #FFFFFFCould not load InvntPreview/index.html.", 255, 255, 255, true)
        end
    end)

    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        browserFailed = false
        setBrowserInputEnabled(source, isOpen)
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
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    -- Request the React CDN domain before creating a browser that can access it.
    requestBrowserDomains({"unpkg.com"}, true, function(accepted)
        if accepted then
            createInventoryBrowser()
        else
            outputChatBox("#E45D70[Inventory] #FFFFFFAllow unpkg.com in the MTA browser whitelist, then restart InvntPreview.", 255, 255, 255, true)
        end
    end)
end)

addCommandHandler("invnt", function()
    if not isElement(browser) then
        outputChatBox("#E45D70[Inventory] #FFFFFFPreview browser is not ready. Check the browser whitelist prompt and resource state.", 255, 255, 255, true)
        return
    end
    if browserFailed then
        outputChatBox("#E45D70[Inventory] #FFFFFFThe preview page failed to load. Check the CEF message in debugscript 3.", 255, 255, 255, true)
        return
    end
    setInventoryVisible(not isOpen)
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
