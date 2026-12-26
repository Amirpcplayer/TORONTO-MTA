local screenW, screenH = guiGetScreenSize()

local notificationQueue = {}
local activeNotification = nil
local MAX_QUEUE = 6

local notificationFont = dxCreateFont("files/fonts/roboto.ttf", 16, false) or "default-bold"
local iconsFont = dxCreateFont("files/fonts/icons.ttf", 18, false) or "default-bold"

local STYLE = {
    width = math.min(520, screenW * 0.62),
    height = 58,
    topY = 24,
    enterTime = 420,
    exitTime = 320,
    displayTime = 3000,
    background = {17, 20, 27, 225},
    border = {255, 255, 255, 24}
}

local TYPES = {
    success = { color = {70, 205, 125}, icon = "" },
    error   = { color = {235, 85, 85},  icon = "" },
    warning = { color = {235, 180, 65}, icon = "" },
    info    = { color = {75, 165, 245}, icon = "" }
}

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function easeOutCubic(value)
    value = clamp(value, 0, 1)
    return 1 - ((1 - value) ^ 3)
end

local function beginNextNotification()
    if activeNotification or #notificationQueue == 0 then
        return
    end

    activeNotification = table.remove(notificationQueue, 1)
    activeNotification.startedAt = getTickCount()
    activeNotification.state = "enter"
end

local function addNotification(text, notificationType)
    if type(text) ~= "string" or text == "" then
        return false
    end

    local kind = TYPES[notificationType] and notificationType or "info"
    local measuredWidth = dxGetTextWidth(text, 1, notificationFont)
    local toastWidth = clamp(measuredWidth + 105, 260, STYLE.width)

    -- Keep the queue bounded so a burst of server messages cannot fill memory.
    if #notificationQueue >= MAX_QUEUE then
        table.remove(notificationQueue, 1)
    end

    table.insert(notificationQueue, {
        text = text,
        type = kind,
        width = toastWidth
    })

    beginNextNotification()
    return true
end

addEvent("addNotification", true)
addEventHandler("addNotification", root, addNotification)

addEventHandler("onClientRender", root, function()
    beginNextNotification()
    if not activeNotification then
        return
    end

    local now = getTickCount()
    local n = activeNotification
    local elapsed = now - n.startedAt
    local progress = 0
    local y = STYLE.topY
    local alpha = 255

    if n.state == "enter" then
        progress = easeOutCubic(elapsed / STYLE.enterTime)
        y = -STYLE.height + (STYLE.topY + STYLE.height) * progress
        if elapsed >= STYLE.enterTime then
            n.state = "show"
            n.startedAt = now
        end
    elseif n.state == "show" then
        y = STYLE.topY
        if elapsed >= STYLE.displayTime then
            n.state = "exit"
            n.startedAt = now
        end
    elseif n.state == "exit" then
        progress = easeOutCubic(elapsed / STYLE.exitTime)
        y = STYLE.topY - (STYLE.topY + STYLE.height) * progress
        alpha = 255 * (1 - progress)
        if elapsed >= STYLE.exitTime then
            activeNotification = nil
            beginNextNotification()
            return
        end
    end

    local width = n.width
    local x = (screenW - width) / 2
    local h = STYLE.height
    local color = TYPES[n.type].color
    local bg = STYLE.background
    local fade = alpha / 255

    -- Dark translucent glass-style card with a subtle outline and accent.
    dxDrawRectangle(x, y, width, h, tocolor(bg[1], bg[2], bg[3], bg[4] * fade), true)
    dxDrawRectangle(x, y, width, 1, tocolor(255, 255, 255, STYLE.border[4] * fade), true)
    dxDrawRectangle(x, y, 4, h, tocolor(color[1], color[2], color[3], 255 * fade), true)

    -- Icon tile and message.
    dxDrawRectangle(x + 13, y + 10, 38, 38, tocolor(color[1], color[2], color[3], 30 * fade), true)
    dxDrawText(TYPES[n.type].icon, x + 13, y + 9, x + 51, y + 48,
        tocolor(color[1], color[2], color[3], 255 * fade), 1, iconsFont,
        "center", "center", false, false, true)
    dxDrawText(n.text, x + 64, y + 5, x + width - 14, y + h - 7,
        tocolor(245, 247, 250, 255 * fade), 1, notificationFont,
        "left", "center", true, true, true)

    -- Remaining-time progress indicator.
    local barWidth = width - 8
    local remaining = 1
    if n.state == "show" then
        remaining = 1 - clamp(elapsed / STYLE.displayTime, 0, 1)
    elseif n.state == "enter" then
        remaining = 1
    end
    dxDrawRectangle(x + 4, y + h - 3, barWidth, 2, tocolor(255, 255, 255, 35 * fade), true)
    dxDrawRectangle(x + 4, y + h - 3, barWidth * remaining, 2,
        tocolor(color[1], color[2], color[3], 230 * fade), true)
end)

function beep(thePlayer)
    if thePlayer == localPlayer then
        playSound("beep.mp3", false)
    end
end
addEvent("beep", true)
addEventHandler("beep", root, beep)
