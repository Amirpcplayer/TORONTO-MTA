local visible, screenMode, itemData, owned = false, "shop", {}, {}
local sx, sy = guiGetScreenSize()
local rows = {"m4","ak47","katana","katana2","sniper","money","deagle"}
local names = {m4="M4",ak47="AK47",katana="Katana /",katana2="Katana \\",sniper="Sniper",money="Money",deagle="Deagle"}
local hiddenPlayers, previewObjects = {}, {}
local savedHud, savedDisAll, savedChat, savedFrozen, savedCursor = nil, nil, nil, nil, nil
local closeRect, selectedKey = nil, nil
local nearNPC, inMaketSafeZone = false, false
local safeControls = {
    "fire", "aim_weapon", "next_weapon", "previous_weapon",
    "vehicle_fire", "vehicle_secondary_fire",
    "weapon_slot_0", "weapon_slot_1", "weapon_slot_2", "weapon_slot_3",
    "weapon_slot_4", "weapon_slot_5", "weapon_slot_6",
    "weapon_slot_7", "weapon_slot_8", "weapon_slot_9"
}
local previousSafeControls = {}
local hudComponents = {"radar","ammo","weapon","health","armour","breath","clock","money","area_name","vehicle_name","radio","wanted"}
local browser, browserReady, panelOpen, renderVisible = nil, false, false, false
local browserWidth, browserHeight = 1280, 820
local animationProgress, animationFrom, animationTarget = 0, 0, 0
local animationStarted, animationDuration = 0, 240
local animationClosing = false
-- Position editor state must be declared before buildUiData so its closures capture locals.
local posBagOpen = false
local posBagItems, posBagOrder = {}, {}
local posBagKey, posBagPart = "m4", 1
local posBagOldCursor = false
local function applyMaketSafeZone(state)
    state = state == true
    if inMaketSafeZone == state then return end
    inMaketSafeZone = state
    if state then
        for _, control in ipairs(safeControls) do
            previousSafeControls[control] = isControlEnabled(control)
            toggleControl(control, false)
        end
        setPedWeaponSlot(localPlayer, 0)
    else
        for _, control in ipairs(safeControls) do
            local wasEnabled = previousSafeControls[control]
            if wasEnabled ~= nil then toggleControl(control, wasEnabled) end
        end
        previousSafeControls = {}
    end
end
addEvent("maket:safezone", true)
addEventHandler("maket:safezone", resourceRoot, applyMaketSafeZone)

local function clearPreview()
    for _, object in ipairs(previewObjects) do
        if isElement(object) then
            pcall(function() exports["[TOM]Attach"]:detachElementFromBone(object) end)
            destroyElement(object)
        end
    end
    previewObjects = {}
end
local function createPreview(key)
    clearPreview()
    local data = itemData[key]
    if not data then return end
    for _, part in ipairs(data.parts or {}) do
        local object = createObject(part.model, 0, 0, 0)
        if object then
            setElementCollisionsEnabled(object, false)
            setElementDoubleSided(object, true)
            setObjectScale(object, part.scale or 1)
            setElementInterior(object, getElementInterior(localPlayer))
            setElementDimension(object, getElementDimension(localPlayer))
            local p, r = part.pos, part.rot
            local ok = exports["[TOM]Attach"]:attachElementToBone(
                object, localPlayer, part.bone, p[1],p[2],p[3],r[1],r[2],r[3]
            )
            if ok then table.insert(previewObjects, object) else destroyElement(object) end
        end
    end
end
local function hideNativeHud()
    for _, component in ipairs(hudComponents) do setPlayerHudComponentVisible(component, false) end
end
local function restoreHud()
    for player, alpha in pairs(hiddenPlayers) do
        if isElement(player) then setElementAlpha(player, alpha) end
    end
    hiddenPlayers = {}
    if savedHud then
        for component, wasVisible in pairs(savedHud) do setPlayerHudComponentVisible(component, wasVisible) end
        savedHud = nil
    end
    if savedDisAll ~= nil then setElementData(localPlayer, "disAll", savedDisAll, false)
    else removeElementData(localPlayer, "disAll") end
    savedDisAll = nil
    if savedChat ~= nil then showChat(savedChat) savedChat = nil else showChat(true) end
    if savedFrozen ~= nil then setElementFrozen(localPlayer, savedFrozen) savedFrozen = nil else setElementFrozen(localPlayer, false) end
    if savedCursor ~= nil then showCursor(savedCursor) savedCursor = nil else showCursor(false) end
    setCameraTarget(localPlayer)
end
local function setPanelAnimation(target)
    animationFrom = animationProgress
    animationTarget = target == 1 and 1 or 0
    animationStarted = getTickCount()
    animationDuration = math.max(1, 240 * math.abs(animationTarget-animationFrom))
    renderVisible = true
    animationClosing = animationTarget == 0
