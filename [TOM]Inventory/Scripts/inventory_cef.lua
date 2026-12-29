local sx, sy = guiGetScreenSize()
local browserGUI = guiCreateBrowser(0, 0, sx, sy, true, true, false)
local inventoryBrowser = guiGetBrowser(browserGUI)
local browserReady = false
local inventoryOpen = false
local pendingInventory = nil
local inventoryCache = {}
local openTimer = nil
local browserRetryTimer = nil
local closeAnimationTimer = nil
-- Native MTA smoothstep animation for the F2 CEF surface.
local inventoryAnimMode = nil
local inventoryAnimStarted = 0
local inventoryAnimDuration = 220
local inventoryScreenW, inventoryScreenH = guiGetScreenSize()
local function setInventoryAnimation(mode)
    inventoryAnimMode = mode
    inventoryAnimStarted = getTickCount()
end


guiSetVisible(browserGUI, false)

local function pushInventoryToBrowser(attempt)
	attempt = tonumber(attempt) or 1
	if not inventoryBrowser or not isElement(inventoryBrowser) then
		outputDebugString("[TOM]Inventory CEF: browser element is missing.", 1)
		return false
	end
	if not browserReady then
		if attempt < 30 then
			if isTimer(browserRetryTimer) then killTimer(browserRetryTimer) end
			browserRetryTimer = setTimer(function() pushInventoryToBrowser(attempt + 1) end, 250, 1)
		end
		return false
	end
	if type(pendingInventory) ~= "table" then return true end
	-- Send a compact numeric array instead of serializing nested Lua tables.
	-- This avoids MTA toJSON key/array-shape differences between Lua and CEF.
	local jsSlots = {}
	for i = 1, 160 do
		local item = pendingInventory[i] or pendingInventory[tostring(i)] or {}
		local itemID = tonumber(item.Item or item.item or item[1]) or 0
		local amount = tonumber(item.Amount or item.amount or item[2]) or 0
		if itemID <= 0 or amount <= 0 then itemID, amount = 0, 0 end
		jsSlots[#jsSlots + 1] = "["..itemID..","..amount.."]"
	end
	local payload = "["..table.concat(jsSlots, ",").."]"
	local ok = executeBrowserJavascript(inventoryBrowser,
		"if(typeof window.setInventory === 'function'){window.setInventory("..payload..");true;}else{false;}")
	if ok then
		outputDebugString("[TOM]Inventory CEF: inventory payload sent to browser.", 3)
		pendingInventory = nil
		return true
	end
	outputDebugString("[TOM]Inventory CEF: JavaScript execution failed (attempt "..attempt..").", 2)
	if attempt < 30 then
		if isTimer(browserRetryTimer) then killTimer(browserRetryTimer) end
		browserRetryTimer = setTimer(function() pushInventoryToBrowser(attempt + 1) end, 250, 1)
	end
	return false
end

addEvent("inventory:cefReady", true)
addEventHandler("inventory:cefReady", root, function()
    if source ~= root then
        -- CEF local events may use root as their source.
    end
    browserReady = true
    outputDebugString("[TOM]Inventory CEF: app.js handshake received.", 3)
    pushInventoryToBrowser(1)
end)

addEvent("inventory:cefImageDebug", true)
addEventHandler("inventory:cefImageDebug", root, function(status, itemID, imageURL)
    outputDebugString("[TOM]Inventory CEF IMAGE: "..tostring(status).." | item="..tostring(itemID).." | url="..tostring(imageURL), (status == "failed" or status == "preview-failed") and 2 or 3)
end)

addEvent("inventory:cefRendered", true)
addEventHandler("inventory:cefRendered", root, function(occupied)
    outputDebugString("[TOM]Inventory CEF: JavaScript rendered "..tostring(occupied).." occupied slots.", 3)
end)

addEvent("inventory:cefDebug", true)
addEventHandler("inventory:cefDebug", root, function(rawData, occupied, firstSlots)
end)

if inventoryBrowser then
	addEventHandler("onClientBrowserCreated", inventoryBrowser, function()
		outputDebugString("[TOM]Inventory CEF: browser created; loading inventory page.", 3)
		setBrowserProperty(source, "transparency", true)
		loadBrowserURL(source, "http://mta/local/InventoryUI/index.html")
	end)
	addEventHandler("onClientBrowserDocumentReady", inventoryBrowser, function()
		browserReady = true
		outputDebugString("[TOM]Inventory CEF: inventory page is ready.", 3)
		pushInventoryToBrowser(1)
	end)
	addEventHandler("onClientBrowserFailed", inventoryBrowser, function(url)
		outputDebugString("[TOM]Inventory CEF: page load failed: "..tostring(url), 1)
	end)
	addEventHandler("onClientBrowserConsole", inventoryBrowser, function(message, sourceURL, line)
		outputDebugString("[TOM]Inventory CEF JS: "..tostring(message).." ("..tostring(sourceURL)..":"..tostring(line)..")", 2)
	end)
else
	outputDebugString("[TOM]Inventory CEF: guiCreateBrowser failed.", 1)
end

addEventHandler("onClientScreenSizeChange", root, function()
	inventoryScreenW, inventoryScreenH = guiGetScreenSize()
	if isElement(browserGUI) then
		guiSetSize(browserGUI, inventoryScreenW, inventoryScreenH)
		guiSetPosition(browserGUI, 0, inventoryOpen and math.floor(inventoryScreenH * 0.008) or 0, false)
	end
end)

addEventHandler("onClientRender", root, function()
	if not inventoryAnimMode or not isElement(browserGUI) then return end
	local progress = math.min(1, math.max(0, (getTickCount() - inventoryAnimStarted) / inventoryAnimDuration))
	local eased = progress * progress * (3 - 2 * progress)
	local alpha, offset
	if inventoryAnimMode == "opening" then
		alpha = eased
		offset = (1 - eased) * inventoryScreenH * 0.008
	else
		alpha = 1 - eased
		offset = eased * inventoryScreenH * 0.008
	end
	guiSetAlpha(browserGUI, alpha)
	guiSetPosition(browserGUI, 0, math.floor(offset), false)
	if progress >= 1 then
		if inventoryAnimMode == "opening" then
			guiSetAlpha(browserGUI, 1)
			guiSetPosition(browserGUI, 0, 0, false)
		end
		inventoryAnimMode = nil
	end
end)

local function updateInventoryUI(data)
	local slots = {}
	for i = 1, 160 do
		local item = data and (data[i] or data[tostring(i)]) or {}
		if type(item) ~= "table" then item = {} end
		local itemID = tonumber(item.Item or item.item or item[1]) or 0
		local amount = tonumber(item.Amount or item.amount or item[2]) or 0
		if itemID <= 0 or amount <= 0 then itemID, amount = 0, 0 end
		slots[i] = { Item = itemID, Amount = amount }
	end
	inventoryCache = slots
	local occupied = 0
	for i = 1, 160 do
		if slots[i].Item > 0 then occupied = occupied + 1 end
	end
	outputDebugString("[TOM]Inventory CEF: received "..occupied.." occupied slots.", 3)
	pendingInventory = slots
	pushInventoryToBrowser(1)
end

addEvent("ShowInventoryForPlayer", true)
addEventHandler("ShowInventoryForPlayer", root, function(inventoryData, showMode, directInventory)
	if source ~= localPlayer then
		outputDebugString("[TOM]Inventory CEF: ignored event from unexpected source "..tostring(source), 2)
		return
	end
	-- The direct array is sent separately because element-keyed tables are not reliable in CEF event payloads.
	local playerInventory = directInventory
	if type(playerInventory) ~= "table" and type(inventoryData) == "table" then
		playerInventory = inventoryData[localPlayer] or inventoryData[tostring(localPlayer)] or inventoryData
	end
	if type(playerInventory) ~= "table" then
		outputDebugString("[TOM]Inventory CEF: invalid inventory payload received.", 2)
		return
	end
	outputDebugString("[TOM]Inventory CEF: ShowInventoryForPlayer event received; mode="..tostring(showMode), 3)
	updateInventoryUI(playerInventory)
	if showMode ~= 1 then
		if isTimer(closeAnimationTimer) then killTimer(closeAnimationTimer) end
		inventoryOpen = true
		triggerEvent("onClientF1PanelVisibilityChange", root, true)
		inventoryScreenW, inventoryScreenH = guiGetScreenSize()
		guiSetVisible(browserGUI, true)
		guiSetAlpha(browserGUI, 0)
		guiSetPosition(browserGUI, 0, math.floor(inventoryScreenH * 0.008), false)
		setInventoryAnimation("opening")
		executeBrowserJavascript(inventoryBrowser, "if(window.inventoryOpenAnimation) window.inventoryOpenAnimation();")
		showCursor(true)
		setElementData(localPlayer, "disAll", true)
		showChat(false)
		setPlayerHudComponentVisible("radar", false)
		guiBringToFront(browserGUI)
	end
end)

local function closeInventory()
	if not inventoryOpen then return end
	inventoryOpen = false
	setInventoryAnimation("closing")
	executeBrowserJavascript(inventoryBrowser, "if(window.inventoryCloseAnimation) window.inventoryCloseAnimation();")
	if isTimer(closeAnimationTimer) then killTimer(closeAnimationTimer) end
	closeAnimationTimer = setTimer(function()
		closeAnimationTimer = nil
		guiSetVisible(browserGUI, false)
		guiSetAlpha(browserGUI, 1)
		guiSetPosition(browserGUI, 0, 0, false)
		inventoryAnimMode = nil
		showCursor(false)
		showChat(true)
		-- The custom CEF minimap owns radar presentation; never re-enable GTA radar here.
		setPlayerHudComponentVisible("radar", false)
		triggerEvent("onClientF1PanelVisibilityChange", root, false)
		setElementData(localPlayer, "disAll", false)
	end, 230, 1)
end

addEvent("inventory:close", true)
addEventHandler("inventory:close", root, closeInventory)

addEvent("inventory:action", true)
addEventHandler("inventory:action", root, function(action, slot)
	if not inventoryOpen then return end
	slot = tonumber(slot)
	if not slot or slot < 1 or slot > 160 then return end
	local itemData = inventoryCache[slot]
	local itemID = itemData and tonumber(itemData.Item) or 0
	if action == "drop" then
		triggerServerEvent("RequestDropItem", localPlayer, localPlayer, slot)
	elseif action == "delete" then
		triggerServerEvent("RequestDeleteItem", localPlayer, localPlayer, slot)
	elseif action == "primary" then
		if itemID == 11 or itemID == 4 or (itemID >= 30 and itemID <= 36) then
			triggerServerEvent("RequestSellItem", localPlayer, localPlayer, slot)
		elseif itemID >= 39 and itemID <= 49 then
			triggerServerEvent("RequestSellGens", localPlayer, localPlayer, slot)
		else
			triggerServerEvent("RequestUseItem", localPlayer, localPlayer, slot)
		end
	end
end)

bindKey("F2", "down", function()
	if openTimer and isTimer(openTimer) then return end
	openTimer = setTimer(function() openTimer = nil end, 450, 1)
	if inventoryOpen then
		closeInventory()
	else
		triggerServerEvent("RequestShowInventory", localPlayer, localPlayer)
	end
end)

 
-- CEF drag-and-drop: ask the server to move/swap the selected slots.
addEvent("inventory:move", true)
addEventHandler("inventory:move", root, function(previousSlot, nextSlot)
    if not inventoryOpen then return end
    previousSlot = tonumber(previousSlot)
    nextSlot = tonumber(nextSlot)
    if not previousSlot or not nextSlot or previousSlot < 1 or previousSlot > 160 or nextSlot < 1 or nextSlot > 160 then return end
    triggerServerEvent("updateInventorySlot", localPlayer, previousSlot, nextSlot)
end)
