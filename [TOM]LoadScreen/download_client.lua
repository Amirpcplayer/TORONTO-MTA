-- TORONTO download progress overlay
-- Replaces the default MTA transfer box with a minimal DX interface.

local screenW, screenH = guiGetScreenSize()
local visible = false
local downloadedBytes, totalBytes = 0, 0
local downloadSpeed = 0
local lastBytes, lastSampleTick = 0, 0
local hideAt = 0
local testMode = false
local testLastBytes = 0
local testLastSampleTick = 0

local function refreshResolution()
    screenW, screenH = guiGetScreenSize()
end

local function showDownloadUI()
    visible = true
    hideAt = 0
    if isTransferBoxVisible() then
        setTransferBoxVisible(false)
    end
end

local function formatMB(bytes)
    return string.format("%.2f MB", math.max(0, bytes or 0) / 1048576)
end

-- Developer-only visual test: the server streams real payload bytes to this client.
addEvent("toronto:testDownloadStart", true)
addEventHandler("toronto:testDownloadStart", resourceRoot, function(total)
	testMode = true
	visible = true
	hideAt = 0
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
	visible = true
end)

addEvent("toronto:testDownloadComplete", true)
addEventHandler("toronto:testDownloadComplete", resourceRoot, function()
	if not testMode then return end
	downloadedBytes = totalBytes
	testMode = false
	hideAt = getTickCount() + 1400
end)

addEventHandler("onClientTransferBoxVisibilityChange", root, function(isVisible)
    if isVisible then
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
            local instantSpeed = math.max(0, progressBytes - lastBytes) / (elapsed / 1000) / 1048576
            downloadSpeed = downloadSpeed == 0 and instantSpeed or (downloadSpeed * 0.65 + instantSpeed * 0.35)
            lastBytes = progressBytes
            lastSampleTick = now
        end
    else
        lastBytes = progressBytes
        lastSampleTick = now
    end

    downloadedBytes = progressBytes
    totalBytes = sizeBytes
    showDownloadUI()

    if sizeBytes > 0 and progressBytes >= sizeBytes then
        hideAt = now + 1100
    else
        hideAt = 0
    end
end)

addEventHandler("onClientRender", root, function()
    if not visible then
        if isTransferBoxVisible() then
            showDownloadUI()
        else
            return
        end
    end

    if isTransferBoxVisible() then
        setTransferBoxVisible(false)
    end

    local now = getTickCount()
    if hideAt > 0 and now >= hideAt then
        visible = false
        hideAt = 0
        downloadedBytes, totalBytes = 0, 0
        downloadSpeed = 0
        lastBytes, lastSampleTick = 0, 0
        return
    end

    refreshResolution()

    local scale = math.min(screenW / 1600, screenH / 900)
    local width = 660 * scale
    local barWidth = 360 * scale
    local statsWidth = width - barWidth - 22 * scale
    local barHeight = 7 * scale
    local x = (screenW - width) / 2
    local titleY = screenH * 0.665
    local barY = titleY + 58 * scale

    local titleScale = 1.35 * scale
    local smallScale = 0.88 * scale
    local percent = 0
    if totalBytes > 0 then
        percent = math.max(0, math.min(downloadedBytes / totalBytes, 1))
    end

    dxDrawText(
        testMode and "TORONTO Update...  |  TEST" or "TORONTO Update...",
        0, titleY - 5 * scale, screenW, titleY + 34 * scale,
        tocolor(245, 249, 255, 255), titleScale, "default-bold",
        "center", "center", false, false, false, true
    )

    dxDrawRectangle(x, barY, barWidth, barHeight, tocolor(255, 255, 255, 38), false)
    dxDrawRectangle(x, barY, barWidth * percent, barHeight, tocolor(45, 170, 255, 245), false)

    local stats = formatMB(downloadedBytes) .. " / " .. formatMB(totalBytes)
    local speed = string.format("%.2f MB/s", downloadSpeed)
    dxDrawText(
        stats .. "   |   " .. speed,
        x + barWidth + 18 * scale, barY - 10 * scale,
        x + barWidth + 18 * scale + statsWidth, barY + 18 * scale,
        tocolor(225, 233, 244, 235), smallScale, "default",
        "left", "center", true, false, false, true
    )
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
    if isTransferBoxVisible() then
        showDownloadUI()
    end
end)