end
local function panelRect()
    local sw, sh = guiGetScreenSize()
    local scale
    if posBagOpen then
        -- /posbag is a lower-screen workspace, leaving the character visible above it.
        scale = math.min((sw * 0.94) / browserWidth, (sh * 0.62) / browserHeight)
        local w, h = browserWidth * scale, browserHeight * scale
        return (sw-w)/2, sh-h-16, w, h
    end
    scale = math.min((sw * 0.9) / browserWidth, (sh * 0.88) / browserHeight)
    local w, h = browserWidth * scale, browserHeight * scale
    return (sw-w)/2, (sh-h)/2, w, h
end
local function buildUiData()
    local result = {mode=posBagOpen and "editor" or screenMode, selected=selectedKey, items={}}
    if posBagOpen then
        result.editor = {items=posBagItems, order=posBagOrder, selected=posBagKey, part=posBagPart}
        return result
    end
    for _, key in ipairs(rows) do
        if screenMode == "shop" or owned[key] ~= nil then
            local data = itemData[key] or {}
            result.items[#result.items+1] = {
                key=key, name=data.name or names[key], price=tonumber(data.price) or 0,
                owned=owned[key] ~= nil, enabled=owned[key] == true,
                short=string.upper(key:sub(1,3))
            }
        end
    end
    return result
end
local function updateBrowserData()
    if not browserReady or not isElement(browser) then return end
    local encoded = toJSON(buildUiData(), true)
    if type(encoded) == "string" then executeBrowserJavascript(browser, "if(window.setMaketData)window.setMaketData("..encoded..");") end
end
local function setBrowserOpen(open)
    if not browserReady or not isElement(browser) then return end
    if open then focusBrowser(browser) else focusBrowser(nil) end
    executeBrowserJavascript(browser, open and "if(window.openMaketShop)window.openMaketShop();" or "if(window.closeMaketShop)window.closeMaketShop();")
end
local function restorePanelState()
    clearPreview()
    restoreHud()
    triggerEvent("maket:panelState", localPlayer, false)
end
local function closePanel()
    if not panelOpen then return end
    panelOpen = false
    triggerServerEvent("maket:closeRequest", resourceRoot)
    if browserReady and isElement(browser) then
        setBrowserOpen(false)
        setPanelAnimation(0)
    else
        renderVisible = false
        animationProgress = 0
        restorePanelState()
    end
end
local function openPanel(mode, data, ownedData)
    -- Keep early open requests while the local CEF browser is still creating.
    screenMode, itemData, owned = mode or "shop", data or {}, ownedData or {}
    if not isElement(browser) then
        outputDebugString("[MaketShop] open requested before browser creation; waiting for CEF.", 2)
    end
    panelOpen = true
    triggerEvent("maket:panelState", localPlayer, true)
    selectedKey = nil
    if screenMode == "shop" then
        for _, key in ipairs(rows) do if owned[key] == nil then selectedKey = key break end end
        if not selectedKey then selectedKey = rows[1] end
        createPreview(selectedKey)
    else
        clearPreview()
        for _, key in ipairs(rows) do if owned[key] ~= nil then selectedKey = key break end end
    end
    if not savedHud then
        savedHud = {}
        for _, component in ipairs(hudComponents) do savedHud[component] = isPlayerHudComponentVisible(component) end
    end
    if savedDisAll == nil then savedDisAll = getElementData(localPlayer, "disAll") end
    savedChat = isChatVisible()
    savedFrozen = isElementFrozen(localPlayer)
    savedCursor = isCursorShowing()
    setElementData(localPlayer, "disAll", true, false)
    hiddenPlayers = {}
    for _, player in ipairs(getElementsByType("player", root, true)) do
        if player ~= localPlayer then hiddenPlayers[player] = getElementAlpha(player); setElementAlpha(player, 0) end
    end
    setElementFrozen(localPlayer, true)
    local x,y,z = getElementPosition(localPlayer)
    local _,_,rz = getElementRotation(localPlayer)
    local angle = math.rad(rz)
    local distance, side = 4.2, 0.75
    local camX = x + math.sin(angle)*distance + math.cos(angle)*side
    local camY = y - math.cos(angle)*distance + math.sin(angle)*side
    setCameraMatrix(camX, camY, z+1.45, x, y, z+0.95)
    showChat(false)
    hideNativeHud()
    showCursor(true)
    updateBrowserData()
    if browserReady then
        setBrowserOpen(true)
        setPanelAnimation(1)
    end
end
local function openWithE()
    if nearNPC and not panelOpen then triggerServerEvent("maket:requestOpen", resourceRoot) end
