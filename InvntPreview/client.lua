local screenW, screenH = guiGetScreenSize()
local browser
local isOpen = false
local browserReady = false

local function setInventoryVisible(state)
    isOpen = state and true or false
    showCursor(isOpen)
    if browser then
        setBrowserInputEnabled(browser, isOpen)
        setBrowserRenderingPaused(browser, not isOpen)
    end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
    browser = createBrowser(screenW, screenH, true, true)
    addEventHandler("onClientBrowserCreated", browser, function()
        loadBrowserURL(source, "http://mta/local/index.html")
    end)
    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        setBrowserInputEnabled(source, false)
        setBrowserRenderingPaused(source, true)
    end)
end)

addCommandHandler("invnt", function()
    if not browserReady then
        outputChatBox("#8B9BB4[Inventory] #FFFFFFPreview is still loading. Try again in a moment.", 255, 255, 255, true)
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
    if isOpen and browser and browserReady then
        dxDrawImage(0, 0, screenW, screenH, browser, 0, 0, 0, tocolor(255, 255, 255, 255), true)
    end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    showCursor(false)
    if isElement(browser) then
        destroyElement(browser)
    end
end)
