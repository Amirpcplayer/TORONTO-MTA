local sx, sy = guiGetScreenSize()
local browserGUI = guiCreateBrowser(0, 0, sx, sy, true, true, false)
local inventoryBrowser = guiGetBrowser(browserGUI)
local browserReady = false
local inventoryOpen = false
local pendingInventory = nil
local inventoryCache = {}
local openTimer = nil

guiSetVisible(browserGUI, false)
if inventoryBrowser then
	addEventHandler("onClientBrowserCreated", inventoryBrowser, function()
		loadBrowserURL(source, "http://mta/local/InventoryUI/index.html")
		setBrowserProperty(source, "transparency", true)
	end)
	addEventHandler("onClientBrowserDocumentReady", inventoryBrowser, function()
		browserReady = true
		if pendingInventory then
			local ok = executeBrowserJavascript(inventoryBrowser, "setInventory("..toJSON(pendingInventory)..")")
			if ok then
				pendingInventory = nil
			else
				outputDebugString("[4L]Inventory CEF: browser rejected queued inventory data.", 1)
			end
		end
	end)
end

local function updateInventoryUI(data)
	local slots = {}
	for i = 1, 30 do
		local item = data and (data[i] or data[tostring(i)]) or {}
		if type(item) ~= "table" then item = {} end
		local itemID = tonumber(item.Item or item.item or item[1]) or 0
		local amount = tonumber(item.Amount or item.amount or item[2]) or 0
		if itemID <= 0 or amount <= 0 then itemID, amount = 0, 0 end
		slots[i] = { Item = itemID, Amount = amount }
	end
	inventoryCache = slots
	local occupied = 0
	for i = 1, 30 do
		if slots[i].Item > 0 then occupied = occupied + 1 end
	end
	outputDebugString("[4L]Inventory CEF: received "..occupied.." occupied slots.", 3)
	if browserReady and inventoryBrowser then
		local ok = executeBrowserJavascript(inventoryBrowser, "setInventory("..toJSON(slots)..")")
		if not ok then
			pendingInventory = slots
			outputDebugString("[4L]Inventory CEF: failed to pass data to browser; queued for retry.", 1)
		end
	else
		pendingInventory = slots
	end
end

addEvent("ShowInventoryForPlayer", true)
addEventHandler("ShowInventoryForPlayer", localPlayer, function(thePlayer, inventoryData, showMode, directInventory)
	if thePlayer ~= localPlayer then return end
	-- The direct array is sent separately because element-keyed tables are not reliable in CEF event payloads.
	local playerInventory = directInventory
	if type(playerInventory) ~= "table" and type(inventoryData) == "table" then
		playerInventory = inventoryData[thePlayer] or inventoryData[tostring(thePlayer)] or inventoryData
	end
	if type(playerInventory) ~= "table" then
		outputDebugString("[4L]Inventory CEF: invalid inventory payload received.", 2)
		return
	end
	updateInventoryUI(playerInventory)
	if showMode ~= 1 then
		inventoryOpen = true
		guiSetVisible(browserGUI, true)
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
	guiSetVisible(browserGUI, false)
	showCursor(false)
	showChat(true)
	setPlayerHudComponentVisible("radar", true)
	setElementData(localPlayer, "disAll", false)
end

addEvent("inventory:close", true)
addEventHandler("inventory:close", root, closeInventory)

addEvent("inventory:action", true)
addEventHandler("inventory:action", root, function(action, slot)
	if not inventoryOpen then return end
	slot = tonumber(slot)
	if not slot or slot < 1 or slot > 30 then return end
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
