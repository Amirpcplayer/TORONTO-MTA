local visible, screenMode, itemData, owned = false, "shop", {}, {}
local sx, sy = guiGetScreenSize()
local rows = {"m4","ak47","katana","sniper","money","deagle"}
local names = {m4="M4",ak47="AK47",katana="Katana",sniper="Sniper",money="Money",deagle="Deagle"}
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
    local scale = math.min((sw * 0.9) / browserWidth, (sh * 0.88) / browserHeight)
    local w, h = browserWidth * scale, browserHeight * scale
    return (sw-w)/2, (sh-h)/2, w, h
end
local function buildUiData()
    local result = {mode=screenMode, selected=selectedKey, items={}}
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
    if panelOpen then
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
    if not panelOpen or not browserReady or not isElement(browser) then return end
    local bx,by = browserMousePosition(mx,my)
    if bx then injectBrowserMouseMove(browser,bx,by) end
end)
addEventHandler("onClientClick", root, function(button,state,mx,my)
    if not panelOpen or not browserReady or not isElement(browser) or button ~= "left" then return end
    local bx,by = browserMousePosition(mx,my)
    if not bx then return end
    injectBrowserMouseMove(browser,bx,by)
    if state == "down" then injectBrowserMouseDown(browser,"left")
    elseif state == "up" then injectBrowserMouseUp(browser,"left") end
    cancelEvent()
end)
addEventHandler("onClientRender", root, function()
    if not renderVisible or not browserReady or not isElement(browser) then return end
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
        restorePanelState()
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
        if panelOpen then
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

local posBagOpen = false
local posBagItems, posBagOrder = {}, {}
local posBagKey, posBagPart = "m4", 1
local posBagRects = {}
local posBagOldCursor = false
local posBagX, posBagY = nil, nil
local posBagDragging = false
local posBagDragOffsetX, posBagDragOffsetY = 0, 0

local function closePosBag()
    if not posBagOpen then return end
    posBagOpen = false
    triggerServerEvent("maket:posbag:close", resourceRoot)
    showCursor(posBagOldCursor)
    posBagRects = {}
end

addEvent("maket:posbag:open", true)
addEventHandler("maket:posbag:open", resourceRoot, function(data, orderList)
    posBagItems = data or {}
    posBagOrder = orderList or {}
    posBagKey = posBagOrder[1] or "m4"
    posBagPart = 1
    posBagOldCursor = isCursorShowing()
    posBagOpen = true
    showCursor(true)
    triggerServerEvent("maket:posbag:select", resourceRoot, posBagKey)
end)

addEvent("maket:posbag:update", true)
addEventHandler("maket:posbag:update", resourceRoot, function(data)
    posBagItems = data or posBagItems
end)

addEvent("maket:posbag:saved", true)
addEventHandler("maket:posbag:saved", resourceRoot, function(success)
    -- Server sends the Finglish success/failure message after the file operation.
    -- Keep this event for UI acknowledgement without duplicating chat messages.
end)

local function posBagButton(x, y, w, h, label, action, color)
    dxDrawRectangle(x, y, w, h, color or tocolor(45, 70, 95, 245))
    dxDrawText(label, x, y, x+w, y+h, tocolor(255,255,255), 0.85, "default-bold", "center", "center")
    table.insert(posBagRects, {x=x,y=y,w=w,h=h,action=action})
end

local function drawPosBagEditor()
    if not posBagOpen then return end
    posBagRects = {}
    local sw, sh = guiGetScreenSize()
    local w, h = math.min(700, sw-30), math.min(570, sh-30)
    if not posBagX or not posBagY then
        posBagX, posBagY = (sw-w)/2, (sh-h)/2
    end
    local x, y = posBagX, posBagY
    x = math.max(0, math.min(sw-w, x))
    y = math.max(0, math.min(sh-h, y))
    posBagX, posBagY = x, y
    dxDrawRectangle(x, y, w, h, tocolor(10, 15, 23, 248))
    dxDrawRectangle(x, y, w, 48, tocolor(28, 48, 68, 255))
    dxDrawText("MAKET POSITION EDITOR  |  LIVE PREVIEW", x+18, y, x+w-18, y+48,
        tocolor(255,255,255), 1.05, "default-bold", "left", "center")
    posBagButton(x+w-42, y+8, 30, 30, "X", "close", tocolor(160,55,60,250))

    local gap = 7
    local itemW = (w-32-(#posBagOrder-1)*gap)/math.max(1,#posBagOrder)
    for i, key in ipairs(posBagOrder) do
        local ix = x+16+(i-1)*(itemW+gap)
        posBagButton(ix, y+62, itemW, 34, string.upper(key),
            {type="item",key=key},
            key == posBagKey and tocolor(45,125,105,255) or tocolor(42,53,68,245))
    end

    local item = posBagItems[posBagKey]
    local part = item and item.parts and item.parts[posBagPart]
    if not part then
        dxDrawText("No accessory part selected.", x+20, y+115, x+w-20, y+160,
            tocolor(255,180,120), 1, "default", "center", "center")
        return
    end

    dxDrawText((item.name or posBagKey).."   |   Part "..posBagPart.." / "..#item.parts,
        x+20, y+108, x+w-20, y+142, tocolor(220,230,240), 1, "default-bold", "center", "center")
    posBagButton(x+18, y+146, 95, 30, "< Part", "partPrev")
    posBagButton(x+w-113, y+146, 95, 30, "Part >", "partNext")

    local rows = {
        {field="bone", label="Bone ID", value=tostring(part.bone or 1), step=1, delta=1},
        {field="scale", label="Scale", value=string.format("%.2f",part.scale or 1), step=0.01, delta=0.01},
        {field="posX", label="Position X (left/right)", value=string.format("%.3f",part.pos[1]), step=0.01, delta=0.01},
        {field="posY", label="Position Y (front/back)", value=string.format("%.3f",part.pos[2]), step=0.01, delta=0.01},
        {field="posZ", label="Position Z (up/down)", value=string.format("%.3f",part.pos[3]), step=0.01, delta=0.01},
        {field="rotX", label="Rotation X", value=string.format("%.1f",part.rot[1]), step=1, delta=1},
        {field="rotY", label="Rotation Y", value=string.format("%.1f",part.rot[2]), step=1, delta=1},
        {field="rotZ", label="Rotation Z", value=string.format("%.1f",part.rot[3]), step=1, delta=1}
    }
    local startY = y+190
    for i, row in ipairs(rows) do
        local ry = startY+(i-1)*37
        dxDrawRectangle(x+18, ry, w-36, 32, tocolor(25,34,46,235))
        dxDrawText(row.label, x+30, ry, x+260, ry+32, tocolor(225,230,238), 0.88, "default", "left", "center")
        dxDrawText(row.value, x+270, ry, x+w-105, ry+32, tocolor(255,210,120), 0.95, "default-bold", "center", "center")
        posBagButton(x+w-91, ry+3, 32, 26, "-", {type="adjust",field=row.field,delta=-row.delta}, tocolor(135,65,65,245))
        posBagButton(x+w-53, ry+3, 32, 26, "+", {type="adjust",field=row.field,delta=row.delta}, tocolor(55,125,85,245))
    end

    posBagButton(x+18, y+h-48, 120, 32, "SAVE", "save", tocolor(40,135,85,255))
    dxDrawText("Changes update the preview immediately. SAVE stores them in MaketShop/positions.json.",
        x+150, y+h-48, x+w-18, y+h-16, tocolor(165,180,195), 0.76, "default", "right", "center")
end
addEventHandler("onClientRender", root, drawPosBagEditor)

addEventHandler("onClientClick", root, function(button, state, mx, my)
    if not posBagOpen or button ~= "left" then return end
    if state == "up" then
        posBagDragging = false
        return
    end
    if state ~= "down" then return end

    -- Drag the editor by its title bar; leave the close button clickable.
    local sw, sh = guiGetScreenSize()
    local w, h = math.min(700, sw-30), math.min(570, sh-30)
    local x, y = posBagX or (sw-w)/2, posBagY or (sh-h)/2
    local closeX, closeY = x+w-42, y+8
    local onClose = mx >= closeX and mx <= closeX+30 and my >= closeY and my <= closeY+30
    if not onClose and mx >= x and mx <= x+w and my >= y and my <= y+48 then
        posBagDragging = true
        posBagDragOffsetX, posBagDragOffsetY = mx-x, my-y
        return
    end

    for _, rect in ipairs(posBagRects) do
        if mx >= rect.x and mx <= rect.x+rect.w and my >= rect.y and my <= rect.y+rect.h then
            local action = rect.action
            if action == "close" then
                closePosBag()
            elseif action == "save" then
                triggerServerEvent("maket:posbag:save", resourceRoot)
            elseif action == "partPrev" or action == "partNext" then
                local item = posBagItems[posBagKey]
                local count = item and #item.parts or 1
                posBagPart = action == "partPrev" and math.max(1,posBagPart-1) or math.min(count,posBagPart+1)
            elseif type(action) == "table" and action.type == "item" then
                posBagKey = action.key
                posBagPart = 1
                triggerServerEvent("maket:posbag:select", resourceRoot, posBagKey)
            elseif type(action) == "table" and action.type == "adjust" then
                triggerServerEvent("maket:posbag:adjust", resourceRoot,
                    posBagKey, posBagPart, action.field, action.delta)
            end
            return
        end
    end
end)

addEventHandler("onClientCursorMove", root, function(_, _, cursorX, cursorY)
    if not posBagOpen or not posBagDragging then return end
    local sw, sh = guiGetScreenSize()
    local w, h = math.min(700, sw-30), math.min(570, sh-30)
    posBagX = math.max(0, math.min(sw-w, cursorX-posBagDragOffsetX))
    posBagY = math.max(0, math.min(sh-h, cursorY-posBagDragOffsetY))
end)

addEventHandler("onClientKey", root, function(button, press)
    if posBagOpen and press and button == "escape" then
        cancelEvent()
        closePosBag()
    end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
    if posBagOpen then
        triggerServerEvent("maket:posbag:close", resourceRoot)
    end
end)
