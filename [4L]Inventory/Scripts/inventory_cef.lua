local sx, sy = guiGetScreenSize()
local browserGUI = guiCreateBrowser(0, 0, sx, sy, true, true, false)
local inventoryBrowser = guiGetBrowser(browserGUI)
local browserReady = false
local inventoryOpen = false
local pendingInventory = nil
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
			executeBrowserJavascript(inventoryBrowser, "setInventory("..toJSON(pendingInventory)..")")
			pendingInventory = nil
		end
	end)
end

local function updateInventoryUI(data)
	local slots = {}
	for i = 1, 30 do
		local item = data and data[i] or {}
		slots[i] = { Item = tonumber(item.Item) or 0, Amount = tonumber(item.Amount) or 0 }
	end
	if browserReady and inventoryBrowser then
		executeBrowserJavascript(inventoryBrowser, "setInventory("..toJSON(slots)..")")
	else
		pendingInventory = slots
	end
end

addEvent("ShowInventoryForPlayer", true)
addEventHandler("ShowInventoryForPlayer", localPlayer, function(thePlayer, inventoryData, showMode)
	if thePlayer ~= localPlayer or not inventoryData or not inventoryData[thePlayer] then return end
	updateInventoryUI(inventoryData[thePlayer])
	if showMode ~= 1 then
		inventoryOpen = true
		guiSetVisible(browserGUI, true)
		showCursor(true)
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
	local itemData = pendingInventory and pendingInventory[slot] or nil
	if action == "drop" then
		triggerServerEvent("RequestDropItem", localPlayer, localPlayer, slot)
	elseif action == "delete" then
		triggerServerEvent("RequestDeleteItem", localPlayer, localPlayer, slot)
	elseif action == "primary" then
		-- The authoritative server inventory refresh supplies the item ID.
		triggerServerEvent("RequestUseOrSellInventoryItem", localPlayer, slot)
	end
end)

addEvent("inventory:executePrimary", true)
addEventHandler("inventory:executePrimary", root, function(action, slot)
	if action == "sell-fish" then
		triggerServerEvent("RequestSellItem", localPlayer, localPlayer, slot)
	elseif action == "sell-goods" then
		triggerServerEvent("RequestSellGens", localPlayer, localPlayer, slot)
	else
		triggerServerEvent("RequestUseItem", localPlayer, localPlayer, slot)
	end
end)

bindKey("F2", "down", function()
	if openTimer and isTimer(openTimer) then return end
	openTimer = setTimer(function() openTimer = nil end, 450, 1)
	if inventoryOpen then
		closeInventory()
	else
		triggerServerEvent("RequestShowInventory", localPlayer, localPlayer)
		setElementData(localPlayer, "disAll", true)
		showChat(false)
		setPlayerHudComponentVisible("radar", false)
	end
end)