end
addEvent("maket:nearby", true)
addEventHandler("maket:nearby", resourceRoot, function(state)
    nearNPC = state == true
    if nearNPC then bindKey("e", "down", openWithE) else unbindKey("e", "down", openWithE) end
end)
addEvent("maket:open", true)
addEventHandler("maket:open", resourceRoot, function(mode, data, ownedData)
    openPanel(mode, data, ownedData)
end)
addEvent("maket:owned", true)
addEventHandler("maket:owned", resourceRoot, function(data)
    owned = data or {}
    updateBrowserData()
end)
addEvent("maket:close", true)
addEventHandler("maket:close", resourceRoot, closePanel)
addEvent("maket:uiReady", true)
addEventHandler("maket:uiReady", root, function()
    browserReady = true
    updateBrowserData()
    if panelOpen or posBagOpen then
        setBrowserOpen(true)
        if not renderVisible then setPanelAnimation(1) end
    end
end)
addEvent("maket:uiClose", true)
addEventHandler("maket:uiClose", root, closePanel)
addEvent("maket:uiSelect", true)
addEventHandler("maket:uiSelect", root, function(key)
    if not panelOpen or type(key) ~= "string" or not itemData[key] then return end
    if screenMode == "bag" and owned[key] == nil then return end
    selectedKey = key
    if screenMode == "shop" then createPreview(key) end
    updateBrowserData()
end)
addEvent("maket:uiBuy", true)
addEventHandler("maket:uiBuy", root, function(key)
    if not panelOpen or screenMode ~= "shop" or type(key) ~= "string" or not itemData[key] or owned[key] ~= nil then return end
    triggerServerEvent("maket:buy", resourceRoot, key)
end)
addEvent("maket:uiToggle", true)
addEventHandler("maket:uiToggle", root, function(key)
    if not panelOpen or screenMode ~= "bag" or type(key) ~= "string" or owned[key] == nil then return end
    triggerServerEvent("maket:toggle", resourceRoot, key)
end)
addEvent("maket:actionResult", true)
addEventHandler("maket:actionResult", resourceRoot, function(success, message)
    if browserReady and isElement(browser) then
        local safe = toJSON(tostring(message or ""), true)
        executeBrowserJavascript(browser, "if(window.maketToast)window.maketToast("..safe..","..(success and "'success'" or "'error'")..");")
    end
    updateBrowserData()
end)
local function browserMousePosition(mx,my)
    local x,y,w,h = panelRect()
    if mx < x or mx > x+w or my < y or my > y+h then return nil end
    return (mx-x)*browserWidth/w, (my-y)*browserHeight/h
end
addEventHandler("onClientCursorMove", root, function(_,_,mx,my)
    if (not panelOpen and not posBagOpen) or not browserReady or not isElement(browser) then return end
    local bx,by = browserMousePosition(mx,my)
    if bx then injectBrowserMouseMove(browser,bx,by) end
end)
addEventHandler("onClientClick", root, function(button,state,mx,my)
    if (not panelOpen and not posBagOpen) or not browserReady or not isElement(browser) or button ~= "left" then return end
    local bx,by = browserMousePosition(mx,my)
    if not bx then return end
    injectBrowserMouseMove(browser,bx,by)
    if state == "down" then injectBrowserMouseDown(browser,"left")
    elseif state == "up" then injectBrowserMouseUp(browser,"left") end
    cancelEvent()
end)
addEventHandler("onClientRender", root, function()
    if not renderVisible or (not panelOpen and not posBagOpen) or not browserReady or not isElement(browser) then return end
    local now = getTickCount()
    local elapsed = math.min(1, math.max(0, (now-animationStarted)/animationDuration))
    local eased = elapsed*elapsed*(3-2*elapsed)
    animationProgress = animationFrom + (animationTarget-animationFrom)*eased
    local x,y,w,h = panelRect()
    local scale = 0.965 + 0.035*animationProgress
    local drawW,drawH = w*scale,h*scale
    local drawX,drawY = x+(w-drawW)/2,y+(h-drawH)/2
    dxDrawImage(drawX,drawY,drawW,drawH,browser,0,0,0,tocolor(255,255,255,math.floor(255*animationProgress)),true)
    if elapsed >= 1 and animationTarget == 0 then
        renderVisible = false
        animationProgress = 0
        animationClosing = false
        if panelOpen then restorePanelState() end
        if posBagOpen then
            posBagOpen = false
            showCursor(posBagOldCursor)
        end
    end
end)
addEventHandler("onClientResourceStart", resourceRoot, function()
    browser = createBrowser(browserWidth,browserHeight,true,true)
    if not isElement(browser) then
        outputDebugString("[MaketShop] CEF browser creation failed; UI cannot open.",1)
        return
    end
    addEventHandler("onClientBrowserCreated", browser, function()
        local ok = loadBrowserURL(source,"http://mta/local/ui/index.html")
        outputDebugString("[MaketShop] CEF load requested: "..tostring(ok),3)
    end)
    addEventHandler("onClientBrowserDocumentReady", browser, function()
        browserReady = true
        outputDebugString("[MaketShop] CEF document ready.",3)
        updateBrowserData()
        if panelOpen or posBagOpen then
            setBrowserOpen(true)
            if not renderVisible then setPanelAnimation(1) end
        end
    end)
    addEventHandler("onClientBrowserLoadingFailed", browser, function(url,code,description)
        outputDebugString("[MaketShop] CEF load failed: "..tostring(url).." | "..tostring(code).." | "..tostring(description),1)
        if panelOpen then
            panelOpen = false
            renderVisible = false
            restorePanelState()
            outputChatBox("MaketShop interface failed to load. Please try again later.", 255, 90, 90)
        end
    end)
end)
addEventHandler("onClientResourceStop", resourceRoot, function()
    if inMaketSafeZone then applyMaketSafeZone(false) end
    if panelOpen or renderVisible then
        panelOpen = false
        renderVisible = false
        restorePanelState()
    end
    if isElement(browser) then destroyElement(browser) end
end)

