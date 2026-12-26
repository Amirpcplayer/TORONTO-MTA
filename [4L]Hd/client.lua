local screenW, screenH = guiGetScreenSize()
local getPanelLayout

local hdPanelOpen = false
local hdPanelVisible = false
local closeButtonHovered = false

-- Smooth open/close animation state.
local hdAnimationDuration = 260
local hdAnimationStart = 0
local hdAnimationFrom = 0
local hdAnimationTo = 0
local hdAnimationProgress = 0

local function animateHDPanel(open)
    hdAnimationFrom = hdAnimationProgress
    hdAnimationTo = open and 1 or 0
    hdAnimationStart = getTickCount()
    hdPanelOpen = open

    if open then
        hdPanelVisible = true
        showCursor(true)
    end
end

local function updateHDAnimation()
    if hdAnimationProgress == hdAnimationTo then
        return
    end

    local elapsed = getTickCount() - hdAnimationStart
    local t = math.min(elapsed / hdAnimationDuration, 1)
    -- Smoothstep easing: no abrupt start or stop.
    local eased = t * t * (3 - 2 * t)
    hdAnimationProgress = hdAnimationFrom + (hdAnimationTo - hdAnimationFrom) * eased

    if t >= 1 then
        hdAnimationProgress = hdAnimationTo
        if hdAnimationTo == 0 then
            hdPanelVisible = false
            closeButtonHovered = false
            showCursor(false)
        end
    end
end

local function updateCloseButtonHover(cursorX, cursorY)
    if not hdPanelOpen or hdAnimationProgress < 0.98 or not cursorX or not cursorY then
        closeButtonHovered = false
        return
    end

    local p = getPanelLayout()
    closeButtonHovered = cursorX >= p.closeX and cursorX <= p.closeX + p.closeW
        and cursorY >= p.closeY and cursorY <= p.closeY + p.closeH
end
local hdStates = {
    road = false,
    water = false,
    sky = false,
    weapon = false
}

local hdOptions = {
    { key = "road", xml = "HD1", offImage = "Data/World_0.png", onImage = "Data/World_1.png" },
    { key = "water", xml = "HD2", offImage = "Data/Water_0.png", onImage = "Data/Water_1.png" },
    { key = "sky", xml = "HD3", offImage = "Data/Sky_0.png", onImage = "Data/Sky_1.png" },
    { key = "weapon", xml = "HD4", offImage = "Data/Weapon_0.png", onImage = "Data/Weapon_1.png" }
}

getPanelLayout = function()
    local scale = math.min(screenW / 900, screenH / 650, 1)
    local panelW, panelH = 700 * scale, 313 * scale
    local panelX, panelY = (screenW - panelW) / 2, (screenH - panelH) / 2
    local margin, gap = 20 * scale, 7 * scale
    local slotW = (panelW - margin * 2 - gap * 3) / 4
    local cardW = slotW
    local cardY, cardH = panelY + 39 * scale, 175 * scale

    return {
        scale = scale,
        x = panelX, y = panelY, w = panelW, h = panelH,
        cardX = panelX + margin, cardY = cardY,
        cardW = cardW, cardH = cardH, gap = gap,
        closeW = 239 * scale, closeH = 55 * scale,
        closeX = panelX + (panelW - 239 * scale) / 2,
        closeY = panelY + 244 * scale
    }
end

local function readHDStates()
    local xml = xmlLoadFile("HD.xml")
    if not xml then
        xml = xmlCreateFile("HD.xml", "HDSys")
    end
    if not xml then return end

    for _, option in ipairs(hdOptions) do
        local node = xmlFindChild(xml, option.xml, 0)
        if not node then
            node = xmlCreateChild(xml, option.xml)
        end
        hdStates[option.key] = node and xmlNodeGetValue(node) == "1" or false
    end

    xmlSaveFile(xml)
    xmlUnloadFile(xml)
end

local function saveHDStates()
    local xml = xmlLoadFile("HD.xml")
    if not xml then
        xml = xmlCreateFile("HD.xml", "HDSys")
    end
    if not xml then return end

    for _, option in ipairs(hdOptions) do
        local node = xmlFindChild(xml, option.xml, 0)
        if not node then
            node = xmlCreateChild(xml, option.xml)
        end
        if node then
            xmlNodeSetValue(node, hdStates[option.key] and "1" or "")
        end
    end

    xmlSaveFile(xml)
    xmlUnloadFile(xml)
end

local function applyHDOption(key, enabled)
    if key == "road" then
        hdroad(enabled)
    elseif key == "water" then
        hdwater(enabled)
    elseif key == "sky" then
        if enabled then startDynamicSky() else stopDynamicSky() end
    elseif key == "weapon" then
        hdGun(enabled)
    end
end