-- Temporary admin editor for live accessory placement (/posbag).

local function closePosBag()
    if not posBagOpen then return end
    triggerServerEvent("maket:posbag:close", resourceRoot)
    setBrowserOpen(false)
    setPanelAnimation(0)
end

addEvent("maket:posbag:open", true)
addEventHandler("maket:posbag:open", resourceRoot, function(data, orderList)
    posBagItems, posBagOrder = data or {}, orderList or {}
    posBagKey, posBagPart = posBagOrder[1] or "m4", 1
    posBagOldCursor = isCursorShowing()
    posBagOpen = true
    showCursor(true)
    updateBrowserData()
    if browserReady then
        setBrowserOpen(true)
        setPanelAnimation(1)
    end
    triggerServerEvent("maket:posbag:select", resourceRoot, posBagKey)
end)

addEvent("maket:posbag:update", true)
addEventHandler("maket:posbag:update", resourceRoot, function(data)
    posBagItems = data or posBagItems
    updateBrowserData()
end)

addEvent("maket:posbag:saved", true)
addEventHandler("maket:posbag:saved", resourceRoot, function(success)
    if browserReady and isElement(browser) then
        executeBrowserJavascript(browser, "if(window.maketToast)window.maketToast("..
            toJSON(success and "Positions saved successfully." or "Could not save positions.", true)..
            ","..(success and "'success'" or "'error'")..");")
    end
end)

addEvent("maket:posbag:uiClose", true)
addEventHandler("maket:posbag:uiClose", root, closePosBag)

addEvent("maket:posbag:uiSelect", true)
addEventHandler("maket:posbag:uiSelect", root, function(key)
    if not posBagOpen or type(key) ~= "string" or not posBagItems[key] then return end
    posBagKey, posBagPart = key, 1
    triggerServerEvent("maket:posbag:select", resourceRoot, key)
    updateBrowserData()
end)

addEvent("maket:posbag:uiPart", true)
addEventHandler("maket:posbag:uiPart", root, function(delta)
    if not posBagOpen then return end
    local item = posBagItems[posBagKey]
    local count = item and #item.parts or 1
    posBagPart = math.max(1, math.min(count, posBagPart + (tonumber(delta) or 0)))
    updateBrowserData()
end)

addEvent("maket:posbag:uiAdjust", true)
addEventHandler("maket:posbag:uiAdjust", root, function(field, delta)
    if not posBagOpen or type(field) ~= "string" then return end
    local item = posBagItems[posBagKey]
    local part = item and item.parts and item.parts[posBagPart]
    if not part then return end
    triggerServerEvent("maket:posbag:adjust", resourceRoot, posBagKey, posBagPart, field, tonumber(delta) or 0)
end)

addEvent("maket:posbag:uiSave", true)
addEventHandler("maket:posbag:uiSave", root, function()
    if posBagOpen then triggerServerEvent("maket:posbag:save", resourceRoot) end
end)

addEvent("maket:posbag:uiSet", true)
addEventHandler("maket:posbag:uiSet", root, function(field, value)
    if not posBagOpen or type(field) ~= "string" then return end
    local allowed = {bone=true, scale=true, posX=true, posY=true, posZ=true, rotX=true, rotY=true, rotZ=true}
    local number = tonumber(value)
    if not allowed[field] or not number or number ~= number or number == math.huge or number == -math.huge then return end
    triggerServerEvent("maket:posbag:set", resourceRoot, posBagKey, posBagPart, field, number)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if posBagOpen then
        triggerServerEvent("maket:posbag:close", resourceRoot)
    end
end)