local function toggleHDOption(key)
    hdStates[key] = not hdStates[key]
    applyHDOption(key, hdStates[key])
    saveHDStates()
end

addCommandHandler("hd", function()
    if not hdPanelOpen then
        readHDStates()
    end
    closeButtonHovered = false
    animateHDPanel(not hdPanelOpen)
end)

addEventHandler("onClientCursorMove", root, function(_, _, absoluteX, absoluteY)
    if hdPanelOpen then
        updateCloseButtonHover(absoluteX, absoluteY)
    else
        closeButtonHovered = false
    end
end)

addEventHandler("onClientRender", root, function()
    updateHDAnimation()
    if not hdPanelVisible then return end

    local p = getPanelLayout()
    local progress = hdAnimationProgress
    local alpha = math.floor(255 * progress)
    local scale = 0.94 + (0.06 * progress)
    local drawW, drawH = p.w * scale, p.h * scale
    local drawX = p.x + (p.w - drawW) / 2
    local drawY = p.y + (p.h - drawH) / 2 + (1 - progress) * 12 * p.scale
    local tint = tocolor(255, 255, 255, alpha)

    -- Keep the original artwork; animate its opacity, scale and vertical position.
    dxDrawImage(drawX, drawY, drawW, drawH, "Data/Background.png", 0, 0, 0, tint)

    for i, option in ipairs(hdOptions) do
        local x = p.cardX + (i - 1) * (p.cardW + p.gap)
        local image = hdStates[option.key] and option.onImage or option.offImage
        local cardX = drawX + (x - p.x) * scale
        local cardY = drawY + (p.cardY - p.y) * scale
        dxDrawImage(cardX, cardY, p.cardW * scale, p.cardH * scale, image, 0, 0, 0, tint)
    end

    -- Refresh from the current cursor position as a fallback, then draw the hover state.
    if hdPanelOpen and hdAnimationProgress >= 0.98 and isCursorShowing() then
        local cursorX, cursorY = getCursorPosition()
        if cursorX and cursorY then
            updateCloseButtonHover(cursorX * screenW, cursorY * screenH)
        else
            closeButtonHovered = false
        end
    else
        closeButtonHovered = false
    end

    local closeImage = closeButtonHovered and "Data/CloseButton_0.png" or "Data/CloseButton.png"
    local closeX = drawX + (p.closeX - p.x) * scale
    local closeY = drawY + (p.closeY - p.y) * scale
    dxDrawImage(closeX, closeY, p.closeW * scale, p.closeH * scale, closeImage, 0, 0, 0, tint)
end)

addEventHandler("onClientClick", root, function(button, state, absoluteX, absoluteY)
    if not hdPanelOpen or hdAnimationProgress < 0.98 or button ~= "left" or state ~= "down" then return end

    local p = getPanelLayout()

    for i, option in ipairs(hdOptions) do
        local x = p.cardX + (i - 1) * (p.cardW + p.gap)
        if absoluteX >= x and absoluteX <= x + p.cardW
            and absoluteY >= p.cardY and absoluteY <= p.cardY + p.cardH then
            toggleHDOption(option.key)
            return
        end
    end

    if absoluteX >= p.closeX and absoluteX <= p.closeX + p.closeW
        and absoluteY >= p.closeY and absoluteY <= p.closeY + p.closeH then
        animateHDPanel(false)
    end
end)

function LoadRoadF()
    hdroad(true)
end
addEvent("LoadRoad", true)
addEventHandler("LoadRoad", root, LoadRoadF)

function LoadWaterF()
    hdwater(true)
end
addEvent("LoadWater", true)
addEventHandler("LoadWater", root, LoadWaterF)

function LoadSkyF()
    startDynamicSky()
end
addEvent("LoadSky", true)
addEventHandler("LoadSky", root, LoadSkyF)

function LoadWeaponF()
    hdGun(true)
end
addEvent("LoadWeapon", true)
addEventHandler("LoadWeapon", root, LoadWeaponF)

function LoadHD()
    local xml = xmlLoadFile("HD.xml")
    if not xml then
        xml = xmlCreateFile("HD.xml", "HDSys")
    end
    if not xml then return end

    local nodes = {
        { name = "HD1", fn = function() hdroad(true) end },
        { name = "HD2", fn = function() hdwater(true) end },
        { name = "HD3", fn = function() startDynamicSky(true) end },
        { name = "HD4", fn = function() hdGun(true) end }
    }

    for _, item in ipairs(nodes) do
        local node = xmlFindChild(xml, item.name, 0)
        if not node then
            node = xmlCreateChild(xml, item.name)
        end
        if node and xmlNodeGetValue(node) == "1" then
            setTimer(item.fn, 5000, 1)
        end
    end

    xmlSaveFile(xml)
    xmlUnloadFile(xml)
end

LoadHD()
